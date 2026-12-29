import { Router } from 'express';
import type { AppConfig } from '../config/env.js';
import type { DatabaseClient } from '../db/database.js';
import { createAuthMiddleware } from '../middleware/auth.js';
import { AppError, asyncHandler } from '../middleware/errorHandler.js';
import { newId, nowIso } from '../utils/crypto.js';

export function createWatchRouter(db: DatabaseClient, config: AppConfig): Router {
  const router = Router();
  const { requireAuth } = createAuthMiddleware(db, config);

  router.get(
    '/watch/history',
    requireAuth,
    asyncHandler((req, res) => {
      const rows = db.all<any>(
        `SELECT uwh.id, uwh.series_id AS seriesId, uwh.episode_id AS episodeId,
                uwh.episode_number AS episodeNumber, uwh.progress_seconds AS progressSeconds,
                uwh.duration_seconds AS durationSeconds, uwh.completed,
                uwh.last_watched_at AS lastWatchedAt,
                s.title AS seriesTitle, s.poster_url AS posterUrl,
                e.title AS episodeTitle
         FROM user_watch_history uwh
         JOIN series s ON s.id = uwh.series_id
         JOIN episodes e ON e.id = uwh.episode_id
         WHERE uwh.user_id = ?
         ORDER BY uwh.last_watched_at DESC
         LIMIT 100`,
        req.authUser!.id,
      );
      res.json({
        items: rows.map((r) => ({
          ...r,
          completed: r.completed === 1,
          posterUrl: r.posterUrl?.startsWith('http')
            ? r.posterUrl
            : `${config.publicBaseUrl}${r.posterUrl}`,
        })),
      });
    }),
  );

  router.post(
    '/watch/progress',
    requireAuth,
    asyncHandler((req, res) => {
      const { episodeId, progressSeconds, durationSeconds } = req.body as {
        episodeId?: string;
        progressSeconds?: number;
        durationSeconds?: number;
      };
      if (!episodeId) {
        throw new AppError(400, 'EPISODE_ID_REQUIRED', 'episodeId is required.');
      }

      const episode = db.get<{ id: string; series_id: string; episode_number: number; duration_seconds: number }>(
        'SELECT id, series_id, episode_number, duration_seconds FROM episodes WHERE id = ?',
        episodeId,
      );
      if (!episode) {
        throw new AppError(404, 'EPISODE_NOT_FOUND', 'Episode not found.');
      }

      const safeDuration = Math.max(
        1,
        Math.round(durationSeconds || episode.duration_seconds || 90),
      );
      const safeProgress = Math.max(
        0,
        Math.min(safeDuration, Math.round(progressSeconds ?? 0)),
      );
      const completed = safeProgress / safeDuration >= 0.9 ? 1 : 0;
      const ts = nowIso();
      const userId = req.authUser!.id;

      db.transaction(() => {
        const existing = db.get<{ id: string }>(
          'SELECT id FROM user_watch_history WHERE user_id = ? AND episode_id = ?',
          userId,
          episode.id,
        );
        if (!existing) {
          db.run(
            `INSERT INTO user_watch_history (
              id, user_id, series_id, episode_id, episode_number, progress_seconds, duration_seconds, completed, last_watched_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
            newId(),
            userId,
            episode.series_id,
            episode.id,
            episode.episode_number,
            safeProgress,
            safeDuration,
            completed,
            ts,
          );
          db.run(
            'UPDATE series SET view_count = view_count + 1 WHERE id = ?',
            episode.series_id,
          );
        } else {
          db.run(
            `UPDATE user_watch_history
             SET progress_seconds = ?, duration_seconds = ?, completed = ?, last_watched_at = ?
             WHERE id = ?`,
            safeProgress,
            safeDuration,
            completed,
            ts,
            existing.id,
          );
        }
      });

      res.json({
        saved: true,
        episodeId: episode.id,
        seriesId: episode.series_id,
        episodeNumber: episode.episode_number,
        progressSeconds: safeProgress,
        durationSeconds: safeDuration,
        completed: completed === 1,
        lastWatchedAt: ts,
      });
    }),
  );

  router.delete(
    '/watch/history/:episodeId',
    requireAuth,
    asyncHandler((req, res) => {
      db.run(
        'DELETE FROM user_watch_history WHERE user_id = ? AND episode_id = ?',
        req.authUser!.id,
        req.params.episodeId,
      );
      res.json({ removed: true });
    }),
  );

  router.delete(
    '/watch/history',
    requireAuth,
    asyncHandler((req, res) => {
      db.run('DELETE FROM user_watch_history WHERE user_id = ?', req.authUser!.id);
      res.json({ cleared: true });
    }),
  );

  router.get(
    '/watchlist',
    requireAuth,
    asyncHandler((req, res) => {
      const items = db.all<any>(
        `SELECT uw.series_id AS seriesId, uw.created_at AS addedAt,
                s.title, s.poster_url AS posterUrl, s.total_episodes AS totalEpisodes,
                s.rating, s.language AS languageCode, g.name_en AS genreName
         FROM user_watchlist uw
         JOIN series s ON s.id = uw.series_id
         JOIN genres g ON g.id = s.primary_genre_id
         WHERE uw.user_id = ? AND s.publication_status = 'published'
         ORDER BY uw.created_at DESC`,
        req.authUser!.id,
      );
      res.json({
        items: items.map((item) => ({
          ...item,
          posterUrl: item.posterUrl?.startsWith('http')
            ? item.posterUrl
            : `${config.publicBaseUrl}${item.posterUrl}`,
        })),
      });
    }),
  );

  router.post(
    '/watchlist/:seriesId',
    requireAuth,
    asyncHandler((req, res) => {
      const series = db.get<{ id: string }>(
        `SELECT id FROM series WHERE id = ? AND publication_status = 'published'`,
        req.params.seriesId,
      );
      if (!series) {
        throw new AppError(404, 'SERIES_NOT_FOUND', 'Series not found.');
      }
      db.run(
        `INSERT OR IGNORE INTO user_watchlist (id, user_id, series_id, created_at)
         VALUES (?, ?, ?, ?)`,
        newId(),
        req.authUser!.id,
        series.id,
        nowIso(),
      );
      res.status(201).json({ seriesId: series.id, inWatchlist: true });
    }),
  );

  router.delete(
    '/watchlist/:seriesId',
    requireAuth,
    asyncHandler((req, res) => {
      db.run(
        'DELETE FROM user_watchlist WHERE user_id = ? AND series_id = ?',
        req.authUser!.id,
        req.params.seriesId,
      );
      res.json({ seriesId: req.params.seriesId, inWatchlist: false });
    }),
  );

  return router;
}
