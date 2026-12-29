import { Router } from 'express';
import type { AppConfig } from '../config/env.js';
import type { DatabaseClient } from '../db/database.js';
import { createAuthMiddleware } from '../middleware/auth.js';
import { AppError, asyncHandler } from '../middleware/errorHandler.js';
import { newId, nowIso } from '../utils/crypto.js';

export function createNotificationsRouter(
  db: DatabaseClient,
  config: AppConfig,
): Router {
  const router = Router();
  const { requireAuth } = createAuthMiddleware(db, config);

  router.get(
    '/notifications',
    requireAuth,
    asyncHandler((req, res) => {
      const items = db.all<any>(
        `SELECT id, title, body, notification_type AS notificationType, series_id AS seriesId,
                is_read AS isRead, created_at AS createdAt
         FROM notifications
         WHERE user_id = ?
         ORDER BY created_at DESC
         LIMIT 100`,
        req.authUser!.id,
      );
      res.json({
        items: items.map((n) => ({ ...n, isRead: n.isRead === 1 })),
      });
    }),
  );

  router.patch(
    '/notifications/:id/read',
    requireAuth,
    asyncHandler((req, res) => {
      db.run(
        'UPDATE notifications SET is_read = 1 WHERE id = ? AND user_id = ?',
        req.params.id,
        req.authUser!.id,
      );
      res.json({ updated: true });
    }),
  );

  router.post(
    '/notifications/read-all',
    requireAuth,
    asyncHandler((req, res) => {
      db.run(
        'UPDATE notifications SET is_read = 1 WHERE user_id = ?',
        req.authUser!.id,
      );
      res.json({ updated: true });
    }),
  );

  router.get(
    '/support/tickets',
    requireAuth,
    asyncHandler((req, res) => {
      const tickets = db.all(
        `SELECT id, category, subject, description, status, admin_reply AS adminReply,
                created_at AS createdAt, updated_at AS updatedAt
         FROM support_tickets
         WHERE user_id = ?
         ORDER BY created_at DESC`,
        req.authUser!.id,
      );
      res.json({ tickets });
    }),
  );

  router.post(
    '/support/tickets',
    requireAuth,
    asyncHandler((req, res) => {
      const { category, subject, description } = req.body as {
        category?: string;
        subject?: string;
        description?: string;
      };
      if (!subject?.trim() || !description?.trim()) {
        throw new AppError(
          400,
          'TICKET_FIELDS_REQUIRED',
          'Subject and description are required.',
        );
      }
      const id = newId();
      const ts = nowIso();
      db.run(
        `INSERT INTO support_tickets (id, user_id, category, subject, description, status, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, 'open', ?, ?)`,
        id,
        req.authUser!.id,
        (category || 'general').trim(),
        subject.trim(),
        description.trim(),
        ts,
        ts,
      );
      res.status(201).json({
        id,
        category: (category || 'general').trim(),
        subject: subject.trim(),
        description: description.trim(),
        status: 'open',
        createdAt: ts,
      });
    }),
  );

  return router;
}
