import { Router } from 'express';
import type { AppConfig } from '../config/env.js';
import type { DatabaseClient } from '../db/database.js';
import { createAuthMiddleware } from '../middleware/auth.js';
import { AppError, asyncHandler } from '../middleware/errorHandler.js';
import { createRateLimiter } from '../middleware/rateLimit.js';
import {
  getActiveMembership,
  getDailyAdUsage,
} from '../services/entitlementService.js';
import {
  hashPassword,
  newId,
  nowIso,
  signJwt,
  verifyJwt,
  verifyPassword,
} from '../utils/crypto.js';

interface ProfileRow {
  id: string;
  email: string;
  password_hash: string;
  full_name: string;
  phone_number: string | null;
  avatar_url: string | null;
  avatar_index: number;
  preferred_language: 'en' | 'te' | 'hi';
  is_active: number;
  created_at: string;
}

export function createAuthRouter(db: DatabaseClient, config: AppConfig): Router {
  const router = Router();
  const { requireAuth } = createAuthMiddleware(db, config);
  const authLimiter = createRateLimiter({
    windowMs: 60_000,
    maxRequests: 60,
    keyPrefix: 'auth',
  });

  function buildAuthPayload(userId: string) {
    const profile = db.get<ProfileRow>('SELECT * FROM profiles WHERE id = ?', userId);
    if (!profile) {
      throw new AppError(404, 'USER_NOT_FOUND', 'User profile not found.');
    }
    const admin = db.get<{ role: string }>(
      'SELECT role FROM admin_users WHERE user_id = ? AND is_active = 1',
      profile.id,
    );
    const wallet = db.get<{
      balance_coins: number;
      lifetime_earned_coins: number;
      lifetime_spent_coins: number;
    }>(
      'SELECT balance_coins, lifetime_earned_coins, lifetime_spent_coins FROM wallets WHERE user_id = ?',
      profile.id,
    );
    const ref = db.get<{ referral_code: string }>(
      'SELECT referral_code FROM user_referral_codes WHERE user_id = ?',
      profile.id,
    );
    const membership = getActiveMembership(db, profile.id);
    const adQuota = getDailyAdUsage(db, profile.id);

    const accessToken = signJwt(
      {
        sub: profile.id,
        email: profile.email,
        role: admin ? 'admin' : 'user',
        adminRole: admin?.role ?? null,
        type: 'access',
      },
      config.jwtSecret,
      60 * 60 * 12,
    );
    const refreshToken = signJwt(
      {
        sub: profile.id,
        email: profile.email,
        role: admin ? 'admin' : 'user',
        adminRole: admin?.role ?? null,
        type: 'refresh',
      },
      config.jwtSecret,
      60 * 60 * 24 * 30,
    );

    return {
      accessToken,
      refreshToken,
      user: {
        id: profile.id,
        email: profile.email,
        fullName: profile.full_name,
        phoneNumber: profile.phone_number,
        avatarUrl: profile.avatar_url,
        avatarIndex: profile.avatar_index,
        preferredLanguage: profile.preferred_language,
        adminRole: admin?.role ?? null,
        referralCode: ref?.referral_code ?? null,
        createdAt: profile.created_at,
      },
      wallet: {
        balanceCoins: wallet?.balance_coins ?? 0,
        lifetimeEarnedCoins: wallet?.lifetime_earned_coins ?? 0,
        lifetimeSpentCoins: wallet?.lifetime_spent_coins ?? 0,
      },
      membership,
      dailyAdQuota: adQuota,
    };
  }

  router.post(
    '/register',
    authLimiter,
    asyncHandler((req, res) => {
      const {
        fullName,
        email,
        password,
        phoneNumber,
        preferredLanguage,
        referralCode,
      } = req.body as {
        fullName?: string;
        email?: string;
        password?: string;
        phoneNumber?: string;
        preferredLanguage?: string;
        referralCode?: string;
      };

      const cleanEmail = (email || '').trim().toLowerCase();
      const cleanName = (fullName || '').trim();
      if (!cleanName || cleanName.length < 2) {
        throw new AppError(400, 'INVALID_NAME', 'Full name must be at least 2 characters.');
      }
      if (!cleanEmail || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(cleanEmail)) {
        throw new AppError(400, 'INVALID_EMAIL', 'Please enter a valid email address.');
      }
      if (!password || password.length < 8) {
        throw new AppError(
          400,
          'WEAK_PASSWORD',
          'Password must be at least 8 characters long.',
        );
      }
      const lang: 'en' | 'te' | 'hi' =
        preferredLanguage === 'te' || preferredLanguage === 'hi'
          ? preferredLanguage
          : 'en';

      const userId = db.transaction(() => {
        const existingEmail = db.get<{ id: string }>(
          'SELECT id FROM profiles WHERE email = ?',
          cleanEmail,
        );
        if (existingEmail) {
          throw new AppError(409, 'EMAIL_EXISTS', 'An account with this email already exists.');
        }

        const cleanPhone = phoneNumber?.trim() || null;
        if (cleanPhone) {
          const existingPhone = db.get<{ id: string }>(
            'SELECT id FROM profiles WHERE phone_number = ?',
            cleanPhone,
          );
          if (existingPhone) {
            throw new AppError(409, 'PHONE_EXISTS', 'This phone number is already registered.');
          }
        }

        const id = newId();
        const ts = nowIso();
        db.run(
          `INSERT INTO profiles (
            id, email, password_hash, full_name, phone_number, preferred_language,
            country_code, is_active, created_at, updated_at
          ) VALUES (?, ?, ?, ?, ?, ?, 'IN', 1, ?, ?)`,
          id,
          cleanEmail,
          hashPassword(password),
          cleanName,
          cleanPhone,
          lang,
          ts,
          ts,
        );

        const initialBonus = 25;
        db.run(
          `INSERT INTO wallets (user_id, balance_coins, lifetime_earned_coins, lifetime_spent_coins, created_at, updated_at)
           VALUES (?, ?, ?, 0, ?, ?)`,
          id,
          initialBonus,
          initialBonus,
          ts,
          ts,
        );
        db.run(
          `INSERT INTO wallet_transactions (id, user_id, tx_type, coins_delta, balance_after, reference_id, description, created_at)
           VALUES (?, ?, 'admin_credit', ?, ?, ?, 'Welcome bonus coins on registration', ?)`,
          newId(),
          id,
          initialBonus,
          initialBonus,
          `welcome_${id}`,
          ts,
        );

        const userRefCode = `RG${id.replace(/-/g, '').slice(0, 6).toUpperCase()}`;
        db.run(
          `INSERT INTO user_referral_codes (user_id, referral_code, created_at) VALUES (?, ?, ?)`,
          id,
          userRefCode,
          ts,
        );

        if (referralCode && referralCode.trim()) {
          const cleanCode = referralCode.trim().toUpperCase();
          const owner = db.get<{ user_id: string }>(
            'SELECT user_id FROM user_referral_codes WHERE referral_code = ?',
            cleanCode,
          );
          if (owner && owner.user_id !== id) {
            db.run(
              `INSERT INTO referrals (
                id, referrer_user_id, referred_user_id, referral_code, status, referrer_coins, referred_coins, created_at, rewarded_at
              ) VALUES (?, ?, ?, ?, 'rewarded', 50, 25, ?, ?)`,
              newId(),
              owner.user_id,
              id,
              cleanCode,
              ts,
              ts,
            );
            // Credit referrer (+50)
            const refWallet = db.get<{ balance_coins: number; lifetime_earned_coins: number }>(
              'SELECT balance_coins, lifetime_earned_coins FROM wallets WHERE user_id = ?',
              owner.user_id,
            );
            const newRefBalance = (refWallet?.balance_coins ?? 0) + 50;
            db.run(
              `UPDATE wallets SET balance_coins = ?, lifetime_earned_coins = ?, updated_at = ? WHERE user_id = ?`,
              newRefBalance,
              (refWallet?.lifetime_earned_coins ?? 0) + 50,
              ts,
              owner.user_id,
            );
            db.run(
              `INSERT INTO wallet_transactions (id, user_id, tx_type, coins_delta, balance_after, reference_id, description, created_at)
               VALUES (?, ?, 'referral_bonus', 50, ?, ?, ?, ?)`,
              newId(),
              owner.user_id,
              newRefBalance,
              id,
              `Referral reward for inviting ${cleanName}`,
              ts,
            );
            // Credit new user (+25)
            const myNewBal = initialBonus + 25;
            db.run(
              `UPDATE wallets SET balance_coins = ?, lifetime_earned_coins = ?, updated_at = ? WHERE user_id = ?`,
              myNewBal,
              myNewBal,
              ts,
              id,
            );
            db.run(
              `INSERT INTO wallet_transactions (id, user_id, tx_type, coins_delta, balance_after, reference_id, description, created_at)
               VALUES (?, ?, 'referral_bonus', 25, ?, ?, ?, ?)`,
              newId(),
              id,
              myNewBal,
              owner.user_id,
              `Referral signup bonus from code ${cleanCode}`,
              ts,
            );
          }
        }

        return id;
      });

      res.status(201).json(buildAuthPayload(userId));
    }),
  );

  router.post(
    '/login',
    authLimiter,
    asyncHandler((req, res) => {
      const { email, password } = req.body as { email?: string; password?: string };
      const cleanEmail = (email || '').trim().toLowerCase();
      if (!cleanEmail || !password) {
        throw new AppError(400, 'CREDENTIALS_REQUIRED', 'Email and password are required.');
      }

      const profile = db.get<ProfileRow>(
        'SELECT * FROM profiles WHERE email = ?',
        cleanEmail,
      );
      if (!profile || !verifyPassword(password, profile.password_hash)) {
        throw new AppError(401, 'INVALID_CREDENTIALS', 'Invalid email or password.');
      }
      if (profile.is_active !== 1) {
        throw new AppError(403, 'ACCOUNT_DISABLED', 'Your account has been suspended.');
      }

      res.json(buildAuthPayload(profile.id));
    }),
  );

  router.post(
    '/refresh',
    asyncHandler((req, res) => {
      const { refreshToken } = req.body as { refreshToken?: string };
      if (!refreshToken) {
        throw new AppError(400, 'REFRESH_TOKEN_REQUIRED', 'refreshToken is required.');
      }
      const claims = verifyJwt(refreshToken, config.jwtSecret);
      if (!claims || claims.type !== 'refresh') {
        throw new AppError(401, 'INVALID_REFRESH_TOKEN', 'Refresh token is invalid or expired.');
      }
      const profile = db.get<{ id: string; is_active: number }>(
        'SELECT id, is_active FROM profiles WHERE id = ?',
        claims.sub,
      );
      if (!profile || profile.is_active !== 1) {
        throw new AppError(403, 'ACCOUNT_DISABLED', 'Account is disabled or not found.');
      }
      res.json(buildAuthPayload(profile.id));
    }),
  );

  router.get(
    '/me',
    requireAuth,
    asyncHandler((req, res) => {
      res.json(buildAuthPayload(req.authUser!.id));
    }),
  );

  router.patch(
    '/me',
    requireAuth,
    asyncHandler((req, res) => {
      const { fullName, phoneNumber, preferredLanguage, avatarIndex } = req.body as {
        fullName?: string;
        phoneNumber?: string | null;
        preferredLanguage?: 'en' | 'te' | 'hi';
        avatarIndex?: number;
      };
      const userId = req.authUser!.id;
      const existing = db.get<ProfileRow>('SELECT * FROM profiles WHERE id = ?', userId);
      if (!existing) {
        throw new AppError(404, 'USER_NOT_FOUND', 'Profile not found.');
      }

      const nextName =
        typeof fullName === 'string' && fullName.trim().length >= 2
          ? fullName.trim()
          : existing.full_name;
      const nextPhone =
        phoneNumber === null
          ? null
          : typeof phoneNumber === 'string'
            ? phoneNumber.trim() || null
            : existing.phone_number;
      const nextLang: 'en' | 'te' | 'hi' =
        preferredLanguage === 'en' || preferredLanguage === 'te' || preferredLanguage === 'hi'
          ? preferredLanguage
          : existing.preferred_language;
      const nextAvatar =
        typeof avatarIndex === 'number' && Number.isInteger(avatarIndex) && avatarIndex >= 0
          ? avatarIndex
          : existing.avatar_index;

      db.run(
        `UPDATE profiles
         SET full_name = ?, phone_number = ?, preferred_language = ?, avatar_index = ?, updated_at = ?
         WHERE id = ?`,
        nextName,
        nextPhone,
        nextLang,
        nextAvatar,
        nowIso(),
        userId,
      );

      res.json(buildAuthPayload(userId));
    }),
  );

  router.post(
    '/forgot-password',
    authLimiter,
    asyncHandler((req, res) => {
      const { email } = req.body as { email?: string };
      const cleanEmail = (email || '').trim().toLowerCase();
      if (!cleanEmail) {
        throw new AppError(400, 'EMAIL_REQUIRED', 'Email is required.');
      }
      res.json({
        accepted: true,
        deliveryMode: config.supabaseUrl ? 'supabase_auth_smtp' : 'local_notice',
        message:
          'If an account exists for that email, configure Supabase Auth SMTP or mail provider in production to deliver password reset instructions.',
      });
    }),
  );

  return router;
}
