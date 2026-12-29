import fs from 'node:fs';
import path from 'node:path';
import type { AppConfig } from '../config/env.js';
import { AppError } from '../middleware/errorHandler.js';
import { newId } from '../utils/crypto.js';
import { CloudflareR2StorageAdapter } from './r2StorageAdapter.js';

export type MediaCategory = 'posters' | 'banners' | 'thumbnails' | 'videos';

type R2AdapterFactory = (config: AppConfig) => CloudflareR2StorageAdapter;
let r2AdapterFactory: R2AdapterFactory = (config) =>
  new CloudflareR2StorageAdapter(config.cloudflareR2);

export function setR2AdapterFactoryForTesting(
  factory: R2AdapterFactory | null,
): void {
  r2AdapterFactory =
    factory ?? ((config) => new CloudflareR2StorageAdapter(config.cloudflareR2));
}

export function getR2Adapter(config: AppConfig): CloudflareR2StorageAdapter {
  return r2AdapterFactory(config);
}

const ALLOWED_IMAGE_EXTENSIONS = new Set(['.jpg', '.jpeg', '.png', '.webp']);
const ALLOWED_VIDEO_EXTENSIONS = new Set(['.mp4', '.webm', '.mov', '.m4v']);

export interface StoredFileResult {
  storageProvider: 'local_fs' | 'cloudflare_r2' | 'supabase_storage';
  objectKey: string;
  publicUrl: string;
  mimeType: string;
  sizeBytes: number;
}

export function ensureStorageDirectories(uploadDir: string): void {
  const dirs: MediaCategory[] = ['posters', 'banners', 'thumbnails', 'videos'];
  for (const dir of dirs) {
    fs.mkdirSync(path.join(uploadDir, dir), { recursive: true });
  }
}

export function resolveSafeObjectPath(uploadDir: string, objectKey: string): string {
  const root = path.resolve(uploadDir);
  const cleanKey = objectKey.replace(/^\/+/, '');
  const resolved = path.resolve(root, cleanKey);
  if (!resolved.startsWith(root + path.sep) && resolved !== root) {
    throw new AppError(400, 'INVALID_OBJECT_KEY', 'Invalid storage object key.');
  }
  return resolved;
}

export function validateUploadedFile(
  file: Express.Multer.File,
  kind: 'image' | 'video',
): { ext: string; mimeType: string } {
  const ext = path.extname(file.originalname || '').toLowerCase();
  const mime = (file.mimetype || '').toLowerCase();

  if (kind === 'image') {
    if (!ALLOWED_IMAGE_EXTENSIONS.has(ext) && !mime.startsWith('image/')) {
      throw new AppError(
        400,
        'INVALID_IMAGE_FILE',
        'Only JPG, PNG, and WEBP image uploads are allowed.',
      );
    }
    const safeExt = ALLOWED_IMAGE_EXTENSIONS.has(ext) ? ext : '.jpg';
    const safeMime = mime.startsWith('image/') ? mime : 'image/jpeg';
    return { ext: safeExt, mimeType: safeMime };
  }

  if (!ALLOWED_VIDEO_EXTENSIONS.has(ext) && !mime.startsWith('video/')) {
    throw new AppError(
      400,
      'INVALID_VIDEO_FILE',
      'Only MP4, WEBM, or MOV video uploads are allowed.',
    );
  }
  const safeExt = ALLOWED_VIDEO_EXTENSIONS.has(ext) ? ext : '.mp4';
  const safeMime = mime.startsWith('video/') ? mime : 'video/mp4';
  return { ext: safeExt, mimeType: safeMime };
}

export async function persistUploadedBuffer(
  config: AppConfig,
  params: {
    category: MediaCategory;
    file: Express.Multer.File;
    kind: 'image' | 'video';
  },
): Promise<StoredFileResult> {
  const { ext, mimeType } = validateUploadedFile(params.file, params.kind);
  const fileName = `${newId()}${ext}`;
  const objectKey = `${params.category}/${fileName}`;

  if (config.storageMode === 'cloudflare_r2') {
    const r2 = getR2Adapter(config);
    await r2.uploadBuffer({
      key: objectKey,
      body: params.file.buffer,
      contentType: mimeType,
      cacheControl:
        params.kind === 'video'
          ? 'private, max-age=300'
          : 'public, max-age=86400',
    });

    const r2PublicBase = r2.configuredPublicUrl;
    const artworkUrl =
      params.kind !== 'video' && r2PublicBase
        ? `${r2PublicBase}/${objectKey}`
        : `/api/v1/media/files/${objectKey}`;

    return {
      storageProvider: 'cloudflare_r2',
      objectKey,
      publicUrl:
        params.kind === 'video'
          ? `/api/v1/media/files/${objectKey}`
          : artworkUrl,
      mimeType,
      sizeBytes: params.file.size,
    };
  }

  if (config.storageMode === 'supabase_storage') {
    if (!config.supabaseUrl || !config.supabaseServiceRoleKey) {
      throw new AppError(
        503,
        'SUPABASE_STORAGE_NOT_CONFIGURED',
        'SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are required for supabase_storage mode.',
      );
    }
    const bucket = params.kind === 'video' ? 'episode-videos' : 'drama-artwork';
    const uploadEndpoint = `${config.supabaseUrl.replace(/\/+$/, '')}/storage/v1/object/${bucket}/${objectKey}`;
    const response = await fetch(uploadEndpoint, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${config.supabaseServiceRoleKey}`,
        apikey: config.supabaseServiceRoleKey,
        'Content-Type': mimeType,
        'x-upsert': 'true',
      },
      body: new Uint8Array(params.file.buffer),
    });
    if (!response.ok) {
      const errorText = await response.text();
      throw new AppError(
        502,
        'SUPABASE_STORAGE_UPLOAD_FAILED',
        `Supabase Storage upload failed (${response.status}): ${errorText}`,
      );
    }
    return {
      storageProvider: 'supabase_storage',
      objectKey: `${bucket}/${objectKey}`,
      publicUrl:
        params.kind === 'video'
          ? `/api/v1/media/files/${objectKey}`
          : `${config.supabaseUrl.replace(/\/+$/, '')}/storage/v1/object/public/${bucket}/${objectKey}`,
      mimeType,
      sizeBytes: params.file.size,
    };
  }

  ensureStorageDirectories(config.uploadDir);
  const targetPath = resolveSafeObjectPath(config.uploadDir, objectKey);
  fs.writeFileSync(targetPath, params.file.buffer);

  return {
    storageProvider: 'local_fs',
    objectKey,
    publicUrl: `/api/v1/media/files/${objectKey}`,
    mimeType,
    sizeBytes: params.file.size,
  };
}

export function deleteLocalAssetIfExists(uploadDir: string, objectKey: string): void {
  if (!objectKey) return;
  try {
    const resolved = resolveSafeObjectPath(uploadDir, objectKey);
    if (fs.existsSync(resolved)) {
      fs.unlinkSync(resolved);
    }
  } catch {
    // Ignore invalid/non-local object keys during cleanup
  }
}

export async function deleteStoredAsset(
  config: AppConfig,
  storageProvider: string,
  objectKey: string,
): Promise<void> {
  if (!objectKey) return;
  if (storageProvider === 'local_fs') {
    deleteLocalAssetIfExists(config.uploadDir, objectKey);
    return;
  }
  if (storageProvider === 'cloudflare_r2') {
    const r2 = getR2Adapter(config);
    await r2.deleteObject(objectKey);
    return;
  }
  if (
    storageProvider === 'supabase_storage' &&
    config.supabaseUrl &&
    config.supabaseServiceRoleKey
  ) {
    try {
      const endpoint = `${config.supabaseUrl.replace(/\/+$/, '')}/storage/v1/object/${objectKey.replace(/^\/+/, '')}`;
      await fetch(endpoint, {
        method: 'DELETE',
        headers: {
          Authorization: `Bearer ${config.supabaseServiceRoleKey}`,
          apikey: config.supabaseServiceRoleKey,
        },
      });
    } catch {
      // Non-fatal cleanup error for remote Supabase bucket
    }
  }
}
