import { Router } from 'express';
import type { AppConfig } from '../config/env.js';
import type { DatabaseClient } from '../db/database.js';
import { createAuthMiddleware } from '../middleware/auth.js';
import { AppError, asyncHandler } from '../middleware/errorHandler.js';
import {
  COIN_COST_PER_EPISODE_UNLOCK,
  evaluateEpisodeAccess,
  getSeriesEntitlementSummary,
} from '../services/entitlementService.js';

interface SeriesDbRow {
  id: string;
  slug: string;
  title: string;
  title_te: string;
  title_hi: string;
  description: string;
  primary_genre_id: string;
  genre_name: string;
  language: string;
  poster_url: string;
  banner_url: string;
  cast_info: string;
  trailer_url: string | null;
  total_episodes: number;
  free_episode_count: number;
  series_price_paise: number;
  is_featured: number;
  is_popular: number;
  is_recently_added: number;
  is_trending: number;
  is_recommended: number;
  is_premium_only: number;
  publication_status: string;
  release_date: string | null;
  view_count: number;
  rating: number;
  creator_id: string;
  creator_handle: string;
  likes_count: number;
}

function mapSeriesRow(row: SeriesDbRow, publicBaseUrl: string) {
  let cast: Array<{ name: string; role: string; characterName: string }> = [];
  try {
    cast = JSON.parse(row.cast_info || '[]');
  } catch {
    cast = [];
  }

  const resolveMediaUrl = (url: string | null) => {
    if (!url) return null;
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    return `${publicBaseUrl}${url.startsWith('/') ? '' : '/'}${url}`;
  };

  return {
    id: row.id,
    slug: row.slug,
    title: row.title,
    titleTe: row.title_te,
    titleHi: row.title_hi,
    description: row.description,
    genreId: row.primary_genre_id,
    genreName: row.genre_name,
    languageCode: row.language,
    posterUrl: resolveMediaUrl(row.poster_url),
    bannerUrl: resolveMediaUrl(row.banner_url),
    castInfo: cast,
    trailerUrl: resolveMediaUrl(row.trailer_url),
    totalEpisodes: row.total_episodes,
    freeEpisodesCount: row.free_episode_count,
    seriesPricePaise: row.series_price_paise,
    seriesPriceInr: Number((row.series_price_paise / 100).toFixed(2)),
    isFeatured: row.is_featured === 1,
    isPopular: row.is_popular === 1,
    isRecentlyAdded: row.is_recently_added === 1,
    isTrending: row.is_trending === 1,
    isRecommended: row.is_recommended === 1,
    isPremiumOnly: row.is_premium_only === 1,
    publicationStatus: row.publication_status,
    releaseDate: row.release_date,
    viewCount: row.view_count,
    rating: row.rating,
    creatorId: row.creator_id,
    creatorHandle: row.creator_handle,
    likesCount: row.likes_count,
  };
}

export function createCatalogRouter(db: DatabaseClient, config: AppConfig): Router {
  const router = Router();
  const { optionalAuth } = createAuthMiddleware(db, config);

  const baseSeriesSelect = `
    SELECT s.*, g.name_en AS genre_name
    FROM series s
    JOIN genres g ON g.id = s.primary_genre_id
  `;

  router.get(
    '/bootstrap',
    optionalAuth,
    asyncHandler((req, res) => {
      const genres = db.all(
        'SELECT * FROM genres WHERE is_active = 1 ORDER BY sort_order ASC',
      );
      const plans = db.all(
        'SELECT * FROM membership_plans WHERE is_active = 1 ORDER BY sort_order ASC',
      );
      const publishedSeries = db
        .all<SeriesDbRow>(
          `${baseSeriesSelect} WHERE s.publication_status = 'published' ORDER BY s.release_date DESC, s.created_at DESC`,
        )
        .map((row) => mapSeriesRow(row, config.publicBaseUrl));

      const continueWatching = req.authUser
        ? db.all(
            `SELECT uwh.series_id AS seriesId, uwh.episode_id AS episodeId,
                    uwh.episode_number AS episodeNumber, uwh.progress_seconds AS progressSeconds,
                    uwh.duration_seconds AS durationSeconds, uwh.last_watched_at AS lastWatchedAt,
                    s.title AS seriesTitle, s.poster_url AS posterUrl
             FROM user_watch_history uwh
             JOIN series s ON s.id = uwh.series_id
             WHERE uwh.user_id = ? AND uwh.completed = 0
             ORDER BY uwh.last_watched_at DESC
             LIMIT 10`,
            req.authUser.id,
          )
        : [];

      res.json({
        genres,
        membershipPlans: plans.map((p: any) => ({
          ...p,
          benefits: (() => {
            try {
              return JSON.parse(p.benefits_json);
            } catch {
              return [];
            }
          })(),
        })),
        featured: publishedSeries.filter((s) => s.isFeatured),
        popular: publishedSeries.filter((s) => s.isPopular),
        recentlyAdded: publishedSeries.filter((s) => s.isRecentlyAdded),
        trending: publishedSeries.filter((s) => s.isTrending),
        recommended: publishedSeries.filter((s) => s.isRecommended),
        allSeries: publishedSeries,
        continueWatching,
      });
    }),
  );

  router.get(
    '/genres',
    asyncHandler((_req, res) => {
      const genres = db.all(
        'SELECT * FROM genres WHERE is_active = 1 ORDER BY sort_order ASC',
      );
      res.json({ genres });
    }),
  );

  router.get(
    '/plans',
    asyncHandler((_req, res) => {
      const plans = db.all<any>(
        'SELECT * FROM membership_plans WHERE is_active = 1 ORDER BY sort_order ASC',
      );
      res.json({
        plans: plans.map((p) => ({
          id: p.id,
          code: p.code,
          name: p.name,
          description: p.description,
          pricePaise: p.price_paise,
          priceInr: Number((p.price_paise / 100).toFixed(2)),
          currency: p.currency,
          billingCycleDays: p.billing_cycle_days,
          benefits: JSON.parse(p.benefits_json || '[]'),
        })),
      });
    }),
  );

  router.get(
    '/series',
    optionalAuth,
    asyncHandler((req, res) => {
      const genre = (req.query.genre as string | undefined)?.trim();
      const language = (req.query.language as string | undefined)?.trim();
      const q = (req.query.q as string | undefined)?.trim();
      const page = Math.max(1, Number(req.query.page || 1));
      const limit = Math.min(50, Math.max(1, Number(req.query.limit || 20)));
      const offset = (page - 1) * limit;

      const where: string[] = [`s.publication_status = 'published'`];
      const params: unknown[] = [];

      if (genre && genre !== 'all') {
        where.push('(s.primary_genre_id = ? OR g.slug = ?)');
        params.push(genre, genre);
      }
      if (language && language !== 'all') {
        where.push('s.language = ?');
        params.push(language);
      }
      if (q) {
        where.push(
          '(LOWER(s.title) LIKE ? OR LOWER(s.title_te) LIKE ? OR LOWER(s.title_hi) LIKE ? OR LOWER(s.description) LIKE ?)',
        );
        const like = `%${q.toLowerCase()}%`;
        params.push(like, like, like, like);
      }

      const whereSql = `WHERE ${where.join(' AND ')}`;
      const totalRow = db.get<{ cnt: number }>(
        `SELECT COUNT(*) AS cnt FROM series s JOIN genres g ON g.id = s.primary_genre_id ${whereSql}`,
        ...params,
      );
      const rows = db.all<SeriesDbRow>(
        `${baseSeriesSelect} ${whereSql} ORDER BY s.release_date DESC, s.created_at DESC LIMIT ? OFFSET ?`,
        ...params,
        limit,
        offset,
      );

      res.json({
        items: rows.map((r) => mapSeriesRow(r, config.publicBaseUrl)),
        page,
        limit,
        total: totalRow?.cnt ?? 0,
        hasMore: offset + rows.length < (totalRow?.cnt ?? 0),
      });
    }),
  );

  router.get(
    '/series/:seriesId',
    optionalAuth,
    asyncHandler((req, res) => {
      const seriesId = String(req.params.seriesId);
      const page = Math.max(1, Number(req.query.page || 1));
      const limit = Math.min(100, Math.max(1, Number(req.query.limit || 20)));
      const seasonId = (req.query.seasonId as string | undefined)?.trim();
      const offset = (page - 1) * limit;

      const seriesRow = db.get<SeriesDbRow>(
        `${baseSeriesSelect} WHERE s.id = ? AND s.publication_status = 'published'`,
        seriesId,
      );
      if (!seriesRow) {
        throw new AppError(404, 'SERIES_NOT_FOUND', 'Series not found.');
      }

      const seasons = db.all(
        `SELECT * FROM seasons WHERE series_id = ? AND publication_status = 'published' ORDER BY season_number ASC`,
        seriesId,
      );

      const epWhere = seasonId
        ? `WHERE e.series_id = ? AND e.season_id = ? AND e.publication_status = 'published'`
        : `WHERE e.series_id = ? AND e.publication_status = 'published'`;
      const epParams = seasonId ? [seriesId, seasonId] : [seriesId];

      const totalEpisodesRow = db.get<{ cnt: number }>(
        `SELECT COUNT(*) AS cnt FROM episodes e ${epWhere}`,
        ...epParams,
      );

      const episodesRows = db.all<any>(
        `SELECT e.*, va.mime_type AS asset_mime_type, va.processing_status AS asset_status,
                va.hls_manifest_url AS asset_hls_url
         FROM episodes e
         LEFT JOIN video_assets va ON va.id = e.video_asset_ref
         ${epWhere}
         ORDER BY e.episode_number ASC
         LIMIT ? OFFSET ?`,
        ...epParams,
        limit,
        offset,
      );

      const userId = req.authUser?.id ?? null;
      const isAdmin = Boolean(req.authUser?.adminRole);
      const summary = getSeriesEntitlementSummary(db, userId, seriesRow.id);

      const episodes = episodesRows.map((ep) => {
        const decision = evaluateEpisodeAccess(db, {
          userId,
          isAdmin,
          series: seriesRow,
          episode: ep,
        });

        const thumb = ep.thumbnail_url
          ? ep.thumbnail_url.startsWith('http')
            ? ep.thumbnail_url
            : `${config.publicBaseUrl}${ep.thumbnail_url}`
          : `${config.publicBaseUrl}/api/v1/media/thumbnail/${ep.id}.svg`;

        return {
          id: ep.id,
          seriesId: ep.series_id,
          seasonId: ep.season_id,
          episodeNumber: ep.episode_number,
          title: ep.title,
          description: ep.description,
          thumbnailUrl: thumb,
          videoAssetId: ep.video_asset_id,
          videoAssetRef: ep.video_asset_ref,
          hasUploadedVideo: Boolean(ep.video_asset_ref || ep.asset_hls_url),
          durationSeconds: ep.duration_seconds,
          accessRule: ep.access_rule,
          publicationStatus: ep.publication_status,
          isFree: decision.isFreeEpisode,
          isLocked: !decision.allowed,
          unlockReason: decision.reason,
          requiresLogin: decision.requiresLogin,
          expiresAt: decision.expiresAt,
          coinUnlockCost: COIN_COST_PER_EPISODE_UNLOCK,
        };
      });

      const inWatchlist = userId
        ? Boolean(
            db.get(
              'SELECT id FROM user_watchlist WHERE user_id = ? AND series_id = ?',
              userId,
              seriesRow.id,
            ),
          )
        : false;

      res.json({
        series: mapSeriesRow(seriesRow, config.publicBaseUrl),
        seasons,
        episodes,
        pagination: {
          page,
          limit,
          total: totalEpisodesRow?.cnt ?? 0,
          hasMore: offset + episodesRows.length < (totalEpisodesRow?.cnt ?? 0),
        },
        entitlement: summary,
        inWatchlist,
      });
    }),
  );

  router.get(
    '/feed',
    optionalAuth,
    asyncHandler((req, res) => {
      const page = Math.max(1, Number(req.query.page || 1));
      const limit = Math.min(25, Math.max(1, Number(req.query.limit || 10)));
      const offset = (page - 1) * limit;
      const userId = req.authUser?.id ?? null;

      // Serve teaser feed items (episodes 1-3 + episodes with uploaded video) across published dramas
      const rows = db.all<any>(
        `SELECT e.*, s.title AS series_title, s.title_te, s.title_hi, s.poster_url,
                s.free_episode_count, s.series_price_paise, s.is_premium_only,
                s.publication_status AS series_status, s.creator_handle, s.likes_count,
                g.name_en AS genre_name, va.id AS real_asset_id
         FROM episodes e
         JOIN series s ON s.id = e.series_id
         JOIN genres g ON g.id = s.primary_genre_id
         LEFT JOIN video_assets va ON va.id = e.video_asset_ref
         WHERE s.publication_status = 'published'
           AND e.publication_status = 'published'
           AND (e.episode_number <= 3 OR e.video_asset_ref IS NOT NULL)
         ORDER BY CASE WHEN e.video_asset_ref IS NOT NULL THEN 0 ELSE 1 END,
                  s.is_trending DESC, e.episode_number ASC
         LIMIT ? OFFSET ?`,
        limit,
        offset,
      );

      const items = rows.map((r) => {
        const decision = evaluateEpisodeAccess(db, {
          userId,
          isAdmin: Boolean(req.authUser?.adminRole),
          series: {
            id: r.series_id,
            free_episode_count: r.free_episode_count,
            series_price_paise: r.series_price_paise,
            is_premium_only: r.is_premium_only,
            publication_status: r.series_status,
          },
          episode: r,
        });
        return {
          episodeId: r.id,
          seriesId: r.series_id,
          seriesTitle: r.series_title,
          episodeNumber: r.episode_number,
          episodeTitle: r.title,
          description: r.description,
          genreName: r.genre_name,
          creatorHandle: r.creator_handle,
          likesCount: r.likes_count,
          durationSeconds: r.duration_seconds,
          hasUploadedVideo: Boolean(r.real_asset_id),
          isLocked: !decision.allowed,
          unlockReason: decision.reason,
          posterUrl: r.poster_url?.startsWith('http')
            ? r.poster_url
            : `${config.publicBaseUrl}${r.poster_url}`,
          thumbnailUrl: `${config.publicBaseUrl}${r.thumbnail_url || `/api/v1/media/thumbnail/${r.id}.svg`}`,
        };
      });

      res.json({ items, page, limit, hasMore: items.length === limit });
    }),
  );

  return router;
}
