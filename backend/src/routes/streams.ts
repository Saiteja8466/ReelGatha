import fs from 'node:fs';
import path from 'node:path';
import { Router } from 'express';
import type { AppConfig } from '../config/env.js';
import type { DatabaseClient } from '../db/database.js';
import { createAuthMiddleware } from '../middleware/auth.js';
import { AppError, asyncHandler } from '../middleware/errorHandler.js';
import { evaluateEpisodeAccess } from '../services/entitlementService.js';
import {
  getR2Adapter,
  resolveSafeObjectPath,
} from '../services/storageService.js';
import { signStreamToken, verifyStreamToken } from '../utils/crypto.js';

function escapeXml(input: string): string {
  return input
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;');
}

export function createStreamsRouter(db: DatabaseClient, config: AppConfig): Router {
  const router = Router();
  const { optionalAuth } = createAuthMiddleware(db, config);

  // Dynamic SVG artwork generator for dramas & episodes without custom uploaded images
  router.get(
    '/media/poster/:seriesId.svg',
    asyncHandler((req, res) => {
      const series = db.get<{
        id: string;
        title: string;
        language: string;
        total_episodes: number;
      }>('SELECT id, title, language, total_episodes FROM series WHERE id = ?', req.params.seriesId);
      const title = escapeXml(series?.title || 'ReelGatha Original');
      const meta = escapeXml(
        `${(series?.language || 'en').toUpperCase()} • ${series?.total_episodes ?? 30} EPISODES`,
      );
      const svg = `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="540" height="810" viewBox="0 0 540 810">
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#18181F"/>
      <stop offset="60%" stop-color="#09090B"/>
      <stop offset="100%" stop-color="#261E0A"/>
    </linearGradient>
    <radialGradient id="glow" cx="75%" cy="22%" r="55%">
      <stop offset="0%" stop-color="#F5C451" stop-opacity="0.32"/>
      <stop offset="100%" stop-color="#09090B" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <rect width="540" height="810" fill="url(#bg)"/>
  <rect width="540" height="810" fill="url(#glow)"/>
  <rect x="24" y="24" width="492" height="762" rx="22" fill="none" stroke="#F5C451" stroke-opacity="0.28" stroke-width="2"/>
  <text x="48" y="84" fill="#F5C451" font-family="system-ui,sans-serif" font-size="18" font-weight="700" letter-spacing="4">REELGATHA</text>
  <text x="48" y="640" fill="#F5F5F7" font-family="system-ui,sans-serif" font-size="34" font-weight="700">${title.slice(0, 26)}</text>
  <text x="48" y="688" fill="#A1A1AA" font-family="system-ui,sans-serif" font-size="18">${meta}</text>
  <rect x="48" y="720" width="168" height="36" rx="18" fill="#F5C451"/>
  <text x="72" y="744" fill="#09090B" font-family="system-ui,sans-serif" font-size="15" font-weight="800">VERTICAL DRAMA</text>
</svg>`;
      res.setHeader('Content-Type', 'image/svg+xml; charset=utf-8');
      res.setHeader('Cache-Control', 'public, max-age=3600');
      res.send(svg);
    }),
  );

  router.get(
    '/media/banner/:seriesId.svg',
    asyncHandler((req, res) => {
      const series = db.get<{ title: string; language: string }>(
        'SELECT title, language FROM series WHERE id = ?',
        req.params.seriesId,
      );
      const title = escapeXml(series?.title || 'ReelGatha Premiere');
      const svg = `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="720" viewBox="0 0 1280 720">
  <defs>
    <linearGradient id="g" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#09090B"/>
      <stop offset="100%" stop-color="#221908"/>
    </linearGradient>
  </defs>
  <rect width="1280" height="720" fill="url(#g)"/>
  <circle cx="1020" cy="180" r="260" fill="#F5C451" fill-opacity="0.14"/>
  <text x="80" y="140" fill="#F5C451" font-family="system-ui,sans-serif" font-size="22" font-weight="700" letter-spacing="5">EVERY REEL HAS A STORY</text>
  <text x="80" y="420" fill="#FFFFFF" font-family="system-ui,sans-serif" font-size="56" font-weight="800">${title.slice(0, 36)}</text>
</svg>`;
      res.setHeader('Content-Type', 'image/svg+xml; charset=utf-8');
      res.setHeader('Cache-Control', 'public, max-age=3600');
      res.send(svg);
    }),
  );

  router.get(
    '/media/thumbnail/:episodeId.svg',
    asyncHandler((req, res) => {
      const ep = db.get<{ title: string; episode_number: number }>(
        'SELECT title, episode_number FROM episodes WHERE id = ?',
        req.params.episodeId,
      );
      const title = escapeXml(ep?.title || 'Episode Preview');
      const badge = `EP ${ep?.episode_number ?? 1}`;
      const svg = `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="480" height="270" viewBox="0 0 480 270">
  <rect width="480" height="270" fill="#18181F"/>
  <rect x="20" y="20" width="90" height="32" rx="8" fill="#F5C451"/>
  <text x="36" y="42" fill="#09090B" font-family="system-ui,sans-serif" font-size="16" font-weight="800">${badge}</text>
  <text x="20" y="220" fill="#F5F5F7" font-family="system-ui,sans-serif" font-size="20" font-weight="700">${title.slice(0, 34)}</text>
</svg>`;
      res.setHeader('Content-Type', 'image/svg+xml; charset=utf-8');
      res.setHeader('Cache-Control', 'public, max-age=3600');
      res.send(svg);
    }),
  );

  // Public artwork files ONLY (posters, banners, thumbnails). Videos require signed playback token!
  router.get(
    '/media/files/:category/:filename',
    asyncHandler(async (req, res) => {
      const category = String(req.params.category);
      const filename = String(req.params.filename);
      if (!['posters', 'banners', 'thumbnails'].includes(category)) {
        throw new AppError(
          403,
          'DIRECT_VIDEO_ACCESS_FORBIDDEN',
          'Videos must be streamed via an authorized playback session token.',
        );
      }
      const objectKey = `${category}/${path.basename(filename)}`;
      if (config.storageMode === 'cloudflare_r2') {
        const r2 = getR2Adapter(config);
        const obj = await r2.getObjectStream({ key: objectKey });
        res.setHeader('Content-Type', obj.contentType);
        res.setHeader('Cache-Control', 'public, max-age=86400');
        if (obj.contentLength !== undefined) {
          res.setHeader('Content-Length', String(obj.contentLength));
        }
        obj.stream.pipe(res);
        return;
      }
      const fullPath = resolveSafeObjectPath(config.uploadDir, objectKey);
      if (!fs.existsSync(fullPath)) {
        throw new AppError(404, 'MEDIA_NOT_FOUND', 'Requested artwork file was not found.');
      }
      res.sendFile(fullPath);
    }),
  );

  // Protected Episode Playback Authorization -> issues signed stream URL ONLY if entitled
  router.post(
    '/episodes/:episodeId/playback-session',
    optionalAuth,
    asyncHandler((req, res) => {
      const episodeId = String(req.params.episodeId);
      const episode = db.get<any>('SELECT * FROM episodes WHERE id = ?', episodeId);
      if (!episode) {
        throw new AppError(404, 'EPISODE_NOT_FOUND', 'Episode not found.');
      }
      const series = db.get<any>('SELECT * FROM series WHERE id = ?', episode.series_id);
      if (!series) {
        throw new AppError(404, 'SERIES_NOT_FOUND', 'Parent series not found.');
      }

      const userId = req.authUser?.id ?? null;
      const isAdmin = Boolean(req.authUser?.adminRole);
      const decision = evaluateEpisodeAccess(db, {
        userId,
        isAdmin,
        series,
        episode,
      });

      if (!decision.allowed) {
        throw new AppError(
          403,
          decision.requiresLogin ? 'LOGIN_REQUIRED' : 'EPISODE_LOCKED',
          decision.requiresLogin
            ? 'Episodes 7+ require a free ReelGatha account. Sign in to unlock with a Rewarded Ad, Wallet Coins, ₹2 Series Pass, or ₹699 Membership.'
            : 'This episode is locked. Watch a rewarded ad, spend wallet coins, get the ₹2 24h Series Pass, or subscribe to Gold Membership.',
          decision,
        );
      }

      const resumeRow = userId
        ? db.get<{ progress_seconds: number }>(
            'SELECT progress_seconds FROM user_watch_history WHERE user_id = ? AND episode_id = ?',
            userId,
            episode.id,
          )
        : undefined;

      const asset = episode.video_asset_ref
        ? db.get<any>('SELECT * FROM video_assets WHERE id = ?', episode.video_asset_ref)
        : undefined;

      if (!asset) {
        res.json({
          authorized: true,
          hasVideoMedia: false,
          reason: decision.reason,
          expiresAt: decision.expiresAt,
          episodeId: episode.id,
          seriesId: series.id,
          durationSeconds: episode.duration_seconds,
          resumePositionSeconds: resumeRow?.progress_seconds ?? 0,
          streamUrl: null,
          streamType: 'unattached',
          message:
            'Episode is unlocked, but no video file has been uploaded for this episode yet. Upload an MP4/WebM or HLS URL in the Admin Dashboard.',
        });
        return;
      }

      if (asset.storage_provider === 'external_hls' && asset.hls_manifest_url) {
        res.json({
          authorized: true,
          hasVideoMedia: true,
          reason: decision.reason,
          expiresAt: decision.expiresAt,
          episodeId: episode.id,
          seriesId: series.id,
          durationSeconds: asset.duration_seconds || episode.duration_seconds,
          resumePositionSeconds: resumeRow?.progress_seconds ?? 0,
          streamType: 'hls',
          streamUrl: asset.hls_manifest_url,
        });
        return;
      }

      const streamToken = signStreamToken(
        {
          episodeId: episode.id,
          assetId: asset.id,
          userId,
          accessReason: decision.reason,
        },
        config.streamSigningSecret,
        600,
      );

      res.json({
        authorized: true,
        hasVideoMedia: true,
        reason: decision.reason,
        expiresAt: decision.expiresAt,
        episodeId: episode.id,
        seriesId: series.id,
        durationSeconds: asset.duration_seconds || episode.duration_seconds,
        resumePositionSeconds: resumeRow?.progress_seconds ?? 0,
        streamType: asset.mime_type === 'application/vnd.apple.mpegurl' ? 'hls' : 'mp4_range',
        streamUrl: `${config.publicBaseUrl}/api/v1/streams/play/${episode.id}?token=${encodeURIComponent(streamToken)}`,
      });
    }),
  );

  // HTTP 206 Partial Content Byte-Range Video Streaming protected by HMAC token
  router.get(
    '/streams/play/:episodeId',
    asyncHandler(async (req, res) => {
      const token = String(req.query.token || '');
      const claims = verifyStreamToken(token, config.streamSigningSecret);
      if (!claims || claims.episodeId !== req.params.episodeId) {
        throw new AppError(403, 'INVALID_STREAM_TOKEN', 'Stream token is invalid or expired.');
      }

      const asset = db.get<{
        id: string;
        storage_provider: string;
        object_key: string;
        mime_type: string;
        playback_url: string | null;
      }>('SELECT id, storage_provider, object_key, mime_type, playback_url FROM video_assets WHERE id = ?', claims.assetId);

      if (!asset) {
        throw new AppError(404, 'VIDEO_ASSET_NOT_FOUND', 'Video asset does not exist.');
      }

      if (asset.storage_provider === 'cloudflare_r2') {
        const r2 = getR2Adapter(config);
        if (req.query.presign === '1') {
          const signedUrl = await r2.getSignedReadUrl(asset.object_key, 300);
          res.redirect(302, signedUrl);
          return;
        }
        const rangeHeader = req.headers.range;
        const r2Obj = await r2.getObjectStream({
          key: asset.object_key,
          rangeHeader,
        });
        res.status(r2Obj.statusCode);
        res.setHeader('Accept-Ranges', 'bytes');
        res.setHeader('Content-Type', asset.mime_type || r2Obj.contentType || 'video/mp4');
        res.setHeader('Cache-Control', 'private, max-age=300');
        if (r2Obj.contentRange) {
          res.setHeader('Content-Range', r2Obj.contentRange);
        }
        if (r2Obj.contentLength !== undefined) {
          res.setHeader('Content-Length', String(r2Obj.contentLength));
        }
        r2Obj.stream.pipe(res);
        return;
      }

      if (asset.storage_provider === 'local_fs') {
        const filePath = resolveSafeObjectPath(config.uploadDir, asset.object_key);
        if (!fs.existsSync(filePath)) {
          throw new AppError(404, 'VIDEO_FILE_MISSING', 'Video media file is missing on server storage.');
        }

        const stat = fs.statSync(filePath);
        const totalSize = stat.size;
        const rangeHeader = req.headers.range;

        res.setHeader('Accept-Ranges', 'bytes');
        res.setHeader('Content-Type', asset.mime_type || 'video/mp4');
        res.setHeader('Cache-Control', 'private, max-age=300');

        if (!rangeHeader) {
          res.status(200);
          res.setHeader('Content-Length', String(totalSize));
          fs.createReadStream(filePath).pipe(res);
          return;
        }

        const match = /^bytes=(\d*)-(\d*)$/.exec(rangeHeader.trim());
        if (!match) {
          res.status(416).setHeader('Content-Range', `bytes */${totalSize}`).end();
          return;
        }

        const start = match[1] ? Number.parseInt(match[1], 10) : 0;
        const requestedEnd = match[2] ? Number.parseInt(match[2], 10) : Math.min(start + 1024 * 1024 - 1, totalSize - 1);
        const end = Math.min(requestedEnd, totalSize - 1);

        if (Number.isNaN(start) || Number.isNaN(end) || start > end || start >= totalSize) {
          res.status(416).setHeader('Content-Range', `bytes */${totalSize}`).end();
          return;
        }

        const chunkSize = end - start + 1;
        res.status(206);
        res.setHeader('Content-Range', `bytes ${start}-${end}/${totalSize}`);
        res.setHeader('Content-Length', String(chunkSize));
        fs.createReadStream(filePath, { start, end }).pipe(res);
        return;
      }

      if (asset.playback_url) {
        res.redirect(302, asset.playback_url);
        return;
      }

      throw new AppError(404, 'UNSUPPORTED_STREAM_PROVIDER', 'Video asset has no streamable location.');
    }),
  );

  return router;
}
