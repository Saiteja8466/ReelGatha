import fs from 'node:fs';
import path from 'node:path';
import type { AppConfig } from '../config/env.js';
import { AppError } from '../middleware/errorHandler.js';
import { newId } from '../utils/crypto.js';

export type MediaCategory = 'posters' | 'banners' | 'thumbnails' | 'videos';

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
    if (
      !config.cloudflareR2.accountId ||
      !config.cloudflareR2.bucket ||
      !config.cloudflareR2.accessKeyId ||
      !config.cloudflareR2.secretAccessKey
    ) {
      throw new AppError(
        503,
        'CLOUDFLARE_R2_NOT_CONFIGURED',
        'Cloudflare R2 credentials are not configured. Set CLOUDFLARE_R2_* env vars or switch STORAGE_MODE=local_fs.',
      );
    }
    // Presigned/S3 upload adapter requires @aws-sdk/client-s3 when enabled
    throw new AppError(
      501,
      'CLOUDFLARE_R2_ADAPTER_PENDING',
      'Configure @aws-sdk/client-s3 or use STORAGE_MODE=local_fs for local storage.',
    );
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
