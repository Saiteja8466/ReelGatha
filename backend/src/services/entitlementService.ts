import type { DatabaseClient } from '../db/database.js';
import { istDateKey, nowIso } from '../utils/crypto.js';

export const DAILY_REWARDED_AD_CAP = 10;
export const COIN_COST_PER_EPISODE_UNLOCK = 30;
export const OFFICIAL_MONTHLY_PLAN_CODE = 'reelgatha_premium_monthly_699';

export type EntitlementReason =
  | 'free_episode'
  | 'membership'
  | 'series_pass'
  | 'episode_unlock'
  | 'admin_preview'
  | 'guest_auth_required'
  | 'locked';

export interface EpisodeAccessDecision {
  allowed: boolean;
  reason: EntitlementReason;
  isFreeEpisode: boolean;
  expiresAt: string | null;
  requiresLogin: boolean;
  dailyAdUsed: number;
  dailyAdRemaining: number;
  walletBalanceCoins: number;
  coinUnlockCost: number;
  seriesPricePaise: number;
}

export interface SeriesEntitlementSummary {
  hasActiveMembership: boolean;
  membershipStatus: string | null;
  membershipExpiresAt: string | null;
  hasActiveSeriesPass: boolean;
  seriesPassExpiresAt: string | null;
  unlockedEpisodeIds: string[];
  dailyAdUsed: number;
  dailyAdRemaining: number;
  dailyAdQuotaDateIst: string;
  walletBalanceCoins: number;
}

interface SeriesAccessRow {
  id: string;
  free_episode_count: number;
  series_price_paise: number;
  is_premium_only: number;
  publication_status: string;
}

interface EpisodeAccessRow {
  id: string;
  series_id: string;
  episode_number: number;
  access_rule: 'free' | 'standard' | 'premium_only';
  publication_status: string;
}

export function getActiveMembership(
  db: DatabaseClient,
  userId: string,
  now: Date = new Date(),
): {
  id: string;
  planCode: string;
  status: string;
  currentPeriodEnd: string;
  autoRenew: boolean;
  pricePaise: number;
  provider: string;
} | null {
  const nowStr = nowIso(now);
  // Active, grace_period, or cancelled-until-period-end subscriptions backed by a verified non-refunded payment transaction
  const row = db.get<{
    id: string;
    plan_code: string;
    status: string;
    current_period_end: string;
    auto_renew: number;
    price_paise: number;
    provider: string;
  }>(
    `SELECT s.id, s.plan_code, s.status, s.current_period_end, s.auto_renew, s.price_paise, s.provider
     FROM subscriptions s
     JOIN payment_transactions pt ON pt.id = s.latest_transaction_id
     WHERE s.user_id = ?
       AND s.status IN ('active', 'grace_period', 'cancelled')
       AND s.revoked_at IS NULL
       AND s.current_period_end > ?
       AND pt.status = 'verified'
       AND pt.transaction_type IN ('subscription_initial', 'subscription_renewal')
       AND pt.provider = s.provider
     ORDER BY s.current_period_end DESC
     LIMIT 1`,
    userId,
    nowStr,
  );

  if (!row) return null;
  return {
    id: row.id,
    planCode: row.plan_code,
    status: row.status,
    currentPeriodEnd: row.current_period_end,
    autoRenew: row.auto_renew === 1,
    pricePaise: row.price_paise,
    provider: row.provider,
  };
}

export function getActiveSeriesPass(
  db: DatabaseClient,
  userId: string,
  seriesId: string,
  now: Date = new Date(),
): { id: string; expiresAt: string; purchasedAt: string } | null {
  const nowStr = nowIso(now);
  const row = db.get<{ id: string; expires_at: string; purchased_at: string }>(
    `SELECT sp.id, sp.expires_at, sp.purchased_at
     FROM series_purchases sp
     JOIN payment_transactions pt ON pt.id = sp.transaction_id
     WHERE sp.user_id = ?
       AND sp.series_id = ?
       AND sp.status = 'active'
       AND sp.revoked_at IS NULL
       AND sp.expires_at > ?
       AND pt.status = 'verified'
       AND pt.transaction_type = 'series_purchase'
     ORDER BY sp.expires_at DESC
     LIMIT 1`,
    userId,
    seriesId,
    nowStr,
  );
  if (!row) return null;
  return {
    id: row.id,
    expiresAt: row.expires_at,
    purchasedAt: row.purchased_at,
  };
}

export function getDailyAdUsage(
  db: DatabaseClient,
  userId: string,
  now: Date = new Date(),
): { used: number; remaining: number; quotaDateIst: string } {
  const quotaDate = istDateKey(now);
  const row = db.get<{ unlocks_used: number }>(
    'SELECT unlocks_used FROM daily_ad_limits WHERE user_id = ? AND quota_date_ist = ?',
    userId,
    quotaDate,
  );
  const used = row?.unlocks_used ?? 0;
  return {
    used,
    remaining: Math.max(0, DAILY_REWARDED_AD_CAP - used),
    quotaDateIst: quotaDate,
  };
}

export function getWalletBalance(db: DatabaseClient, userId: string): number {
  const row = db.get<{ balance_coins: number }>(
    'SELECT balance_coins FROM wallets WHERE user_id = ?',
    userId,
  );
  return row?.balance_coins ?? 0;
}

export function isEpisodeFreePublicly(
  series: Pick<SeriesAccessRow, 'free_episode_count' | 'is_premium_only'>,
  episode: Pick<EpisodeAccessRow, 'episode_number' | 'access_rule'>,
): boolean {
  if (series.is_premium_only === 1) return false;
  if (episode.access_rule === 'premium_only') return false;
  if (episode.access_rule === 'free') return true;
  return episode.episode_number <= series.free_episode_count;
}

export function evaluateEpisodeAccess(
  db: DatabaseClient,
  params: {
    userId: string | null;
    isAdmin?: boolean;
    series: SeriesAccessRow;
    episode: EpisodeAccessRow;
    now?: Date;
  },
): EpisodeAccessDecision {
  const now = params.now ?? new Date();
  const isFree = isEpisodeFreePublicly(params.series, params.episode);

  if (params.isAdmin) {
    return {
      allowed: true,
      reason: 'admin_preview',
      isFreeEpisode: isFree,
      expiresAt: null,
      requiresLogin: false,
      dailyAdUsed: 0,
      dailyAdRemaining: DAILY_REWARDED_AD_CAP,
      walletBalanceCoins: params.userId ? getWalletBalance(db, params.userId) : 0,
      coinUnlockCost: COIN_COST_PER_EPISODE_UNLOCK,
      seriesPricePaise: params.series.series_price_paise,
    };
  }

  const isPublished =
    params.series.publication_status === 'published' &&
    params.episode.publication_status === 'published';

  // Priority 1: Free episode access (open to Guests and registered users alike when published)
  if (isPublished && isFree) {
    const adQuota = params.userId
      ? getDailyAdUsage(db, params.userId, now)
      : { used: 0, remaining: DAILY_REWARDED_AD_CAP };
    return {
      allowed: true,
      reason: 'free_episode',
      isFreeEpisode: true,
      expiresAt: null,
      requiresLogin: false,
      dailyAdUsed: adQuota.used,
      dailyAdRemaining: adQuota.remaining,
      walletBalanceCoins: params.userId ? getWalletBalance(db, params.userId) : 0,
      coinUnlockCost: COIN_COST_PER_EPISODE_UNLOCK,
      seriesPricePaise: params.series.series_price_paise,
    };
  }

  // Guest trying to watch a locked/premium episode
  if (!params.userId) {
    return {
      allowed: false,
      reason: 'guest_auth_required',
      isFreeEpisode: false,
      expiresAt: null,
      requiresLogin: true,
      dailyAdUsed: 0,
      dailyAdRemaining: DAILY_REWARDED_AD_CAP,
      walletBalanceCoins: 0,
      coinUnlockCost: COIN_COST_PER_EPISODE_UNLOCK,
      seriesPricePaise: params.series.series_price_paise,
    };
  }

  const adQuota = getDailyAdUsage(db, params.userId, now);
  const walletBalance = getWalletBalance(db, params.userId);

  if (!isPublished) {
    return {
      allowed: false,
      reason: 'locked',
      isFreeEpisode: false,
      expiresAt: null,
      requiresLogin: false,
      dailyAdUsed: adQuota.used,
      dailyAdRemaining: adQuota.remaining,
      walletBalanceCoins: walletBalance,
      coinUnlockCost: COIN_COST_PER_EPISODE_UNLOCK,
      seriesPricePaise: params.series.series_price_paise,
    };
  }

  // Priority 2: Active Membership
  const membership = getActiveMembership(db, params.userId, now);
  if (membership) {
    return {
      allowed: true,
      reason: 'membership',
      isFreeEpisode: false,
      expiresAt: membership.currentPeriodEnd,
      requiresLogin: false,
      dailyAdUsed: adQuota.used,
      dailyAdRemaining: adQuota.remaining,
      walletBalanceCoins: walletBalance,
      coinUnlockCost: COIN_COST_PER_EPISODE_UNLOCK,
      seriesPricePaise: params.series.series_price_paise,
    };
  }

  // Priority 3: Active 24-hour Series Pass (does not override strictly premium_only if business separates membership-only exclusives, otherwise unlocks standard series episodes)
  if (params.episode.access_rule !== 'premium_only') {
    const pass = getActiveSeriesPass(db, params.userId, params.series.id, now);
    if (pass) {
      return {
        allowed: true,
        reason: 'series_pass',
        isFreeEpisode: false,
        expiresAt: pass.expiresAt,
        requiresLogin: false,
        dailyAdUsed: adQuota.used,
        dailyAdRemaining: adQuota.remaining,
        walletBalanceCoins: walletBalance,
        coinUnlockCost: COIN_COST_PER_EPISODE_UNLOCK,
        seriesPricePaise: params.series.series_price_paise,
      };
    }

    // Priority 4: Existing per-episode unlock (rewarded_ad, coin_wallet, admin_grant, promo)
    const epUnlock = db.get<{ id: string }>(
      'SELECT id FROM episode_unlocks WHERE user_id = ? AND episode_id = ?',
      params.userId,
      params.episode.id,
    );
    if (epUnlock) {
      return {
        allowed: true,
        reason: 'episode_unlock',
        isFreeEpisode: false,
        expiresAt: null,
        requiresLogin: false,
        dailyAdUsed: adQuota.used,
        dailyAdRemaining: adQuota.remaining,
        walletBalanceCoins: walletBalance,
        coinUnlockCost: COIN_COST_PER_EPISODE_UNLOCK,
        seriesPricePaise: params.series.series_price_paise,
      };
    }
  }

  // Priority 5: Locked
  return {
    allowed: false,
    reason: 'locked',
    isFreeEpisode: false,
    expiresAt: null,
    requiresLogin: false,
    dailyAdUsed: adQuota.used,
    dailyAdRemaining: adQuota.remaining,
    walletBalanceCoins: walletBalance,
    coinUnlockCost: COIN_COST_PER_EPISODE_UNLOCK,
    seriesPricePaise: params.series.series_price_paise,
  };
}

export function getSeriesEntitlementSummary(
  db: DatabaseClient,
  userId: string | null,
  seriesId: string,
  now: Date = new Date(),
): SeriesEntitlementSummary {
  const quotaDate = istDateKey(now);
  if (!userId) {
    return {
      hasActiveMembership: false,
      membershipStatus: null,
      membershipExpiresAt: null,
      hasActiveSeriesPass: false,
      seriesPassExpiresAt: null,
      unlockedEpisodeIds: [],
      dailyAdUsed: 0,
      dailyAdRemaining: DAILY_REWARDED_AD_CAP,
      dailyAdQuotaDateIst: quotaDate,
      walletBalanceCoins: 0,
    };
  }

  const membership = getActiveMembership(db, userId, now);
  const seriesPass = getActiveSeriesPass(db, userId, seriesId, now);
  const adQuota = getDailyAdUsage(db, userId, now);
  const unlocks = db.all<{ episode_id: string }>(
    'SELECT episode_id FROM episode_unlocks WHERE user_id = ? AND series_id = ?',
    userId,
    seriesId,
  );
  const walletBalanceCoins = getWalletBalance(db, userId);

  return {
    hasActiveMembership: membership !== null,
    membershipStatus: membership?.status ?? null,
    membershipExpiresAt: membership?.currentPeriodEnd ?? null,
    hasActiveSeriesPass: seriesPass !== null,
    seriesPassExpiresAt: seriesPass?.expiresAt ?? null,
    unlockedEpisodeIds: unlocks.map((u) => u.episode_id),
    dailyAdUsed: adQuota.used,
    dailyAdRemaining: adQuota.remaining,
    dailyAdQuotaDateIst: adQuota.quotaDateIst,
    walletBalanceCoins,
  };
}
