import { Router } from 'express';
import type { AppConfig } from '../config/env.js';
import type { DatabaseClient } from '../db/database.js';
import { createAuthMiddleware } from '../middleware/auth.js';
import { AppError, asyncHandler } from '../middleware/errorHandler.js';
import { createRateLimiter } from '../middleware/rateLimit.js';
import {
  DAILY_REWARDED_AD_CAP,
  evaluateEpisodeAccess,
  getActiveMembership,
  getDailyAdUsage,
} from '../services/entitlementService.js';
import {
  cancelUserSubscription,
  createPaymentOrder,
  generateSandboxPaymentSignature,
  processRazorpayWebhook,
  reconcileRazorpayOrder,
  verifyAndGrantRazorpayPayment,
} from '../services/razorpayService.js';
import { istDateKey, newId, nowIso } from '../utils/crypto.js';

export function createMonetizationRouter(
  db: DatabaseClient,
  config: AppConfig,
): Router {
  const router = Router();
  const { requireAuth } = createAuthMiddleware(db, config);
  const paymentLimiter = createRateLimiter({
    windowMs: 60_000,
    maxRequests: 40,
    keyPrefix: 'payment',
  });

  router.get(
    '/monetization/summary',
    requireAuth,
    asyncHandler((req, res) => {
      const userId = req.authUser!.id;
      const now = new Date();
      const nowStr = nowIso(now);

      const membership = getActiveMembership(db, userId, now);
      const latestSubscription = db.get<any>(
        `SELECT s.*, mp.name AS plan_name
         FROM subscriptions s
         LEFT JOIN membership_plans mp ON mp.id = s.plan_id OR mp.code = s.plan_code
         WHERE s.user_id = ?
         ORDER BY s.created_at DESC
         LIMIT 1`,
        userId,
      );
      const activePasses = db.all<any>(
        `SELECT sp.*, s.title AS series_title
         FROM series_purchases sp
         JOIN series s ON s.id = sp.series_id
         WHERE sp.user_id = ? AND sp.status = 'active' AND sp.revoked_at IS NULL AND sp.expires_at > ?
         ORDER BY sp.expires_at DESC`,
        userId,
        nowStr,
      );
      const adQuota = getDailyAdUsage(db, userId, now);
      const transactions = db.all<any>(
        `SELECT id, transaction_type AS transactionType, provider, product_id AS productId,
                series_id AS seriesId, amount_paise AS amountPaise, currency, status,
                is_sandbox AS isSandbox, razorpay_order_id AS razorpayOrderId,
                razorpay_payment_id AS razorpayPaymentId, verified_at AS verifiedAt,
                created_at AS createdAt
         FROM payment_transactions
         WHERE user_id = ?
         ORDER BY created_at DESC
         LIMIT 50`,
        userId,
      );

      res.json({
        activeMembership: membership,
        latestSubscription,
        activeSeriesPasses: activePasses.map((p) => ({
          id: p.id,
          seriesId: p.series_id,
          seriesTitle: p.series_title,
          purchasedAt: p.purchased_at,
          expiresAt: p.expires_at,
        })),
        dailyAdQuota: adQuota,
        transactions: transactions.map((t) => ({
          ...t,
          isSandbox: t.isSandbox === 1,
          amountInr: Number((t.amountPaise / 100).toFixed(2)),
        })),
        razorpayMode: config.razorpayMode,
      });
    }),
  );

  router.post(
    '/monetization/rewarded-ad/verify',
    requireAuth,
    paymentLimiter,
    asyncHandler((req, res) => {
      const userId = req.authUser!.id;
      const { episodeId, adVerificationId, rewardBonusCoins } = req.body as {
        episodeId?: string;
        adVerificationId?: string;
        rewardBonusCoins?: boolean;
      };

      if (!episodeId || !adVerificationId || !adVerificationId.trim()) {
        throw new AppError(
          400,
          'AD_VERIFICATION_REQUIRED',
          'episodeId and a unique adVerificationId from the completed ad SDK callback are required.',
        );
      }

      const cleanVerificationId = adVerificationId.trim();
      const now = new Date();
      const ts = nowIso(now);
      const quotaDate = istDateKey(now);

      const result = db.transaction(() => {
        const episode = db.get<any>('SELECT * FROM episodes WHERE id = ?', episodeId);
        if (!episode) {
          throw new AppError(404, 'EPISODE_NOT_FOUND', 'Episode not found.');
        }
        const series = db.get<any>('SELECT * FROM series WHERE id = ?', episode.series_id);
        if (!series || series.publication_status !== 'published') {
          throw new AppError(404, 'SERIES_NOT_FOUND', 'Series not found.');
        }

        const access = evaluateEpisodeAccess(db, { userId, series, episode, now });
        if (access.isFreeEpisode) {
          throw new AppError(
            400,
            'EPISODE_ALREADY_FREE',
            'Free episodes do not consume your daily rewarded-ad quota.',
          );
        }
        if (access.allowed) {
          throw new AppError(
            409,
            'EPISODE_ALREADY_UNLOCKED',
            `Episode is already unlocked via ${access.reason}.`,
          );
        }
        if (episode.access_rule === 'premium_only') {
          throw new AppError(
            403,
            'MEMBERSHIP_ONLY_EPISODE',
            'Exclusive membership episodes require an active Gold Membership.',
          );
        }

        const dupAd = db.get<{ id: string }>(
          'SELECT id FROM episode_unlocks WHERE ad_verification_id = ?',
          cleanVerificationId,
        );
        if (dupAd) {
          throw new AppError(
            409,
            'DUPLICATE_AD_VERIFICATION',
            'This ad verification proof has already been redeemed.',
          );
        }

        const limitRow = db.get<{ id: string; unlocks_used: number }>(
          'SELECT id, unlocks_used FROM daily_ad_limits WHERE user_id = ? AND quota_date_ist = ?',
          userId,
          quotaDate,
        );
        const currentUsed = limitRow?.unlocks_used ?? 0;
        if (currentUsed >= DAILY_REWARDED_AD_CAP) {
          throw new AppError(
            429,
            'DAILY_AD_QUOTA_REACHED',
            `Daily limit of ${DAILY_REWARDED_AD_CAP} rewarded ad unlocks reached. Resets at midnight IST (${quotaDate}).`,
          );
        }

        const unlockId = newId();
        db.run(
          `INSERT INTO episode_unlocks (id, user_id, series_id, episode_id, unlock_source, ad_verification_id, unlocked_at)
           VALUES (?, ?, ?, ?, 'rewarded_ad', ?, ?)`,
          unlockId,
          userId,
          series.id,
          episode.id,
          cleanVerificationId,
          ts,
        );

        const nextUsed = currentUsed + 1;
        if (!limitRow) {
          db.run(
            `INSERT INTO daily_ad_limits (id, user_id, quota_date_ist, unlocks_used, updated_at)
             VALUES (?, ?, ?, ?, ?)`,
            newId(),
            userId,
            quotaDate,
            nextUsed,
            ts,
          );
        } else {
          db.run(
            'UPDATE daily_ad_limits SET unlocks_used = ?, updated_at = ? WHERE id = ?',
            nextUsed,
            ts,
            limitRow.id,
          );
        }

        if (rewardBonusCoins) {
          const wallet = db.get<{ balance_coins: number; lifetime_earned_coins: number }>(
            'SELECT balance_coins, lifetime_earned_coins FROM wallets WHERE user_id = ?',
            userId,
          );
          const bonus = 5;
          const newBalance = (wallet?.balance_coins ?? 0) + bonus;
          db.run(
            `UPDATE wallets SET balance_coins = ?, lifetime_earned_coins = ?, updated_at = ? WHERE user_id = ?`,
            newBalance,
            (wallet?.lifetime_earned_coins ?? 0) + bonus,
            ts,
            userId,
          );
          db.run(
            `INSERT INTO wallet_transactions (id, user_id, tx_type, coins_delta, balance_after, reference_id, description, created_at)
             VALUES (?, ?, 'reward_ad', ?, ?, ?, ?, ?)`,
            newId(),
            userId,
            bonus,
            newBalance,
            unlockId,
            `Rewarded ad bonus coins (${episode.title})`,
            ts,
          );
        }

        return {
          unlocked: true,
          unlockId,
          episodeId: episode.id,
          seriesId: series.id,
          quotaDateIst: quotaDate,
          dailyAdUsed: nextUsed,
          dailyAdRemaining: Math.max(0, DAILY_REWARDED_AD_CAP - nextUsed),
        };
      });

      res.status(201).json(result);
    }),
  );

  router.post(
    '/payments/razorpay/create-order',
    requireAuth,
    paymentLimiter,
    asyncHandler(async (req, res) => {
      const { productType, seriesId, planCode } = req.body as {
        productType?: 'series_pass' | 'membership';
        seriesId?: string;
        planCode?: string;
      };
      if (productType !== 'series_pass' && productType !== 'membership') {
        throw new AppError(
          400,
          'INVALID_PRODUCT_TYPE',
          "productType must be 'series_pass' or 'membership'.",
        );
      }

      const order = await createPaymentOrder(db, config, {
        userId: req.authUser!.id,
        productType,
        seriesId,
        planCode,
      });

      res.status(201).json(order);
    }),
  );

  router.post(
    '/payments/razorpay/verify',
    requireAuth,
    paymentLimiter,
    asyncHandler((req, res) => {
      const { razorpay_order_id, razorpay_payment_id, razorpay_signature } = req.body as {
        razorpay_order_id?: string;
        razorpay_payment_id?: string;
        razorpay_signature?: string;
      };

      const verified = verifyAndGrantRazorpayPayment(db, config, {
        userId: req.authUser!.id,
        orderId: razorpay_order_id || '',
        paymentId: razorpay_payment_id || '',
        signature: razorpay_signature || '',
      });

      res.json(verified);
    }),
  );

  router.post(
    '/payments/razorpay/reconcile/:transactionId',
    requireAuth,
    paymentLimiter,
    asyncHandler(async (req, res) => {
      const outcome = await reconcileRazorpayOrder(db, config, {
        transactionId: String(req.params.transactionId),
        requesterUserId: req.authUser!.id,
        isAdmin: Boolean(req.authUser!.adminRole),
      });
      res.json(outcome);
    }),
  );

  // Explicitly gated local/test Razorpay signature simulator (NEVER enabled in razorpay_live or production)
  router.post(
    '/payments/razorpay/sandbox-complete',
    requireAuth,
    paymentLimiter,
    asyncHandler((req, res) => {
      const { razorpay_order_id } = req.body as { razorpay_order_id?: string };
      if (!razorpay_order_id) {
        throw new AppError(400, 'ORDER_ID_REQUIRED', 'razorpay_order_id is required.');
      }

      const paymentId = `pay_rg_sandbox_${newId().replace(/-/g, '').slice(0, 14)}`;
      const signature = generateSandboxPaymentSignature(
        config,
        razorpay_order_id,
        paymentId,
      );

      const verified = verifyAndGrantRazorpayPayment(db, config, {
        userId: req.authUser!.id,
        orderId: razorpay_order_id,
        paymentId,
        signature,
      });

      res.json({
        ...verified,
        razorpayOrderId: razorpay_order_id,
        razorpayPaymentId: paymentId,
        sandboxNotice:
          'Completed via local Razorpay sandbox test mode (₹0 real charge). Configure RAZORPAY_MODE=razorpay_test with merchant keys for hosted Razorpay Checkout.',
      });
    }),
  );

  router.post(
    '/subscriptions/cancel',
    requireAuth,
    asyncHandler((req, res) => {
      const { subscriptionId } = req.body as { subscriptionId?: string };
      const cancelled = cancelUserSubscription(db, {
        userId: req.authUser!.id,
        subscriptionId,
      });
      res.json(cancelled);
    }),
  );

  router.post(
    '/webhooks/razorpay',
    asyncHandler((req, res) => {
      const signatureHeader = String(req.headers['x-razorpay-signature'] || '');
      const eventIdHeader = req.headers['x-razorpay-event-id']
        ? String(req.headers['x-razorpay-event-id'])
        : undefined;
      const rawBody =
        typeof (req as any).rawBody === 'string'
          ? (req as any).rawBody
          : JSON.stringify(req.body ?? {});

      const outcome = processRazorpayWebhook(db, config, {
        rawBody,
        signatureHeader,
        eventIdHeader,
      });
      res.json(outcome);
    }),
  );

  return router;
}
