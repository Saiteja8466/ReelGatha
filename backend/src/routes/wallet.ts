import { Router } from 'express';
import type { AppConfig } from '../config/env.js';
import type { DatabaseClient } from '../db/database.js';
import { createAuthMiddleware } from '../middleware/auth.js';
import { AppError, asyncHandler } from '../middleware/errorHandler.js';
import {
  COIN_COST_PER_EPISODE_UNLOCK,
  evaluateEpisodeAccess,
  getDailyAdUsage,
} from '../services/entitlementService.js';
import { istDateKey, newId, nowIso } from '../utils/crypto.js';

export const DAILY_CHECKIN_COINS = 15;
export const REFERRER_BONUS_COINS = 50;
export const REFERRED_BONUS_COINS = 25;

export function createWalletRouter(db: DatabaseClient, config: AppConfig): Router {
  const router = Router();
  const { requireAuth } = createAuthMiddleware(db, config);

  router.get(
    '/wallet/summary',
    requireAuth,
    asyncHandler((req, res) => {
      const userId = req.authUser!.id;
      const todayIst = istDateKey();

      const wallet = db.get<{
        balance_coins: number;
        lifetime_earned_coins: number;
        lifetime_spent_coins: number;
      }>(
        'SELECT balance_coins, lifetime_earned_coins, lifetime_spent_coins FROM wallets WHERE user_id = ?',
        userId,
      );

      const refCode = db.get<{ referral_code: string }>(
        'SELECT referral_code FROM user_referral_codes WHERE user_id = ?',
        userId,
      );
      const referralsCount = db.get<{ cnt: number }>(
        'SELECT COUNT(*) AS cnt FROM referrals WHERE referrer_user_id = ?',
        userId,
      );
      const alreadyReferred = db.get<{ id: string; referral_code: string }>(
        'SELECT id, referral_code FROM referrals WHERE referred_user_id = ?',
        userId,
      );
      const checkedInToday = Boolean(
        db.get(
          `SELECT id FROM reward_claims WHERE user_id = ? AND reward_type = 'daily_checkin' AND reward_date_ist = ?`,
          userId,
          todayIst,
        ),
      );
      const adQuota = getDailyAdUsage(db, userId);

      const transactions = db.all<any>(
        `SELECT id, tx_type AS txType, coins_delta AS coinsDelta, balance_after AS balanceAfter,
                reference_id AS referenceId, description, created_at AS createdAt
         FROM wallet_transactions
         WHERE user_id = ?
         ORDER BY created_at DESC
         LIMIT 50`,
        userId,
      );

      res.json({
        balanceCoins: wallet?.balance_coins ?? 0,
        lifetimeEarnedCoins: wallet?.lifetime_earned_coins ?? 0,
        lifetimeSpentCoins: wallet?.lifetime_spent_coins ?? 0,
        coinUnlockCost: COIN_COST_PER_EPISODE_UNLOCK,
        dailyCheckinCoins: DAILY_CHECKIN_COINS,
        checkedInToday,
        todayIst,
        dailyAdQuota: adQuota,
        referralCode: refCode?.referral_code ?? null,
        referralsCompleted: referralsCount?.cnt ?? 0,
        referrerBonusCoins: REFERRER_BONUS_COINS,
        referredBonusCoins: REFERRED_BONUS_COINS,
        hasAppliedReferral: Boolean(alreadyReferred),
        transactions,
      });
    }),
  );

  router.post(
    '/wallet/checkin',
    requireAuth,
    asyncHandler((req, res) => {
      const userId = req.authUser!.id;
      const todayIst = istDateKey();
      const ts = nowIso();

      const result = db.transaction(() => {
        const existing = db.get<{ id: string }>(
          `SELECT id FROM reward_claims WHERE user_id = ? AND reward_type = 'daily_checkin' AND reward_date_ist = ?`,
          userId,
          todayIst,
        );
        if (existing) {
          throw new AppError(
            409,
            'ALREADY_CHECKED_IN',
            `Daily check-in reward already claimed for ${todayIst}. Come back after midnight IST.`,
          );
        }

        const claimId = newId();
        db.run(
          `INSERT INTO reward_claims (id, user_id, reward_type, reward_date_ist, coins_awarded, verification_ref, claimed_at)
           VALUES (?, ?, 'daily_checkin', ?, ?, ?, ?)`,
          claimId,
          userId,
          todayIst,
          DAILY_CHECKIN_COINS,
          `checkin_${todayIst}`,
          ts,
        );

        const wallet = db.get<{ balance_coins: number; lifetime_earned_coins: number }>(
          'SELECT balance_coins, lifetime_earned_coins FROM wallets WHERE user_id = ?',
          userId,
        );
        const newBalance = (wallet?.balance_coins ?? 0) + DAILY_CHECKIN_COINS;
        const newEarned = (wallet?.lifetime_earned_coins ?? 0) + DAILY_CHECKIN_COINS;

        db.run(
          `INSERT INTO wallets (user_id, balance_coins, lifetime_earned_coins, lifetime_spent_coins, created_at, updated_at)
           VALUES (?, ?, ?, 0, ?, ?)
           ON CONFLICT(user_id) DO UPDATE SET balance_coins = ?, lifetime_earned_coins = ?, updated_at = ?`,
          userId,
          newBalance,
          newEarned,
          ts,
          ts,
          newBalance,
          newEarned,
          ts,
        );

        db.run(
          `INSERT INTO wallet_transactions (id, user_id, tx_type, coins_delta, balance_after, reference_id, description, created_at)
           VALUES (?, ?, 'reward_checkin', ?, ?, ?, ?, ?)`,
          newId(),
          userId,
          DAILY_CHECKIN_COINS,
          newBalance,
          claimId,
          `Daily check-in bonus (${todayIst} IST)`,
          ts,
        );

        return { balanceCoins: newBalance, coinsAwarded: DAILY_CHECKIN_COINS, todayIst };
      });

      res.status(201).json(result);
    }),
  );

  router.post(
    '/wallet/unlock-episode',
    requireAuth,
    asyncHandler((req, res) => {
      const userId = req.authUser!.id;
      const { episodeId } = req.body as { episodeId?: string };
      if (!episodeId) {
        throw new AppError(400, 'EPISODE_ID_REQUIRED', 'episodeId is required.');
      }

      const result = db.transaction(() => {
        const episode = db.get<any>('SELECT * FROM episodes WHERE id = ?', episodeId);
        if (!episode) {
          throw new AppError(404, 'EPISODE_NOT_FOUND', 'Episode not found.');
        }
        const series = db.get<any>('SELECT * FROM series WHERE id = ?', episode.series_id);
        if (!series || series.publication_status !== 'published') {
          throw new AppError(404, 'SERIES_NOT_FOUND', 'Series not found.');
        }

        const decision = evaluateEpisodeAccess(db, { userId, series, episode });
        if (decision.allowed) {
          throw new AppError(
            409,
            'ALREADY_UNLOCKED',
            `Episode is already unlocked via ${decision.reason}; no coins were deducted.`,
          );
        }

        const wallet = db.get<{ balance_coins: number; lifetime_spent_coins: number }>(
          'SELECT balance_coins, lifetime_spent_coins FROM wallets WHERE user_id = ?',
          userId,
        );
        const balance = wallet?.balance_coins ?? 0;
        if (balance < COIN_COST_PER_EPISODE_UNLOCK) {
          throw new AppError(
            400,
            'INSUFFICIENT_COINS',
            `Need ${COIN_COST_PER_EPISODE_UNLOCK} coins to unlock this episode (you have ${balance}).`,
          );
        }

        const ts = nowIso();
        const newBalance = balance - COIN_COST_PER_EPISODE_UNLOCK;
        const newSpent = (wallet?.lifetime_spent_coins ?? 0) + COIN_COST_PER_EPISODE_UNLOCK;

        db.run(
          `UPDATE wallets SET balance_coins = ?, lifetime_spent_coins = ?, updated_at = ? WHERE user_id = ?`,
          newBalance,
          newSpent,
          ts,
          userId,
        );

        const unlockId = newId();
        db.run(
          `INSERT INTO episode_unlocks (id, user_id, series_id, episode_id, unlock_source, unlocked_at)
           VALUES (?, ?, ?, ?, 'coin_wallet', ?)`,
          unlockId,
          userId,
          series.id,
          episode.id,
          ts,
        );

        db.run(
          `INSERT INTO wallet_transactions (id, user_id, tx_type, coins_delta, balance_after, reference_id, description, created_at)
           VALUES (?, ?, 'episode_unlock_spend', ?, ?, ?, ?, ?)`,
          newId(),
          userId,
          -COIN_COST_PER_EPISODE_UNLOCK,
          newBalance,
          unlockId,
          `Unlocked ${episode.title} in ${series.title}`,
          ts,
        );

        return {
          unlocked: true,
          episodeId: episode.id,
          coinsSpent: COIN_COST_PER_EPISODE_UNLOCK,
          balanceCoins: newBalance,
        };
      });

      res.status(201).json(result);
    }),
  );

  router.post(
    '/wallet/apply-referral',
    requireAuth,
    asyncHandler((req, res) => {
      const userId = req.authUser!.id;
      const cleanCode = ((req.body as { referralCode?: string }).referralCode || '')
        .trim()
        .toUpperCase();
      if (!cleanCode) {
        throw new AppError(400, 'REFERRAL_CODE_REQUIRED', 'Please enter a referral code.');
      }

      const result = db.transaction(() => {
        const owner = db.get<{ user_id: string }>(
          'SELECT user_id FROM user_referral_codes WHERE referral_code = ?',
          cleanCode,
        );
        if (!owner) {
          throw new AppError(404, 'INVALID_REFERRAL_CODE', 'Referral code was not found.');
        }
        if (owner.user_id === userId) {
          throw new AppError(
            400,
            'SELF_REFERRAL_FORBIDDEN',
            'You cannot redeem your own referral code.',
          );
        }

        const already = db.get<{ id: string }>(
          'SELECT id FROM referrals WHERE referred_user_id = ?',
          userId,
        );
        if (already) {
          throw new AppError(
            409,
            'REFERRAL_ALREADY_APPLIED',
            'You have already redeemed a referral code on this account.',
          );
        }

        const ts = nowIso();
        const referralId = newId();
        db.run(
          `INSERT INTO referrals (
            id, referrer_user_id, referred_user_id, referral_code, status, referrer_coins, referred_coins, created_at, rewarded_at
          ) VALUES (?, ?, ?, ?, 'rewarded', ?, ?, ?, ?)`,
          referralId,
          owner.user_id,
          userId,
          cleanCode,
          REFERRER_BONUS_COINS,
          REFERRED_BONUS_COINS,
          ts,
          ts,
        );

        const refWallet = db.get<{ balance_coins: number; lifetime_earned_coins: number }>(
          'SELECT balance_coins, lifetime_earned_coins FROM wallets WHERE user_id = ?',
          owner.user_id,
        );
        const refNewBal = (refWallet?.balance_coins ?? 0) + REFERRER_BONUS_COINS;
        db.run(
          `UPDATE wallets SET balance_coins = ?, lifetime_earned_coins = ?, updated_at = ? WHERE user_id = ?`,
          refNewBal,
          (refWallet?.lifetime_earned_coins ?? 0) + REFERRER_BONUS_COINS,
          ts,
          owner.user_id,
        );
        db.run(
          `INSERT INTO wallet_transactions (id, user_id, tx_type, coins_delta, balance_after, reference_id, description, created_at)
           VALUES (?, ?, 'referral_bonus', ?, ?, ?, ?, ?)`,
          newId(),
          owner.user_id,
          REFERRER_BONUS_COINS,
          refNewBal,
          referralId,
          `Referral reward (${cleanCode})`,
          ts,
        );

        const myWallet = db.get<{ balance_coins: number; lifetime_earned_coins: number }>(
          'SELECT balance_coins, lifetime_earned_coins FROM wallets WHERE user_id = ?',
          userId,
        );
        const myNewBal = (myWallet?.balance_coins ?? 0) + REFERRED_BONUS_COINS;
        db.run(
          `UPDATE wallets SET balance_coins = ?, lifetime_earned_coins = ?, updated_at = ? WHERE user_id = ?`,
          myNewBal,
          (myWallet?.lifetime_earned_coins ?? 0) + REFERRED_BONUS_COINS,
          ts,
          userId,
        );
        db.run(
          `INSERT INTO wallet_transactions (id, user_id, tx_type, coins_delta, balance_after, reference_id, description, created_at)
           VALUES (?, ?, 'referral_bonus', ?, ?, ?, ?, ?)`,
          newId(),
          userId,
          REFERRED_BONUS_COINS,
          myNewBal,
          referralId,
          `Applied referral code ${cleanCode}`,
          ts,
        );

        return {
          applied: true,
          coinsAwarded: REFERRED_BONUS_COINS,
          balanceCoins: myNewBal,
        };
      });

      res.status(201).json(result);
    }),
  );

  return router;
}
