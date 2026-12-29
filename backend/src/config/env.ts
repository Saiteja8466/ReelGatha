import crypto from 'node:crypto';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import dotenv from 'dotenv';

dotenv.config();

export type DbMode = 'sqlite' | 'postgres';
export type StorageMode = 'local_fs' | 'cloudflare_r2' | 'supabase_storage';
export type RazorpayMode = 'sandbox_local' | 'razorpay_test' | 'razorpay_live';

export interface AppConfig {
  port: number;
  nodeEnv: string;
  isProduction: boolean;
  corsOrigins: string[];
  jwtSecret: string;
  streamSigningSecret: string;
  dbMode: DbMode;
  sqlitePath: string;
  databaseUrl: string;
  supabaseUrl: string;
  supabaseServiceRoleKey: string;
  razorpayMode: RazorpayMode;
  razorpayKeyId: string;
  razorpayKeySecret: string;
  razorpayWebhookSecret: string;
  storageMode: StorageMode;
  uploadDir: string;
  publicBaseUrl: string;
  maxVideoUploadBytes: number;
  ffmpegAvailable: boolean;
  cloudflareR2: {
    accountId: string;
    bucket: string;
    accessKeyId: string;
    secretAccessKey: string;
    publicUrl: string;
  };
  adminBootstrapEmail: string;
  adminBootstrapPassword: string;
  adminBootstrapName: string;
}

function detectFfmpeg(): boolean {
  try {
    execFileSync('ffmpeg', ['-version'], { stdio: 'ignore' });
    return true;
  } catch {
    return false;
  }
}

export function loadConfig(overrides: Partial<AppConfig> = {}): AppConfig {
  const nodeEnv = process.env.NODE_ENV || 'development';
  const isProduction = nodeEnv === 'production';

  const jwtSecret =
    overrides.jwtSecret ||
    process.env.JWT_SECRET ||
    (isProduction
      ? (() => {
          throw new Error('JWT_SECRET must be set in production');
        })()
      : crypto.randomBytes(32).toString('hex'));

  const streamSigningSecret =
    overrides.streamSigningSecret ||
    process.env.STREAM_SIGNING_SECRET ||
    (isProduction
      ? (() => {
          throw new Error('STREAM_SIGNING_SECRET must be set in production');
        })()
      : crypto.randomBytes(32).toString('hex'));

  const razorpayKeyId = overrides.razorpayKeyId ?? (process.env.RAZORPAY_KEY_ID || '');
  const razorpayKeySecret = overrides.razorpayKeySecret ?? (process.env.RAZORPAY_KEY_SECRET || '');
  const rawRpMode = overrides.razorpayMode ?? (process.env.RAZORPAY_MODE as RazorpayMode | undefined);
  const razorpayMode: RazorpayMode =
    rawRpMode ||
    (razorpayKeyId.startsWith('rzp_live_') && razorpayKeySecret
      ? 'razorpay_live'
      : razorpayKeyId.startsWith('rzp_test_') && razorpayKeySecret
      ? 'razorpay_test'
      : 'sandbox_local');

  const rawStorageMode = overrides.storageMode ?? (process.env.STORAGE_MODE as StorageMode | undefined);
  const storageMode: StorageMode = rawStorageMode || 'local_fs';
  const uploadDir = path.resolve(
    overrides.uploadDir || process.env.UPLOAD_DIR || './storage',
  );
  const maxMb = Number(process.env.MAX_VIDEO_UPLOAD_MB || '50');

  if (!fs.existsSync(uploadDir)) {
    fs.mkdirSync(uploadDir, { recursive: true });
  }

  return {
    port: Number(overrides.port ?? process.env.PORT ?? 4000),
    nodeEnv,
    isProduction,
    corsOrigins: (
      process.env.CORS_ORIGINS ||
      'http://localhost:3000,http://127.0.0.1:3000,http://localhost:8080'
    )
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean),
    jwtSecret,
    streamSigningSecret,
    dbMode: overrides.dbMode ?? ((process.env.DB_MODE as DbMode) || 'sqlite'),
    sqlitePath: overrides.sqlitePath || process.env.SQLITE_PATH || './data/reelgatha.db',
    databaseUrl: overrides.databaseUrl ?? (process.env.DATABASE_URL || ''),
    supabaseUrl: overrides.supabaseUrl ?? (process.env.SUPABASE_URL || ''),
    supabaseServiceRoleKey: overrides.supabaseServiceRoleKey ?? (process.env.SUPABASE_SERVICE_ROLE_KEY || ''),
    razorpayMode,
    razorpayKeyId,
    razorpayKeySecret,
    razorpayWebhookSecret:
      overrides.razorpayWebhookSecret ??
      (process.env.RAZORPAY_WEBHOOK_SECRET ||
        razorpayKeySecret ||
        crypto.createHash('sha256').update(jwtSecret).digest('hex')),
    storageMode,
    uploadDir,
    publicBaseUrl: overrides.publicBaseUrl || process.env.PUBLIC_BASE_URL || 'http://localhost:4000',
    maxVideoUploadBytes: (Number.isFinite(maxMb) && maxMb > 0 ? maxMb : 50) * 1024 * 1024,
    ffmpegAvailable: detectFfmpeg(),
    cloudflareR2: overrides.cloudflareR2 ?? {
      accountId: process.env.CLOUDFLARE_R2_ACCOUNT_ID || '',
      bucket: process.env.CLOUDFLARE_R2_BUCKET || '',
      accessKeyId: process.env.CLOUDFLARE_R2_ACCESS_KEY_ID || '',
      secretAccessKey: process.env.CLOUDFLARE_R2_SECRET_ACCESS_KEY || '',
      publicUrl: process.env.CLOUDFLARE_R2_PUBLIC_URL || '',
    },
    adminBootstrapEmail:
      overrides.adminBootstrapEmail ?? process.env.ADMIN_BOOTSTRAP_EMAIL ?? '',
    adminBootstrapPassword:
      overrides.adminBootstrapPassword ?? process.env.ADMIN_BOOTSTRAP_PASSWORD ?? '',
    adminBootstrapName:
      overrides.adminBootstrapName ??
      process.env.ADMIN_BOOTSTRAP_NAME ??
      'ReelGatha Admin',
  };
}
