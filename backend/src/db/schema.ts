export const SQLITE_SCHEMA_SQL = `
PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;

CREATE TABLE IF NOT EXISTS profiles (
  id TEXT PRIMARY KEY,
  email TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  full_name TEXT NOT NULL,
  phone_number TEXT UNIQUE,
  avatar_url TEXT,
  avatar_index INTEGER NOT NULL DEFAULT 0,
  preferred_language TEXT NOT NULL DEFAULT 'en' CHECK (preferred_language IN ('en', 'te', 'hi')),
  country_code TEXT NOT NULL DEFAULT 'IN',
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS admin_users (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL UNIQUE REFERENCES profiles(id) ON DELETE CASCADE,
  role TEXT NOT NULL CHECK (role IN ('super_admin', 'content_manager', 'finance_analyst', 'support_agent')),
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS genres (
  id TEXT PRIMARY KEY,
  slug TEXT NOT NULL UNIQUE,
  name_en TEXT NOT NULL,
  name_te TEXT,
  name_hi TEXT,
  icon_name TEXT NOT NULL DEFAULT 'movie',
  color_hex TEXT NOT NULL DEFAULT '#F5C451',
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS series (
  id TEXT PRIMARY KEY,
  slug TEXT NOT NULL UNIQUE,
  title TEXT NOT NULL,
  title_te TEXT NOT NULL DEFAULT '',
  title_hi TEXT NOT NULL DEFAULT '',
  description TEXT NOT NULL,
  primary_genre_id TEXT NOT NULL REFERENCES genres(id),
  language TEXT NOT NULL DEFAULT 'en' CHECK (language IN ('en', 'te', 'hi')),
  poster_url TEXT NOT NULL,
  banner_url TEXT NOT NULL,
  cast_info TEXT NOT NULL DEFAULT '[]',
  trailer_url TEXT,
  total_episodes INTEGER NOT NULL DEFAULT 0 CHECK (total_episodes >= 0),
  free_episode_count INTEGER NOT NULL DEFAULT 6 CHECK (free_episode_count >= 0),
  series_price_paise INTEGER NOT NULL DEFAULT 200 CHECK (series_price_paise >= 0),
  is_featured INTEGER NOT NULL DEFAULT 0,
  is_popular INTEGER NOT NULL DEFAULT 0,
  is_recently_added INTEGER NOT NULL DEFAULT 1,
  is_trending INTEGER NOT NULL DEFAULT 0,
  is_recommended INTEGER NOT NULL DEFAULT 0,
  is_premium_only INTEGER NOT NULL DEFAULT 0,
  publication_status TEXT NOT NULL DEFAULT 'draft' CHECK (publication_status IN ('draft', 'scheduled', 'published', 'archived')),
  release_date TEXT,
  view_count INTEGER NOT NULL DEFAULT 0 CHECK (view_count >= 0),
  rating REAL NOT NULL DEFAULT 4.8,
  creator_id TEXT NOT NULL DEFAULT 'studio_reelgatha',
  creator_handle TEXT NOT NULL DEFAULT '@ReelGathaOriginals',
  likes_count INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS seasons (
  id TEXT PRIMARY KEY,
  series_id TEXT NOT NULL REFERENCES series(id) ON DELETE CASCADE,
  season_number INTEGER NOT NULL CHECK (season_number >= 1),
  title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  poster_url TEXT,
  publication_status TEXT NOT NULL DEFAULT 'published' CHECK (publication_status IN ('draft', 'scheduled', 'published', 'archived')),
  release_date TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  UNIQUE (series_id, season_number)
);

CREATE TABLE IF NOT EXISTS video_assets (
  id TEXT PRIMARY KEY,
  series_id TEXT REFERENCES series(id) ON DELETE SET NULL,
  storage_provider TEXT NOT NULL CHECK (storage_provider IN ('local_fs', 'supabase_storage', 'cloudflare_r2', 'cloudflare_stream', 'external_hls')),
  object_key TEXT NOT NULL,
  playback_url TEXT,
  hls_manifest_url TEXT,
  thumbnail_url TEXT,
  mime_type TEXT NOT NULL DEFAULT 'video/mp4',
  file_size_bytes INTEGER NOT NULL DEFAULT 0,
  duration_seconds INTEGER NOT NULL DEFAULT 0,
  processing_status TEXT NOT NULL DEFAULT 'ready' CHECK (processing_status IN ('pending', 'processing', 'ready', 'failed')),
  created_by TEXT REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS episodes (
  id TEXT PRIMARY KEY,
  series_id TEXT NOT NULL REFERENCES series(id) ON DELETE CASCADE,
  season_id TEXT REFERENCES seasons(id) ON DELETE SET NULL,
  episode_number INTEGER NOT NULL CHECK (episode_number >= 1),
  title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  thumbnail_url TEXT NOT NULL DEFAULT '',
  video_asset_id TEXT NOT NULL DEFAULT '',
  video_asset_ref TEXT REFERENCES video_assets(id) ON DELETE SET NULL,
  duration_seconds INTEGER NOT NULL DEFAULT 90 CHECK (duration_seconds > 0),
  access_rule TEXT NOT NULL DEFAULT 'standard' CHECK (access_rule IN ('free', 'standard', 'premium_only')),
  publication_status TEXT NOT NULL DEFAULT 'draft' CHECK (publication_status IN ('draft', 'scheduled', 'published', 'archived')),
  release_date TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  UNIQUE (series_id, episode_number)
);

CREATE TABLE IF NOT EXISTS user_watch_history (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  series_id TEXT NOT NULL REFERENCES series(id) ON DELETE CASCADE,
  episode_id TEXT NOT NULL REFERENCES episodes(id) ON DELETE CASCADE,
  episode_number INTEGER NOT NULL,
  progress_seconds INTEGER NOT NULL DEFAULT 0 CHECK (progress_seconds >= 0),
  duration_seconds INTEGER NOT NULL DEFAULT 90 CHECK (duration_seconds > 0),
  completed INTEGER NOT NULL DEFAULT 0,
  last_watched_at TEXT NOT NULL,
  UNIQUE (user_id, episode_id)
);

CREATE TABLE IF NOT EXISTS user_watchlist (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  series_id TEXT NOT NULL REFERENCES series(id) ON DELETE CASCADE,
  created_at TEXT NOT NULL,
  UNIQUE (user_id, series_id)
);

CREATE TABLE IF NOT EXISTS membership_plans (
  id TEXT PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  description TEXT NOT NULL,
  price_paise INTEGER NOT NULL CHECK (price_paise > 0),
  currency TEXT NOT NULL DEFAULT 'INR' CHECK (currency = 'INR'),
  billing_cycle_days INTEGER NOT NULL CHECK (billing_cycle_days > 0),
  benefits_json TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS payment_transactions (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE RESTRICT,
  transaction_type TEXT NOT NULL CHECK (transaction_type IN ('series_purchase', 'subscription_initial', 'subscription_renewal', 'refund', 'chargeback')),
  provider TEXT NOT NULL CHECK (provider IN ('google_play', 'revenuecat', 'razorpay')),
  provider_transaction_id TEXT NOT NULL,
  razorpay_order_id TEXT UNIQUE,
  razorpay_payment_id TEXT UNIQUE,
  razorpay_signature_verified INTEGER NOT NULL DEFAULT 0,
  product_id TEXT NOT NULL,
  plan_id TEXT REFERENCES membership_plans(id) ON DELETE SET NULL,
  series_id TEXT REFERENCES series(id) ON DELETE RESTRICT,
  amount_paise INTEGER NOT NULL CHECK (amount_paise >= 0),
  currency TEXT NOT NULL DEFAULT 'INR' CHECK (currency = 'INR'),
  status TEXT NOT NULL CHECK (status IN ('pending', 'verified', 'failed', 'refunded', 'chargeback')),
  is_sandbox INTEGER NOT NULL DEFAULT 1,
  raw_verification_payload TEXT,
  verified_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  UNIQUE (provider, provider_transaction_id)
);

CREATE TABLE IF NOT EXISTS series_purchases (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  series_id TEXT NOT NULL REFERENCES series(id) ON DELETE RESTRICT,
  transaction_id TEXT NOT NULL UNIQUE REFERENCES payment_transactions(id) ON DELETE RESTRICT,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'expired', 'refunded', 'revoked')),
  purchased_at TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  revoked_at TEXT
);

CREATE TABLE IF NOT EXISTS episode_unlocks (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  series_id TEXT NOT NULL REFERENCES series(id) ON DELETE CASCADE,
  episode_id TEXT NOT NULL REFERENCES episodes(id) ON DELETE CASCADE,
  unlock_source TEXT NOT NULL CHECK (unlock_source IN ('rewarded_ad', 'coin_wallet', 'admin_grant', 'promo')),
  ad_verification_id TEXT UNIQUE,
  unlocked_at TEXT NOT NULL,
  UNIQUE (user_id, episode_id)
);

CREATE TABLE IF NOT EXISTS daily_ad_limits (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  quota_date_ist TEXT NOT NULL,
  unlocks_used INTEGER NOT NULL DEFAULT 0 CHECK (unlocks_used >= 0 AND unlocks_used <= 10),
  updated_at TEXT NOT NULL,
  UNIQUE (user_id, quota_date_ist)
);

CREATE TABLE IF NOT EXISTS subscriptions (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  plan_code TEXT NOT NULL,
  plan_id TEXT REFERENCES membership_plans(id) ON DELETE SET NULL,
  provider TEXT NOT NULL CHECK (provider IN ('google_play', 'revenuecat', 'razorpay')),
  provider_subscription_id TEXT NOT NULL UNIQUE,
  razorpay_subscription_id TEXT UNIQUE,
  latest_transaction_id TEXT UNIQUE REFERENCES payment_transactions(id) ON DELETE RESTRICT,
  status TEXT NOT NULL CHECK (status IN ('active', 'grace_period', 'cancelled', 'expired', 'refunded', 'paused')),
  price_paise INTEGER NOT NULL CHECK (price_paise >= 0),
  currency TEXT NOT NULL DEFAULT 'INR' CHECK (currency = 'INR'),
  benefits_json TEXT NOT NULL,
  current_period_start TEXT NOT NULL,
  current_period_end TEXT NOT NULL,
  auto_renew INTEGER NOT NULL DEFAULT 1,
  cancelled_at TEXT,
  revoked_at TEXT,
  revoke_reason TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS wallets (
  user_id TEXT PRIMARY KEY REFERENCES profiles(id) ON DELETE CASCADE,
  balance_coins INTEGER NOT NULL DEFAULT 0 CHECK (balance_coins >= 0),
  lifetime_earned_coins INTEGER NOT NULL DEFAULT 0 CHECK (lifetime_earned_coins >= 0),
  lifetime_spent_coins INTEGER NOT NULL DEFAULT 0 CHECK (lifetime_spent_coins >= 0),
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS wallet_transactions (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  tx_type TEXT NOT NULL CHECK (tx_type IN (
    'reward_checkin',
    'reward_ad',
    'referral_bonus',
    'episode_unlock_spend',
    'admin_credit',
    'admin_debit',
    'refund_adjustment'
  )),
  coins_delta INTEGER NOT NULL CHECK (coins_delta <> 0),
  balance_after INTEGER NOT NULL CHECK (balance_after >= 0),
  reference_id TEXT,
  description TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS reward_claims (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  reward_type TEXT NOT NULL CHECK (reward_type IN ('daily_checkin', 'rewarded_ad_coins', 'streak_bonus', 'welcome_bonus')),
  reward_date_ist TEXT NOT NULL,
  coins_awarded INTEGER NOT NULL CHECK (coins_awarded > 0),
  verification_ref TEXT,
  claimed_at TEXT NOT NULL,
  UNIQUE (user_id, reward_type, reward_date_ist)
);

CREATE TABLE IF NOT EXISTS user_referral_codes (
  user_id TEXT PRIMARY KEY REFERENCES profiles(id) ON DELETE CASCADE,
  referral_code TEXT NOT NULL UNIQUE,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS referrals (
  id TEXT PRIMARY KEY,
  referrer_user_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  referred_user_id TEXT NOT NULL UNIQUE REFERENCES profiles(id) ON DELETE CASCADE,
  referral_code TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'rewarded',
  referrer_coins INTEGER NOT NULL DEFAULT 50,
  referred_coins INTEGER NOT NULL DEFAULT 25,
  created_at TEXT NOT NULL,
  rewarded_at TEXT,
  CHECK (referrer_user_id <> referred_user_id)
);

CREATE TABLE IF NOT EXISTS notifications (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  notification_type TEXT NOT NULL CHECK (notification_type IN ('new_episode', 'purchase', 'membership', 'system', 'support')),
  series_id TEXT,
  is_read INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS support_tickets (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  category TEXT NOT NULL,
  subject TEXT NOT NULL,
  description TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'in_progress', 'resolved', 'closed')),
  admin_reply TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS razorpay_webhook_events (
  event_id TEXT PRIMARY KEY,
  event_type TEXT NOT NULL,
  received_at TEXT NOT NULL
);
`;
