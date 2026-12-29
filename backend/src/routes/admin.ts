import { Router } from 'express';
import multer from 'multer';
import type { AppConfig } from '../config/env.js';
import type { DatabaseClient } from '../db/database.js';
import { createAuthMiddleware } from '../middleware/auth.js';
import { AppError, asyncHandler } from '../middleware/errorHandler.js';
import {
  reconcileRazorpayOrder,
  refundOrChargebackTransaction,
} from '../services/razorpayService.js';
import {
  deleteStoredAsset,
  persistUploadedBuffer,
} from '../services/storageService.js';
import { istDateKey, newId, nowIso } from '../utils/crypto.js';

function slugify(text: string): string {
  const cleaned = text
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
  return cleaned || `drama-${Date.now()}`;
}

export function createAdminRouter(db: DatabaseClient, config: AppConfig): Router {
  const router = Router();
  const { requireAdmin } = createAuthMiddleware(db, config);

  const imageUpload = multer({
    storage: multer.memoryStorage(),
    limits: { fileSize: 10 * 1024 * 1024 },
  });

  const videoUpload = multer({
    storage: multer.memoryStorage(),
    limits: { fileSize: config.maxVideoUploadBytes },
  });

  function syncSeriesEpisodeCount(seriesId: string): void {
    const count =
      db.get<{ cnt: number }>(
        'SELECT COUNT(*) AS cnt FROM episodes WHERE series_id = ?',
        seriesId,
      )?.cnt ?? 0;
    db.run(
      'UPDATE series SET total_episodes = ?, updated_at = ? WHERE id = ?',
      count,
      nowIso(),
      seriesId,
    );
  }

  // 1. Platform Overview & Analytics
  router.get(
    '/overview',
    requireAdmin(),
    asyncHandler((_req, res) => {
      const todayIst = istDateKey();
      const nowStr = nowIso();

      const usersTotal = db.get<{ cnt: number }>('SELECT COUNT(*) AS cnt FROM profiles')?.cnt ?? 0;
      const usersActive =
        db.get<{ cnt: number }>('SELECT COUNT(*) AS cnt FROM profiles WHERE is_active = 1')?.cnt ?? 0;
      const seriesTotal = db.get<{ cnt: number }>('SELECT COUNT(*) AS cnt FROM series')?.cnt ?? 0;
      const seriesPublished =
        db.get<{ cnt: number }>(
          "SELECT COUNT(*) AS cnt FROM series WHERE publication_status = 'published'",
        )?.cnt ?? 0;
      const episodesTotal = db.get<{ cnt: number }>('SELECT COUNT(*) AS cnt FROM episodes')?.cnt ?? 0;
      const videoAssetsReady =
        db.get<{ cnt: number }>(
          "SELECT COUNT(*) AS cnt FROM video_assets WHERE processing_status = 'ready'",
        )?.cnt ?? 0;
      const totalViews =
        db.get<{ total: number }>('SELECT COALESCE(SUM(view_count), 0) AS total FROM series')
          ?.total ?? 0;
      const activeSubscriptions =
        db.get<{ cnt: number }>(
          `SELECT COUNT(*) AS cnt FROM subscriptions
           WHERE status IN ('active', 'grace_period', 'cancelled')
             AND revoked_at IS NULL AND current_period_end > ?`,
          nowStr,
        )?.cnt ?? 0;
      const activeSeriesPasses =
        db.get<{ cnt: number }>(
          `SELECT COUNT(*) AS cnt FROM series_purchases
           WHERE status = 'active' AND revoked_at IS NULL AND expires_at > ?`,
          nowStr,
        )?.cnt ?? 0;
      const grossRevenuePaise =
        db.get<{ total: number }>(
          `SELECT COALESCE(SUM(amount_paise), 0) AS total FROM payment_transactions WHERE status = 'verified'`,
        )?.total ?? 0;
      const refundedPaise =
        db.get<{ total: number }>(
          `SELECT COALESCE(SUM(amount_paise), 0) AS total FROM payment_transactions WHERE status IN ('refunded', 'chargeback')`,
        )?.total ?? 0;
      const rewardedAdsToday =
        db.get<{ total: number }>(
          'SELECT COALESCE(SUM(unlocks_used), 0) AS total FROM daily_ad_limits WHERE quota_date_ist = ?',
          todayIst,
        )?.total ?? 0;
      const rewardedAdsTotal =
        db.get<{ cnt: number }>(
          "SELECT COUNT(*) AS cnt FROM episode_unlocks WHERE unlock_source = 'rewarded_ad'",
        )?.cnt ?? 0;
      const openTickets =
        db.get<{ cnt: number }>(
          "SELECT COUNT(*) AS cnt FROM support_tickets WHERE status IN ('open', 'in_progress')",
        )?.cnt ?? 0;

      res.json({
        kpis: {
          usersTotal,
          usersActive,
          seriesTotal,
          seriesPublished,
          episodesTotal,
          videoAssetsReady,
          totalViews,
          activeSubscriptions,
          activeSeriesPasses,
          grossRevenuePaise,
          grossRevenueInr: Number((grossRevenuePaise / 100).toFixed(2)),
          refundedPaise,
          refundedInr: Number((refundedPaise / 100).toFixed(2)),
          rewardedAdsToday,
          rewardedAdsTotal,
          openTickets,
        },
        capabilities: {
          dbMode: config.dbMode,
          storageMode: config.storageMode,
          razorpayMode: config.razorpayMode,
          ffmpegAvailable: config.ffmpegAvailable,
          maxVideoUploadMb: Math.round(config.maxVideoUploadBytes / (1024 * 1024)),
        },
      });
    }),
  );

  // 2. Dramas / Series CRUD & Media Upload
  router.get(
    '/series',
    requireAdmin(['super_admin', 'content_manager']),
    asyncHandler((_req, res) => {
      const rows = db.all<any>(
        `SELECT s.*, g.name_en AS genre_name,
                (SELECT COUNT(*) FROM seasons sn WHERE sn.series_id = s.id) AS season_count,
                (SELECT COUNT(*) FROM episodes e WHERE e.series_id = s.id AND e.video_asset_ref IS NOT NULL) AS uploaded_video_count
         FROM series s
         JOIN genres g ON g.id = s.primary_genre_id
         ORDER BY s.updated_at DESC`,
      );
      res.json({
        items: rows.map((r) => ({
          ...r,
          castInfo: (() => {
            try {
              return JSON.parse(r.cast_info || '[]');
            } catch {
              return [];
            }
          })(),
          posterUrl: r.poster_url?.startsWith('http')
            ? r.poster_url
            : `${config.publicBaseUrl}${r.poster_url}`,
          bannerUrl: r.banner_url?.startsWith('http')
            ? r.banner_url
            : `${config.publicBaseUrl}${r.banner_url}`,
        })),
      });
    }),
  );

  router.get(
    '/series/:seriesId',
    requireAdmin(['super_admin', 'content_manager']),
    asyncHandler((req, res) => {
      const series = db.get<any>(
        `SELECT s.*, g.name_en AS genre_name FROM series s JOIN genres g ON g.id = s.primary_genre_id WHERE s.id = ?`,
        req.params.seriesId,
      );
      if (!series) {
        throw new AppError(404, 'SERIES_NOT_FOUND', 'Series not found.');
      }
      const seasons = db.all(
        'SELECT * FROM seasons WHERE series_id = ? ORDER BY season_number ASC',
        series.id,
      );
      const episodes = db.all<any>(
        `SELECT e.*, va.storage_provider, va.mime_type, va.file_size_bytes, va.hls_manifest_url
         FROM episodes e
         LEFT JOIN video_assets va ON va.id = e.video_asset_ref
         WHERE e.series_id = ?
         ORDER BY e.episode_number ASC`,
        series.id,
      );

      res.json({
        series: {
          ...series,
          castInfo: JSON.parse(series.cast_info || '[]'),
          posterUrl: series.poster_url?.startsWith('http')
            ? series.poster_url
            : `${config.publicBaseUrl}${series.poster_url}`,
          bannerUrl: series.banner_url?.startsWith('http')
            ? series.banner_url
            : `${config.publicBaseUrl}${series.banner_url}`,
        },
        seasons,
        episodes: episodes.map((e) => ({
          ...e,
          thumbnailUrl: e.thumbnail_url?.startsWith('http')
            ? e.thumbnail_url
            : `${config.publicBaseUrl}${e.thumbnail_url || `/api/v1/media/thumbnail/${e.id}.svg`}`,
        })),
      });
    }),
  );

  router.post(
    '/series',
    requireAdmin(['super_admin', 'content_manager']),
    asyncHandler((req, res) => {
      const body = req.body as {
        title?: string;
        titleTe?: string;
        titleHi?: string;
        description?: string;
        genreId?: string;
        language?: 'en' | 'te' | 'hi';
        castInfo?: Array<{ name: string; role: string; characterName: string }>;
        freeEpisodeCount?: number;
        seriesPricePaise?: number;
        publicationStatus?: 'draft' | 'scheduled' | 'published' | 'archived';
        isFeatured?: boolean;
        isPopular?: boolean;
        isTrending?: boolean;
        isRecentlyAdded?: boolean;
        isRecommended?: boolean;
        isPremiumOnly?: boolean;
        releaseDate?: string;
        creatorHandle?: string;
      };

      const title = (body.title || '').trim();
      const description = (body.description || '').trim();
      if (!title || title.length < 2) {
        throw new AppError(400, 'INVALID_TITLE', 'Drama title is required.');
      }
      if (!description) {
        throw new AppError(400, 'INVALID_DESCRIPTION', 'Drama description is required.');
      }

      const genreId = body.genreId || 'genre_drama';
      const genre = db.get<{ id: string }>('SELECT id FROM genres WHERE id = ?', genreId);
      if (!genre) {
        throw new AppError(400, 'INVALID_GENRE', 'Selected genre does not exist.');
      }

      const id = `series_${newId().replace(/-/g, '').slice(0, 12)}`;
      const slug = `${slugify(title)}-${id.slice(-4)}`;
      const ts = nowIso();
      const releaseDate = body.releaseDate || ts.slice(0, 10);
      const status = body.publicationStatus || 'draft';

      db.transaction(() => {
        db.run(
          `INSERT INTO series (
            id, slug, title, title_te, title_hi, description, primary_genre_id, language,
            poster_url, banner_url, cast_info, total_episodes, free_episode_count, series_price_paise,
            is_featured, is_popular, is_recently_added, is_trending, is_recommended, is_premium_only,
            publication_status, release_date, creator_handle, created_at, updated_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
          id,
          slug,
          title,
          (body.titleTe || '').trim(),
          (body.titleHi || '').trim(),
          description,
          genreId,
          body.language || 'en',
          `/api/v1/media/poster/${id}.svg`,
          `/api/v1/media/banner/${id}.svg`,
          JSON.stringify(Array.isArray(body.castInfo) ? body.castInfo : []),
          Math.max(0, Number(body.freeEpisodeCount ?? 6)),
          Math.max(0, Number(body.seriesPricePaise ?? 200)),
          body.isFeatured ? 1 : 0,
          body.isPopular ? 1 : 0,
          body.isRecentlyAdded !== false ? 1 : 0,
          body.isTrending ? 1 : 0,
          body.isRecommended ? 1 : 0,
          body.isPremiumOnly ? 1 : 0,
          status,
          releaseDate,
          (body.creatorHandle || '@ReelGathaOriginals').trim(),
          ts,
          ts,
        );

        db.run(
          `INSERT INTO seasons (id, series_id, season_number, title, description, publication_status, release_date, created_at, updated_at)
           VALUES (?, ?, 1, 'Season 1', ?, 'published', ?, ?, ?)`,
          `${id}_s1`,
          id,
          `First season of ${title}`,
          releaseDate,
          ts,
          ts,
        );
      });

      const created = db.get('SELECT * FROM series WHERE id = ?', id);
      res.status(201).json({ series: created, defaultSeasonId: `${id}_s1` });
    }),
  );

  router.patch(
    '/series/:seriesId',
    requireAdmin(['super_admin', 'content_manager']),
    asyncHandler((req, res) => {
      const series = db.get<any>('SELECT * FROM series WHERE id = ?', req.params.seriesId);
      if (!series) {
        throw new AppError(404, 'SERIES_NOT_FOUND', 'Series not found.');
      }

      const b = req.body as Record<string, any>;
      const ts = nowIso();

      db.run(
        `UPDATE series SET
          title = ?, title_te = ?, title_hi = ?, description = ?,
          primary_genre_id = ?, language = ?, cast_info = ?,
          free_episode_count = ?, series_price_paise = ?,
          is_featured = ?, is_popular = ?, is_recently_added = ?,
          is_trending = ?, is_recommended = ?, is_premium_only = ?,
          publication_status = ?, release_date = ?, creator_handle = ?, updated_at = ?
         WHERE id = ?`,
        b.title !== undefined ? String(b.title).trim() : series.title,
        b.titleTe !== undefined ? String(b.titleTe).trim() : series.title_te,
        b.titleHi !== undefined ? String(b.titleHi).trim() : series.title_hi,
        b.description !== undefined ? String(b.description).trim() : series.description,
        b.genreId !== undefined ? String(b.genreId) : series.primary_genre_id,
        b.language !== undefined ? String(b.language) : series.language,
        b.castInfo !== undefined ? JSON.stringify(b.castInfo) : series.cast_info,
        b.freeEpisodeCount !== undefined ? Number(b.freeEpisodeCount) : series.free_episode_count,
        b.seriesPricePaise !== undefined ? Number(b.seriesPricePaise) : series.series_price_paise,
        b.isFeatured !== undefined ? (b.isFeatured ? 1 : 0) : series.is_featured,
        b.isPopular !== undefined ? (b.isPopular ? 1 : 0) : series.is_popular,
        b.isRecentlyAdded !== undefined ? (b.isRecentlyAdded ? 1 : 0) : series.is_recently_added,
        b.isTrending !== undefined ? (b.isTrending ? 1 : 0) : series.is_trending,
        b.isRecommended !== undefined ? (b.isRecommended ? 1 : 0) : series.is_recommended,
        b.isPremiumOnly !== undefined ? (b.isPremiumOnly ? 1 : 0) : series.is_premium_only,
        b.publicationStatus !== undefined ? String(b.publicationStatus) : series.publication_status,
        b.releaseDate !== undefined ? b.releaseDate : series.release_date,
        b.creatorHandle !== undefined ? String(b.creatorHandle).trim() : series.creator_handle,
        ts,
        series.id,
      );

      res.json({ series: db.get('SELECT * FROM series WHERE id = ?', series.id) });
    }),
  );

  router.delete(
    '/series/:seriesId',
    requireAdmin(['super_admin', 'content_manager']),
    asyncHandler(async (req, res) => {
      const confirmed =
        req.query.confirm === 'true' || (req.body as { confirm?: boolean })?.confirm === true;
      if (!confirmed) {
        throw new AppError(
          400,
          'DELETE_CONFIRMATION_REQUIRED',
          'Pass confirm=true to delete this drama series and its episodes.',
        );
      }

      const series = db.get<{ id: string }>('SELECT id FROM series WHERE id = ?', req.params.seriesId);
      if (!series) {
        throw new AppError(404, 'SERIES_NOT_FOUND', 'Series not found.');
      }

      const hasFinancialHistory =
        (db.get<{ cnt: number }>(
          'SELECT COUNT(*) AS cnt FROM payment_transactions WHERE series_id = ?',
          series.id,
        )?.cnt ?? 0) > 0 ||
        (db.get<{ cnt: number }>(
          'SELECT COUNT(*) AS cnt FROM series_purchases WHERE series_id = ?',
          series.id,
        )?.cnt ?? 0) > 0;

      if (hasFinancialHistory) {
        db.run(
          "UPDATE series SET publication_status = 'archived', updated_at = ? WHERE id = ?",
          nowIso(),
          series.id,
        );
        res.json({
          deleted: false,
          archived: true,
          seriesId: series.id,
          message:
            'Series was archived instead of hard-deleted to preserve verified payment and pass audit records.',
        });
        return;
      }

      const assets = db.all<{ storage_provider: string; object_key: string }>(
        'SELECT storage_provider, object_key FROM video_assets WHERE series_id = ?',
        series.id,
      );

      db.transaction(() => {
        db.run('DELETE FROM series WHERE id = ?', series.id);
      });

      for (const a of assets) {
        await deleteStoredAsset(config, a.storage_provider, a.object_key);
      }

      res.json({ deleted: true, archived: false, seriesId: series.id });
    }),
  );

  router.post(
    '/series/:seriesId/poster',
    requireAdmin(['super_admin', 'content_manager']),
    imageUpload.single('file'),
    asyncHandler(async (req, res) => {
      const series = db.get<{ id: string }>('SELECT id FROM series WHERE id = ?', req.params.seriesId);
      if (!series) {
        throw new AppError(404, 'SERIES_NOT_FOUND', 'Series not found.');
      }
      if (!req.file) {
        throw new AppError(400, 'FILE_REQUIRED', 'Upload a poster image in field "file".');
      }
      const stored = await persistUploadedBuffer(config, {
        category: 'posters',
        file: req.file,
        kind: 'image',
      });
      db.run(
        'UPDATE series SET poster_url = ?, updated_at = ? WHERE id = ?',
        stored.publicUrl,
        nowIso(),
        series.id,
      );
      res.status(201).json({
        posterUrl: stored.publicUrl.startsWith('http')
          ? stored.publicUrl
          : `${config.publicBaseUrl}${stored.publicUrl}`,
        storageProvider: stored.storageProvider,
      });
    }),
  );

  router.post(
    '/series/:seriesId/banner',
    requireAdmin(['super_admin', 'content_manager']),
    imageUpload.single('file'),
    asyncHandler(async (req, res) => {
      const series = db.get<{ id: string }>('SELECT id FROM series WHERE id = ?', req.params.seriesId);
      if (!series) {
        throw new AppError(404, 'SERIES_NOT_FOUND', 'Series not found.');
      }
      if (!req.file) {
        throw new AppError(400, 'FILE_REQUIRED', 'Upload a banner image in field "file".');
      }
      const stored = await persistUploadedBuffer(config, {
        category: 'banners',
        file: req.file,
        kind: 'image',
      });
      db.run(
        'UPDATE series SET banner_url = ?, updated_at = ? WHERE id = ?',
        stored.publicUrl,
        nowIso(),
        series.id,
      );
      res.status(201).json({
        bannerUrl: stored.publicUrl.startsWith('http')
          ? stored.publicUrl
          : `${config.publicBaseUrl}${stored.publicUrl}`,
        storageProvider: stored.storageProvider,
      });
    }),
  );

  // 3. Seasons
  router.post(
    '/series/:seriesId/seasons',
    requireAdmin(['super_admin', 'content_manager']),
    asyncHandler((req, res) => {
      const series = db.get<{ id: string }>('SELECT id FROM series WHERE id = ?', req.params.seriesId);
      if (!series) {
        throw new AppError(404, 'SERIES_NOT_FOUND', 'Series not found.');
      }
      const { seasonNumber, title, description, publicationStatus } = req.body as {
        seasonNumber?: number;
        title?: string;
        description?: string;
        publicationStatus?: string;
      };
      const num = Math.max(1, Number(seasonNumber || 1));
      const id = `${series.id}_s${num}`;
      const ts = nowIso();
      db.run(
        `INSERT INTO seasons (id, series_id, season_number, title, description, publication_status, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
        id,
        series.id,
        num,
        (title || `Season ${num}`).trim(),
        (description || '').trim(),
        publicationStatus || 'published',
        ts,
        ts,
      );
      res.status(201).json({ season: db.get('SELECT * FROM seasons WHERE id = ?', id) });
    }),
  );

  // 4. Episodes & Video Asset Uploads
  router.post(
    '/series/:seriesId/episodes',
    requireAdmin(['super_admin', 'content_manager']),
    asyncHandler((req, res) => {
      const series = db.get<{ id: string; free_episode_count: number }>(
        'SELECT id, free_episode_count FROM series WHERE id = ?',
        req.params.seriesId,
      );
      if (!series) {
        throw new AppError(404, 'SERIES_NOT_FOUND', 'Series not found.');
      }

      const b = req.body as {
        episodeNumber?: number;
        title?: string;
        description?: string;
        seasonId?: string;
        durationSeconds?: number;
        accessRule?: 'free' | 'standard' | 'premium_only';
        publicationStatus?: 'draft' | 'scheduled' | 'published' | 'archived';
        releaseDate?: string;
      };

      const maxRow = db.get<{ m: number }>(
        'SELECT COALESCE(MAX(episode_number), 0) AS m FROM episodes WHERE series_id = ?',
        series.id,
      );
      const epNum = Math.max(1, Number(b.episodeNumber || (maxRow?.m ?? 0) + 1));
      const epId = `${series.id}_ep_${epNum}`;
      const ts = nowIso();

      const accessRule =
        b.accessRule || (epNum <= series.free_episode_count ? 'free' : 'standard');

      let seasonId = b.seasonId || null;
      if (!seasonId) {
        seasonId =
          db.get<{ id: string }>(
            'SELECT id FROM seasons WHERE series_id = ? ORDER BY season_number ASC LIMIT 1',
            series.id,
          )?.id ?? null;
      }

      db.transaction(() => {
        const dup = db.get<{ id: string }>(
          'SELECT id FROM episodes WHERE series_id = ? AND episode_number = ?',
          series.id,
          epNum,
        );
        if (dup) {
          throw new AppError(
            409,
            'EPISODE_NUMBER_EXISTS',
            `Episode ${epNum} already exists in this series.`,
          );
        }

        db.run(
          `INSERT INTO episodes (
            id, series_id, season_id, episode_number, title, description, thumbnail_url,
            video_asset_id, duration_seconds, access_rule, publication_status, release_date,
            created_at, updated_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?, '', ?, ?, ?, ?, ?, ?)`,
          epId,
          series.id,
          seasonId,
          epNum,
          (b.title || `Ep ${epNum}`).trim(),
          (b.description || '').trim(),
          `/api/v1/media/thumbnail/${epId}.svg`,
          Math.max(1, Number(b.durationSeconds || 95)),
          accessRule,
          b.publicationStatus || 'draft',
          b.releaseDate || ts.slice(0, 10),
          ts,
          ts,
        );

        syncSeriesEpisodeCount(series.id);
      });

      res.status(201).json({ episode: db.get('SELECT * FROM episodes WHERE id = ?', epId) });
    }),
  );

  router.patch(
    '/episodes/:episodeId',
    requireAdmin(['super_admin', 'content_manager']),
    asyncHandler((req, res) => {
      const ep = db.get<any>('SELECT * FROM episodes WHERE id = ?', req.params.episodeId);
      if (!ep) {
        throw new AppError(404, 'EPISODE_NOT_FOUND', 'Episode not found.');
      }
      const b = req.body as Record<string, any>;
      db.run(
        `UPDATE episodes SET
          episode_number = ?, title = ?, description = ?, duration_seconds = ?,
          access_rule = ?, publication_status = ?, release_date = ?, season_id = ?, updated_at = ?
         WHERE id = ?`,
        b.episodeNumber !== undefined ? Number(b.episodeNumber) : ep.episode_number,
        b.title !== undefined ? String(b.title).trim() : ep.title,
        b.description !== undefined ? String(b.description).trim() : ep.description,
        b.durationSeconds !== undefined ? Number(b.durationSeconds) : ep.duration_seconds,
        b.accessRule !== undefined ? String(b.accessRule) : ep.access_rule,
        b.publicationStatus !== undefined ? String(b.publicationStatus) : ep.publication_status,
        b.releaseDate !== undefined ? b.releaseDate : ep.release_date,
        b.seasonId !== undefined ? b.seasonId : ep.season_id,
        nowIso(),
        ep.id,
      );
      res.json({ episode: db.get('SELECT * FROM episodes WHERE id = ?', ep.id) });
    }),
  );

  router.delete(
    '/episodes/:episodeId',
    requireAdmin(['super_admin', 'content_manager']),
    asyncHandler(async (req, res) => {
      const confirmed =
        req.query.confirm === 'true' || (req.body as { confirm?: boolean })?.confirm === true;
      if (!confirmed) {
        throw new AppError(
          400,
          'DELETE_CONFIRMATION_REQUIRED',
          'Pass confirm=true to delete this episode.',
        );
      }
      const ep = db.get<{ id: string; series_id: string; video_asset_ref: string | null }>(
        'SELECT id, series_id, video_asset_ref FROM episodes WHERE id = ?',
        req.params.episodeId,
      );
      if (!ep) {
        throw new AppError(404, 'EPISODE_NOT_FOUND', 'Episode not found.');
      }

      const asset = ep.video_asset_ref
        ? db.get<{ id: string; storage_provider: string; object_key: string }>(
            'SELECT id, storage_provider, object_key FROM video_assets WHERE id = ?',
            ep.video_asset_ref,
          )
        : undefined;

      db.transaction(() => {
        db.run('DELETE FROM episodes WHERE id = ?', ep.id);
        if (asset) {
          db.run('DELETE FROM video_assets WHERE id = ?', asset.id);
        }
        syncSeriesEpisodeCount(ep.series_id);
      });

      if (asset) {
        await deleteStoredAsset(config, asset.storage_provider, asset.object_key);
      }

      res.json({ deleted: true, episodeId: ep.id });
    }),
  );

  router.post(
    '/episodes/:episodeId/thumbnail',
    requireAdmin(['super_admin', 'content_manager']),
    imageUpload.single('file'),
    asyncHandler(async (req, res) => {
      const ep = db.get<{ id: string }>('SELECT id FROM episodes WHERE id = ?', req.params.episodeId);
      if (!ep) {
        throw new AppError(404, 'EPISODE_NOT_FOUND', 'Episode not found.');
      }
      if (!req.file) {
        throw new AppError(400, 'FILE_REQUIRED', 'Upload a thumbnail image in field "file".');
      }
      const stored = await persistUploadedBuffer(config, {
        category: 'thumbnails',
        file: req.file,
        kind: 'image',
      });
      db.run(
        'UPDATE episodes SET thumbnail_url = ?, updated_at = ? WHERE id = ?',
        stored.publicUrl,
        nowIso(),
        ep.id,
      );
      res.status(201).json({
        thumbnailUrl: stored.publicUrl.startsWith('http')
          ? stored.publicUrl
          : `${config.publicBaseUrl}${stored.publicUrl}`,
      });
    }),
  );

  router.post(
    '/episodes/:episodeId/video',
    requireAdmin(['super_admin', 'content_manager']),
    videoUpload.single('file'),
    asyncHandler(async (req, res) => {
      const ep = db.get<{ id: string; series_id: string; duration_seconds: number }>(
        'SELECT id, series_id, duration_seconds FROM episodes WHERE id = ?',
        req.params.episodeId,
      );
      if (!ep) {
        throw new AppError(404, 'EPISODE_NOT_FOUND', 'Episode not found.');
      }
      if (!req.file) {
        throw new AppError(400, 'FILE_REQUIRED', 'Upload a video file (MP4/WebM/MOV) in field "file".');
      }

      const stored = await persistUploadedBuffer(config, {
        category: 'videos',
        file: req.file,
        kind: 'video',
      });
      const durationSeconds = Math.max(
        1,
        Number((req.body as { durationSeconds?: number })?.durationSeconds || ep.duration_seconds || 90),
      );
      const assetId = newId();
      const ts = nowIso();

      db.transaction(() => {
        db.run(
          `INSERT INTO video_assets (
            id, series_id, storage_provider, object_key, playback_url, mime_type,
            file_size_bytes, duration_seconds, processing_status, created_by, created_at, updated_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'ready', ?, ?, ?)`,
          assetId,
          ep.series_id,
          stored.storageProvider,
          stored.objectKey,
          stored.publicUrl,
          stored.mimeType,
          stored.sizeBytes,
          durationSeconds,
          req.authUser!.id,
          ts,
          ts,
        );

        db.run(
          `UPDATE episodes
           SET video_asset_ref = ?, video_asset_id = ?, duration_seconds = ?, updated_at = ?
           WHERE id = ?`,
          assetId,
          assetId,
          durationSeconds,
          ts,
          ep.id,
        );
      });

      res.status(201).json({
        asset: {
          id: assetId,
          storageProvider: stored.storageProvider,
          mimeType: stored.mimeType,
          fileSizeBytes: stored.sizeBytes,
          durationSeconds,
          processingStatus: 'ready',
        },
      });
    }),
  );

  router.post(
    '/episodes/:episodeId/external-video',
    requireAdmin(['super_admin', 'content_manager']),
    asyncHandler((req, res) => {
      const ep = db.get<{ id: string; series_id: string; duration_seconds: number }>(
        'SELECT id, series_id, duration_seconds FROM episodes WHERE id = ?',
        req.params.episodeId,
      );
      if (!ep) {
        throw new AppError(404, 'EPISODE_NOT_FOUND', 'Episode not found.');
      }
      const { hlsManifestUrl, durationSeconds } = req.body as {
        hlsManifestUrl?: string;
        durationSeconds?: number;
      };
      if (!hlsManifestUrl || !/^https?:\/\//i.test(hlsManifestUrl.trim())) {
        throw new AppError(400, 'INVALID_HLS_URL', 'Provide a valid https:// video or HLS manifest URL.');
      }

      const assetId = newId();
      const ts = nowIso();
      const cleanUrl = hlsManifestUrl.trim();
      const dur = Math.max(1, Number(durationSeconds || ep.duration_seconds));

      db.transaction(() => {
        db.run(
          `INSERT INTO video_assets (
            id, series_id, storage_provider, object_key, playback_url, hls_manifest_url,
            mime_type, file_size_bytes, duration_seconds, processing_status, created_by, created_at, updated_at
          ) VALUES (?, ?, 'external_hls', ?, ?, ?, 'application/vnd.apple.mpegurl', 0, ?, 'ready', ?, ?, ?)`,
          assetId,
          ep.series_id,
          cleanUrl,
          cleanUrl,
          cleanUrl,
          dur,
          req.authUser!.id,
          ts,
          ts,
        );
        db.run(
          `UPDATE episodes SET video_asset_ref = ?, video_asset_id = ?, duration_seconds = ?, updated_at = ? WHERE id = ?`,
          assetId,
          assetId,
          dur,
          ts,
          ep.id,
        );
      });

      res.status(201).json({ assetId, hlsManifestUrl: cleanUrl });
    }),
  );

  // 5. Categories
  router.get(
    '/genres',
    requireAdmin(),
    asyncHandler((_req, res) => {
      res.json({
        genres: db.all('SELECT * FROM genres ORDER BY sort_order ASC, created_at ASC'),
      });
    }),
  );

  router.post(
    '/genres',
    requireAdmin(['super_admin', 'content_manager']),
    asyncHandler((req, res) => {
      const { nameEn, nameTe, nameHi, colorHex, sortOrder } = req.body as {
        nameEn?: string;
        nameTe?: string;
        nameHi?: string;
        colorHex?: string;
        sortOrder?: number;
      };
      if (!nameEn?.trim()) {
        throw new AppError(400, 'GENRE_NAME_REQUIRED', 'nameEn is required.');
      }
      const slug = slugify(nameEn);
      const id = `genre_${slug}`;
      db.run(
        `INSERT INTO genres (id, slug, name_en, name_te, name_hi, color_hex, sort_order, is_active, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, 1, ?)`,
        id,
        slug,
        nameEn.trim(),
        (nameTe || '').trim(),
        (nameHi || '').trim(),
        colorHex || '#F5C451',
        Number(sortOrder ?? 99),
        nowIso(),
      );
      res.status(201).json({ genre: db.get('SELECT * FROM genres WHERE id = ?', id) });
    }),
  );

  // 6. Membership Plans
  router.get(
    '/plans',
    requireAdmin(),
    asyncHandler((_req, res) => {
      res.json({ plans: db.all('SELECT * FROM membership_plans ORDER BY sort_order ASC') });
    }),
  );

  router.patch(
    '/plans/:planId',
    requireAdmin(['super_admin', 'finance_analyst']),
    asyncHandler((req, res) => {
      const plan = db.get<any>('SELECT * FROM membership_plans WHERE id = ?', req.params.planId);
      if (!plan) {
        throw new AppError(404, 'PLAN_NOT_FOUND', 'Membership plan not found.');
      }
      const b = req.body as Record<string, any>;
      db.run(
        `UPDATE membership_plans SET name = ?, description = ?, price_paise = ?, billing_cycle_days = ?, is_active = ?, updated_at = ? WHERE id = ?`,
        b.name !== undefined ? String(b.name).trim() : plan.name,
        b.description !== undefined ? String(b.description).trim() : plan.description,
        b.pricePaise !== undefined ? Math.max(100, Number(b.pricePaise)) : plan.price_paise,
        b.billingCycleDays !== undefined ? Math.max(1, Number(b.billingCycleDays)) : plan.billing_cycle_days,
        b.isActive !== undefined ? (b.isActive ? 1 : 0) : plan.is_active,
        nowIso(),
        plan.id,
      );
      res.json({ plan: db.get('SELECT * FROM membership_plans WHERE id = ?', plan.id) });
    }),
  );

  // 7. Users Management
  router.get(
    '/users',
    requireAdmin(),
    asyncHandler((_req, res) => {
      const users = db.all<any>(
        `SELECT p.id, p.email, p.full_name AS fullName, p.phone_number AS phoneNumber,
                p.preferred_language AS preferredLanguage, p.is_active AS isActive,
                p.created_at AS createdAt, a.role AS adminRole,
                COALESCE(w.balance_coins, 0) AS walletBalanceCoins
         FROM profiles p
         LEFT JOIN admin_users a ON a.user_id = p.id AND a.is_active = 1
         LEFT JOIN wallets w ON w.user_id = p.id
         ORDER BY p.created_at DESC
         LIMIT 200`,
      );
      res.json({
        users: users.map((u) => ({ ...u, isActive: u.isActive === 1 })),
      });
    }),
  );

  router.patch(
    '/users/:userId',
    requireAdmin(['super_admin']),
    asyncHandler((req, res) => {
      const targetId = String(req.params.userId);
      const user = db.get<{ id: string }>('SELECT id FROM profiles WHERE id = ?', targetId);
      if (!user) {
        throw new AppError(404, 'USER_NOT_FOUND', 'User not found.');
      }

      const { isActive, adminRole, walletCreditCoins, walletReason } = req.body as {
        isActive?: boolean;
        adminRole?: string | null;
        walletCreditCoins?: number;
        walletReason?: string;
      };
      const ts = nowIso();

      db.transaction(() => {
        if (typeof isActive === 'boolean') {
          if (targetId === req.authUser!.id && !isActive) {
            throw new AppError(400, 'CANNOT_DISABLE_SELF', 'You cannot disable your own admin account.');
          }
          db.run(
            'UPDATE profiles SET is_active = ?, updated_at = ? WHERE id = ?',
            isActive ? 1 : 0,
            ts,
            targetId,
          );
        }

        if (adminRole !== undefined) {
          if (adminRole === null || adminRole === '') {
            if (targetId === req.authUser!.id) {
              throw new AppError(400, 'CANNOT_DEMOTE_SELF', 'You cannot remove your own super_admin role.');
            }
            db.run('UPDATE admin_users SET is_active = 0, updated_at = ? WHERE user_id = ?', ts, targetId);
          } else if (['super_admin', 'content_manager', 'finance_analyst', 'support_agent'].includes(adminRole)) {
            db.run(
              `INSERT INTO admin_users (id, user_id, role, is_active, created_at, updated_at)
               VALUES (?, ?, ?, 1, ?, ?)
               ON CONFLICT(user_id) DO UPDATE SET role = ?, is_active = 1, updated_at = ?`,
              newId(),
              targetId,
              adminRole,
              ts,
              ts,
              adminRole,
              ts,
            );
          }
        }

        if (typeof walletCreditCoins === 'number' && walletCreditCoins !== 0) {
          const w = db.get<{ balance_coins: number; lifetime_earned_coins: number }>(
            'SELECT balance_coins, lifetime_earned_coins FROM wallets WHERE user_id = ?',
            targetId,
          );
          const nextBal = Math.max(0, (w?.balance_coins ?? 0) + Math.round(walletCreditCoins));
          db.run(
            `UPDATE wallets SET balance_coins = ?, lifetime_earned_coins = ?, updated_at = ? WHERE user_id = ?`,
            nextBal,
            (w?.lifetime_earned_coins ?? 0) + Math.max(0, Math.round(walletCreditCoins)),
            ts,
            targetId,
          );
          db.run(
            `INSERT INTO wallet_transactions (id, user_id, tx_type, coins_delta, balance_after, reference_id, description, created_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
            newId(),
            targetId,
            walletCreditCoins > 0 ? 'admin_credit' : 'admin_debit',
            Math.round(walletCreditCoins),
            nextBal,
            req.authUser!.id,
            walletReason?.trim() || 'Admin wallet adjustment',
            ts,
          );
        }
      });

      res.json({ updated: true, userId: targetId });
    }),
  );

  // 8. Transactions, Refunds & Subscriptions
  router.get(
    '/transactions',
    requireAdmin(['super_admin', 'finance_analyst']),
    asyncHandler((_req, res) => {
      const transactions = db.all<any>(
        `SELECT pt.*, p.email AS userEmail, p.full_name AS userName
         FROM payment_transactions pt
         JOIN profiles p ON p.id = pt.user_id
         ORDER BY pt.created_at DESC
         LIMIT 200`,
      );
      res.json({
        transactions: transactions.map((t) => ({
          ...t,
          isSandbox: t.is_sandbox === 1,
          amountInr: Number((t.amount_paise / 100).toFixed(2)),
        })),
      });
    }),
  );

  router.post(
    '/transactions/:txId/refund',
    requireAdmin(['super_admin', 'finance_analyst']),
    asyncHandler((req, res) => {
      const { action, reason } = req.body as {
        action?: 'refunded' | 'chargeback';
        reason?: string;
      };
      const outcome = refundOrChargebackTransaction(db, {
        transactionId: String(req.params.txId),
        action: action === 'chargeback' ? 'chargeback' : 'refunded',
        reason,
      });
      res.json(outcome);
    }),
  );

  router.post(
    '/transactions/:txId/reconcile',
    requireAdmin(['super_admin', 'finance_analyst']),
    asyncHandler(async (req, res) => {
      const outcome = await reconcileRazorpayOrder(db, config, {
        transactionId: String(req.params.txId),
        isAdmin: true,
      });
      res.json(outcome);
    }),
  );

  router.get(
    '/subscriptions',
    requireAdmin(['super_admin', 'finance_analyst']),
    asyncHandler((_req, res) => {
      const subscriptions = db.all<any>(
        `SELECT s.*, p.email AS userEmail, p.full_name AS userName
         FROM subscriptions s
         JOIN profiles p ON p.id = s.user_id
         ORDER BY s.created_at DESC
         LIMIT 200`,
      );
      res.json({ subscriptions });
    }),
  );

  // 9. Support Tickets & Rewards Analytics
  router.get(
    '/support-tickets',
    requireAdmin(['super_admin', 'support_agent']),
    asyncHandler((_req, res) => {
      const tickets = db.all<any>(
        `SELECT st.*, p.email AS userEmail, p.full_name AS userName
         FROM support_tickets st
         JOIN profiles p ON p.id = st.user_id
         ORDER BY st.created_at DESC`,
      );
      res.json({ tickets });
    }),
  );

  router.patch(
    '/support-tickets/:ticketId',
    requireAdmin(['super_admin', 'support_agent']),
    asyncHandler((req, res) => {
      const { status, adminReply } = req.body as { status?: string; adminReply?: string };
      db.run(
        'UPDATE support_tickets SET status = COALESCE(?, status), admin_reply = COALESCE(?, admin_reply), updated_at = ? WHERE id = ?',
        status || null,
        adminReply || null,
        nowIso(),
        req.params.ticketId,
      );
      res.json({ ticket: db.get('SELECT * FROM support_tickets WHERE id = ?', req.params.ticketId) });
    }),
  );

  router.get(
    '/rewards-analytics',
    requireAdmin(),
    asyncHandler((_req, res) => {
      const coinsCirculating =
        db.get<{ total: number }>('SELECT COALESCE(SUM(balance_coins), 0) AS total FROM wallets')
          ?.total ?? 0;
      const totalReferrals =
        db.get<{ cnt: number }>('SELECT COUNT(*) AS cnt FROM referrals')?.cnt ?? 0;
      const coinEpisodeUnlocks =
        db.get<{ cnt: number }>(
          "SELECT COUNT(*) AS cnt FROM episode_unlocks WHERE unlock_source = 'coin_wallet'",
        )?.cnt ?? 0;
      const adEpisodeUnlocks =
        db.get<{ cnt: number }>(
          "SELECT COUNT(*) AS cnt FROM episode_unlocks WHERE unlock_source = 'rewarded_ad'",
        )?.cnt ?? 0;
      const checkinsToday =
        db.get<{ cnt: number }>(
          "SELECT COUNT(*) AS cnt FROM reward_claims WHERE reward_type = 'daily_checkin' AND reward_date_ist = ?",
          istDateKey(),
        )?.cnt ?? 0;

      res.json({
        coinsCirculating,
        totalReferrals,
        coinEpisodeUnlocks,
        adEpisodeUnlocks,
        checkinsToday,
      });
    }),
  );

  return router;
}
