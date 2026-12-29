import crypto from 'node:crypto';

export function newId(): string {
  return crypto.randomUUID();
}

export function nowIso(date: Date = new Date()): string {
  return date.toISOString();
}

/**
 * Computes YYYY-MM-DD in India Standard Time (`Asia/Kolkata`, UTC+05:30).
 */
export function istDateKey(date: Date = new Date()): string {
  const istMs = date.getTime() + (5 * 60 + 30) * 60 * 1000;
  return new Date(istMs).toISOString().slice(0, 10);
}

/**
 * Derives a cryptographic scrypt hash with per-user random salt.
 */
export function hashPassword(password: string): string {
  const salt = crypto.randomBytes(16).toString('hex');
  const derived = crypto.scryptSync(password, salt, 64).toString('hex');
  return `${salt}:${derived}`;
}

export function verifyPassword(password: string, stored: string): boolean {
  const parts = stored.split(':');
  if (parts.length !== 2) return false;
  const [salt, expectedHex] = parts;
  if (!salt || !expectedHex) return false;
  const derived = crypto.scryptSync(password, salt, 64);
  const expected = Buffer.from(expectedHex, 'hex');
  if (derived.length !== expected.length) return false;
  return crypto.timingSafeEqual(derived, expected);
}

function base64UrlEncode(input: Buffer | string): string {
  const buf = typeof input === 'string' ? Buffer.from(input, 'utf8') : input;
  return buf.toString('base64url');
}

function base64UrlDecode(input: string): string {
  return Buffer.from(input, 'base64url').toString('utf8');
}

export interface JwtClaims {
  sub: string;
  email: string;
  role: string;
  adminRole?: string | null;
  type: 'access' | 'refresh';
  iat: number;
  exp: number;
}

export function signJwt(
  payload: Omit<JwtClaims, 'iat' | 'exp'>,
  secret: string,
  expiresInSeconds: number,
  now: Date = new Date(),
): string {
  const iat = Math.floor(now.getTime() / 1000);
  const exp = iat + expiresInSeconds;
  const header = base64UrlEncode(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const body = base64UrlEncode(JSON.stringify({ ...payload, iat, exp }));
  const data = `${header}.${body}`;
  const sig = crypto
    .createHmac('sha256', secret)
    .update(data)
    .digest('base64url');
  return `${data}.${sig}`;
}

export function verifyJwt(
  token: string,
  secret: string,
  now: Date = new Date(),
): JwtClaims | null {
  const segments = token.split('.');
  if (segments.length !== 3) return null;
  const [header, body, sig] = segments;
  if (!header || !body || !sig) return null;

  const expected = crypto
    .createHmac('sha256', secret)
    .update(`${header}.${body}`)
    .digest();
  const actual = Buffer.from(sig, 'base64url');
  if (expected.length !== actual.length || !crypto.timingSafeEqual(expected, actual)) {
    return null;
  }

  try {
    const claims = JSON.parse(base64UrlDecode(body)) as JwtClaims;
    const nowSec = Math.floor(now.getTime() / 1000);
    if (!claims.sub || typeof claims.exp !== 'number' || claims.exp <= nowSec) {
      return null;
    }
    return claims;
  } catch {
    return null;
  }
}

export interface StreamTokenPayload {
  episodeId: string;
  assetId: string;
  userId: string | null;
  accessReason: string;
  exp: number;
}

export function signStreamToken(
  payload: Omit<StreamTokenPayload, 'exp'>,
  secret: string,
  ttlSeconds = 900,
  now: Date = new Date(),
): string {
  const exp = Math.floor(now.getTime() / 1000) + ttlSeconds;
  const data = base64UrlEncode(JSON.stringify({ ...payload, exp }));
  const sig = crypto
    .createHmac('sha256', secret)
    .update(data)
    .digest('base64url');
  return `${data}.${sig}`;
}

export function verifyStreamToken(
  token: string,
  secret: string,
  now: Date = new Date(),
): StreamTokenPayload | null {
  const parts = token.split('.');
  if (parts.length !== 2) return null;
  const [data, sig] = parts;
  if (!data || !sig) return null;
  const expected = crypto.createHmac('sha256', secret).update(data).digest();
  const actual = Buffer.from(sig, 'base64url');
  if (expected.length !== actual.length || !crypto.timingSafeEqual(expected, actual)) {
    return null;
  }
  try {
    const decoded = JSON.parse(base64UrlDecode(data)) as StreamTokenPayload;
    const nowSec = Math.floor(now.getTime() / 1000);
    if (!decoded.episodeId || !decoded.assetId || decoded.exp <= nowSec) {
      return null;
    }
    return decoded;
  } catch {
    return null;
  }
}

export function createHmacSha256Hex(payload: string | Buffer, secret: string): string {
  return crypto.createHmac('sha256', secret).update(payload).digest('hex');
}

export function verifyHmacSha256Hex(
  payload: string | Buffer,
  secret: string,
  providedHex: string,
): boolean {
  if (!providedHex || !/^[0-9a-f]+$/i.test(providedHex)) return false;
  const expected = crypto.createHmac('sha256', secret).update(payload).digest();
  const actual = Buffer.from(providedHex, 'hex');
  if (expected.length !== actual.length) return false;
  return crypto.timingSafeEqual(expected, actual);
}
