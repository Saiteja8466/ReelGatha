import { Readable } from 'node:stream';
import {
  DeleteObjectCommand,
  GetObjectCommand,
  HeadObjectCommand,
  PutObjectCommand,
  S3Client,
} from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';
import type { AppConfig } from '../config/env.js';
import { AppError } from '../middleware/errorHandler.js';

export type R2Config = AppConfig['cloudflareR2'];

export interface R2StreamResult {
  stream: Readable;
  contentType: string;
  contentLength?: number;
  contentRange?: string;
  statusCode: 200 | 206;
}

export function validateR2Config(r2: R2Config): {
  accountId: string;
  bucket: string;
  accessKeyId: string;
  secretAccessKey: string;
  endpoint: string;
  publicUrl: string;
} {
  const missing: string[] = [];
  if (!r2.accountId?.trim()) missing.push('CLOUDFLARE_R2_ACCOUNT_ID');
  if (!r2.bucket?.trim()) missing.push('CLOUDFLARE_R2_BUCKET');
  if (!r2.accessKeyId?.trim()) missing.push('CLOUDFLARE_R2_ACCESS_KEY_ID');
  if (!r2.secretAccessKey?.trim()) missing.push('CLOUDFLARE_R2_SECRET_ACCESS_KEY');

  if (missing.length > 0) {
    throw new AppError(
      503,
      'CLOUDFLARE_R2_NOT_CONFIGURED',
      `Cloudflare R2 credentials missing (${missing.join(', ')}). Configure env vars or set STORAGE_MODE=local_fs.`,
    );
  }

  return {
    accountId: r2.accountId.trim(),
    bucket: r2.bucket.trim(),
    accessKeyId: r2.accessKeyId.trim(),
    secretAccessKey: r2.secretAccessKey.trim(),
    endpoint: `https://${r2.accountId.trim()}.r2.cloudflarestorage.com`,
    publicUrl: (r2.publicUrl || '').trim().replace(/\/+$/, ''),
  };
}

function mapR2Error(err: unknown, fallbackMessage: string): AppError {
  if (err instanceof AppError) return err;
  const anyErr = err as { name?: string; message?: string; $metadata?: { httpStatusCode?: number } };
  const status = anyErr?.$metadata?.httpStatusCode;
  if (anyErr?.name === 'NoSuchKey' || anyErr?.name === 'NotFound' || status === 404) {
    return new AppError(404, 'R2_OBJECT_NOT_FOUND', 'Requested media object does not exist in Cloudflare R2.');
  }
  if (status === 401 || status === 403) {
    return new AppError(502, 'R2_AUTH_FAILED', 'Cloudflare R2 rejected access credentials or bucket permissions.');
  }
  return new AppError(
    502,
    'R2_OPERATION_FAILED',
    `${fallbackMessage}: ${anyErr?.message || 'Unknown Cloudflare R2 error'}`,
  );
}

export class CloudflareR2StorageAdapter {
  private readonly client: S3Client;
  private readonly bucket: string;
  private readonly publicUrl: string;

  constructor(r2: R2Config, clientOverride?: S3Client) {
    const validated = validateR2Config(r2);
    this.bucket = validated.bucket;
    this.publicUrl = validated.publicUrl;
    this.client =
      clientOverride ??
      new S3Client({
        region: 'auto',
        endpoint: validated.endpoint,
        credentials: {
          accessKeyId: validated.accessKeyId,
          secretAccessKey: validated.secretAccessKey,
        },
        forcePathStyle: true,
      });
  }

  get configuredPublicUrl(): string {
    return this.publicUrl;
  }

  async uploadBuffer(params: {
    key: string;
    body: Buffer;
    contentType: string;
    cacheControl?: string;
  }): Promise<{ bucket: string; key: string; etag?: string }> {
    try {
      const result = await this.client.send(
        new PutObjectCommand({
          Bucket: this.bucket,
          Key: params.key,
          Body: params.body,
          ContentType: params.contentType,
          ContentLength: params.body.length,
          CacheControl: params.cacheControl ?? 'private, max-age=3600',
        }),
      );
      return {
        bucket: this.bucket,
        key: params.key,
        etag: result.ETag,
      };
    } catch (err) {
      throw mapR2Error(err, 'Failed to upload object to Cloudflare R2');
    }
  }

  async headObject(key: string): Promise<{
    exists: boolean;
    contentLength?: number;
    contentType?: string;
  }> {
    try {
      const res = await this.client.send(
        new HeadObjectCommand({ Bucket: this.bucket, Key: key }),
      );
      return {
        exists: true,
        contentLength: res.ContentLength,
        contentType: res.ContentType,
      };
    } catch (err) {
      const anyErr = err as { name?: string; $metadata?: { httpStatusCode?: number } };
      if (anyErr?.name === 'NotFound' || anyErr?.$metadata?.httpStatusCode === 404) {
        return { exists: false };
      }
      throw mapR2Error(err, 'Failed to inspect object metadata in Cloudflare R2');
    }
  }

  async getObjectStream(params: {
    key: string;
    rangeHeader?: string;
  }): Promise<R2StreamResult> {
    try {
      const res = await this.client.send(
        new GetObjectCommand({
          Bucket: this.bucket,
          Key: params.key,
          ...(params.rangeHeader ? { Range: params.rangeHeader } : {}),
        }),
      );

      if (!res.Body) {
        throw new AppError(404, 'R2_EMPTY_BODY', 'Cloudflare R2 returned an empty object body.');
      }

      const bodyStream =
        res.Body instanceof Readable
          ? res.Body
          : Readable.fromWeb(res.Body.transformToWebStream() as any);

      return {
        stream: bodyStream,
        contentType: res.ContentType || 'application/octet-stream',
        contentLength: res.ContentLength,
        contentRange: res.ContentRange,
        statusCode: res.ContentRange ? 206 : 200,
      };
    } catch (err) {
      throw mapR2Error(err, 'Failed to retrieve object stream from Cloudflare R2');
    }
  }

  async getSignedReadUrl(key: string, expiresInSeconds = 300): Promise<string> {
    try {
      const command = new GetObjectCommand({
        Bucket: this.bucket,
        Key: key,
      });
      return await getSignedUrl(this.client, command, {
        expiresIn: expiresInSeconds,
      });
    } catch (err) {
      throw mapR2Error(err, 'Failed to mint presigned R2 URL');
    }
  }

  async deleteObject(key: string): Promise<void> {
    if (!key) return;
    try {
      await this.client.send(
        new DeleteObjectCommand({
          Bucket: this.bucket,
          Key: key,
        }),
      );
    } catch (err) {
      const anyErr = err as { name?: string; $metadata?: { httpStatusCode?: number } };
      if (anyErr?.name === 'NoSuchKey' || anyErr?.$metadata?.httpStatusCode === 404) {
        return;
      }
      throw mapR2Error(err, 'Failed to delete object from Cloudflare R2');
    }
  }
}
