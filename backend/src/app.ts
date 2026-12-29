import cors from 'cors';
import express from 'express';
import helmet from 'helmet';
import type { AppConfig } from './config/env.js';
import { DatabaseClient } from './db/database.js';
import { seedDatabase } from './db/seed.js';
import { errorMiddleware } from './middleware/errorHandler.js';
import { createAdminRouter } from './routes/admin.js';
import { createAuthRouter } from './routes/auth.js';
import { createCatalogRouter } from './routes/catalog.js';
import { createMonetizationRouter } from './routes/monetization.js';
import { createNotificationsRouter } from './routes/notifications.js';
import { createStreamsRouter } from './routes/streams.js';
import { createWalletRouter } from './routes/wallet.js';
import { createWatchRouter } from './routes/watch.js';
import { ensureStorageDirectories } from './services/storageService.js';

export interface AppInstance {
  app: express.Express;
  db: DatabaseClient;
  config: AppConfig;
}

export function createReelGathaApp(config: AppConfig): AppInstance {
  ensureStorageDirectories(config.uploadDir);
  const db = new DatabaseClient(config);
  seedDatabase(db, config);

  const app = express();
  app.disable('x-powered-by');
  app.use(
    helmet({
      crossOriginResourcePolicy: { policy: 'cross-origin' },
    }),
  );
  app.use(
    cors({
      origin: (origin, callback) => {
        if (!origin) {
          callback(null, true);
          return;
        }
        if (
          config.corsOrigins.includes('*') ||
          config.corsOrigins.includes(origin) ||
          (!config.isProduction &&
            (/^http:\/\/localhost:\d+$/.test(origin) ||
              /^http:\/\/127\.0\.0\.1:\d+$/.test(origin)))
        ) {
          callback(null, true);
          return;
        }
        callback(new Error(`Origin ${origin} not allowed by CORS`));
      },
      credentials: true,
    }),
  );

  // Capture raw body buffer for Razorpay webhook HMAC verification
  app.use(
    express.json({
      limit: '2mb',
      verify: (req, _res, buf) => {
        (req as express.Request & { rawBody?: string }).rawBody = buf.toString('utf8');
      },
    }),
  );

  app.get('/health', async (_req, res) => {
    const pgHealth = await db.checkPostgresHealth();
    res.json({
      service: 'reelgatha-backend',
      status: 'ok',
      dbMode: config.dbMode,
      storageMode: config.storageMode,
      razorpayMode: config.razorpayMode,
      ffmpegAvailable: config.ffmpegAvailable,
      postgres: pgHealth,
      timestamp: new Date().toISOString(),
    });
  });

  app.use('/api/v1/auth', createAuthRouter(db, config));
  app.use('/api/v1/catalog', createCatalogRouter(db, config));
  app.use('/api/v1', createStreamsRouter(db, config));
  app.use('/api/v1', createWatchRouter(db, config));
  app.use('/api/v1', createWalletRouter(db, config));
  app.use('/api/v1', createMonetizationRouter(db, config));
  app.use('/api/v1', createNotificationsRouter(db, config));
  app.use('/api/v1/admin', createAdminRouter(db, config));

  app.use(errorMiddleware);

  return { app, db, config };
}
