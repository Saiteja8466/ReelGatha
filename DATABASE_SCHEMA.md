# ReelGatha — PostgreSQL Database Schema

This schema powers ReelGatha on **Supabase (PostgreSQL)**. It covers all **15 required tables**, strict relational constraints, indexes for fast mobile pagination, Indian Standard Time (`Asia/Kolkata`) quota logic, and **Row Level Security (RLS)**.

> **Beginner Note:** Think of PostgreSQL tables like strongly-typed spreadsheets that enforce rules automatically. **Primary Keys (`id`)** uniquely identify each row, **Foreign Keys** guarantee relationships never break (e.g., an episode cannot belong to a deleted series), and **Row Level Security (RLS)** acts like a security guard checking *who* is asking before returning any row.

---

## Core Design Principles
- **UUID Primary Keys** (`gen_random_uuid()`) for safe public referencing without exposing sequential business counts.
- **INR Currency Precision:** Store prices in **paise** (`integer`, e.g., `₹2 = 200` paise, `₹699 = 69900` paise) to avoid floating-point rounding bugs!
- **Timestamps:** Always `timestamptz` (UTC stored, converted to `Asia/Kolkata` where business rules require IST midnight resets).
- **No Video Blobs in PostgreSQL:** Only store Cloudflare Stream `video_asset_id` and image URLs.

---

## Table Specifications (All 15 Tables)

### 1. `profiles`
Extends Supabase `auth.users` with viewer profile & localization preferences.
- `id` `uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE`
- `full_name` `text`
- `phone_number` `text UNIQUE`
- `avatar_url` `text`
- `preferred_language` `text NOT NULL DEFAULT 'en' CHECK (preferred_language IN ('en', 'te', 'hi'))`
- `country_code` `text NOT NULL DEFAULT 'IN'`
- `is_active` `boolean NOT NULL DEFAULT true`
- `created_at` `timestamptz NOT NULL DEFAULT now()`
- `updated_at` `timestamptz NOT NULL DEFAULT now()`
- **RLS:** Users can `SELECT` and `UPDATE` only their own row (`auth.uid() = id`). Admins can view via admin role/service key.

### 2. `genres`
Stores the 10 core drama categories (Romance, Mafia, Thriller, Fantasy, Horror, Comedy, Family, Mystery, Action, Drama).
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `slug` `text NOT NULL UNIQUE` (e.g., `'romance'`, `'mafia'`, `'thriller'`)
- `name_en` `text NOT NULL`
- `name_te` `text`
- `name_hi` `text`
- `icon_name` `text`
- `sort_order` `integer NOT NULL DEFAULT 0`
- `is_active` `boolean NOT NULL DEFAULT true`
- `created_at` `timestamptz NOT NULL DEFAULT now()`
- **RLS:** Public read for active genres; write restricted to `admin_users`.

### 3. `series`
Each short-drama series supporting 30–40+ episodes.
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `slug` `text NOT NULL UNIQUE`
- `title` `text NOT NULL`
- `title_te` `text`
- `title_hi` `text`
- `description` `text NOT NULL`
- `primary_genre_id` `uuid NOT NULL REFERENCES genres(id)`
- `secondary_genre_ids` `uuid[] NOT NULL DEFAULT '{}'`
- `language` `text NOT NULL DEFAULT 'en' CHECK (language IN ('en', 'te', 'hi'))`
- `poster_url` `text NOT NULL`
- `banner_url` `text NOT NULL`
- `total_episodes` `integer NOT NULL DEFAULT 0 CHECK (total_episodes >= 0)`
- `free_episode_count` `integer NOT NULL DEFAULT 6 CHECK (free_episode_count >= 0)`
- `series_price_paise` `integer NOT NULL DEFAULT 200 CHECK (series_price_paise >= 0)` (₹2 intro price = 200 paise)
- `is_featured` `boolean NOT NULL DEFAULT false`
- `is_trending` `boolean NOT NULL DEFAULT false`
- `is_premium_only` `boolean NOT NULL DEFAULT false`
- `publication_status` `text NOT NULL DEFAULT 'draft' CHECK (publication_status IN ('draft', 'scheduled', 'published', 'archived'))`
- `release_date` `timestamptz`
- `view_count` `bigint NOT NULL DEFAULT 0`
- `created_at` `timestamptz NOT NULL DEFAULT now()`
- `updated_at` `timestamptz NOT NULL DEFAULT now()`
- **Indexes:** `(publication_status, release_date DESC)`, `(primary_genre_id, publication_status)`, `(is_featured)`, `(is_trending)`.
- **RLS:** Normal users can `SELECT` only rows where `publication_status = 'published'` and `(release_date IS NULL OR release_date <= now())`.

### 4. `episodes`
Individual vertical episodes (30–40+ per series).
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `series_id` `uuid NOT NULL REFERENCES series(id) ON DELETE CASCADE`
- `episode_number` `integer NOT NULL CHECK (episode_number >= 1)`
- `title` `text NOT NULL`
- `description` `text`
- `thumbnail_url` `text NOT NULL`
- `video_asset_id` `text NOT NULL` (Cloudflare Stream UID — never raw video binary)
- `duration_seconds` `integer NOT NULL CHECK (duration_seconds > 0)`
- `access_rule` `text NOT NULL DEFAULT 'standard' CHECK (access_rule IN ('free', 'standard', 'premium_only'))`
- `publication_status` `text NOT NULL DEFAULT 'draft' CHECK (publication_status IN ('draft', 'scheduled', 'published', 'archived'))`
- `release_date` `timestamptz`
- `created_at` `timestamptz NOT NULL DEFAULT now()`
- `updated_at` `timestamptz NOT NULL DEFAULT now()`
- **Constraints:** `UNIQUE (series_id, episode_number)`
- **Indexes:** `INDEX idx_episodes_series_page ON episodes (series_id, episode_number ASC) WHERE publication_status = 'published'` (powers fast 15-item pagination).
- **RLS:** Public metadata (`id`, `series_id`, `episode_number`, `title`, `thumbnail_url`, `duration_seconds`, `access_rule`) readable when published; playback tokens are issued ONLY by secure backend function after entitlement check.

### 5. `user_watch_history`
Tracks watch progress and enables "Continue Watching" + "Resume Watching".
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `user_id` `uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE`
- `series_id` `uuid NOT NULL REFERENCES series(id) ON DELETE CASCADE`
- `episode_id` `uuid NOT NULL REFERENCES episodes(id) ON DELETE CASCADE`
- `progress_seconds` `integer NOT NULL DEFAULT 0 CHECK (progress_seconds >= 0)`
- `completed` `boolean NOT NULL DEFAULT false`
- `last_watched_at` `timestamptz NOT NULL DEFAULT now()`
- **Constraints:** `UNIQUE (user_id, episode_id)`
- **Indexes:** `(user_id, last_watched_at DESC)`
- **RLS:** User can `SELECT`, `INSERT`, `UPDATE`, `DELETE` only where `auth.uid() = user_id`.

### 6. `user_watchlist`
User's saved/bookmarked drama series ("My Watchlist").
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `user_id` `uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE`
- `series_id` `uuid NOT NULL REFERENCES series(id) ON DELETE CASCADE`
- `created_at` `timestamptz NOT NULL DEFAULT now()`
- **Constraints:** `UNIQUE (user_id, series_id)`
- **RLS:** User can `SELECT`, `INSERT`, `DELETE` only where `auth.uid() = user_id`.

### 7. `episode_unlocks`
Permanent per-episode unlock ledger (from rewarded ads or promotional grants).
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `user_id` `uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE`
- `series_id` `uuid NOT NULL REFERENCES series(id) ON DELETE CASCADE`
- `episode_id` `uuid NOT NULL REFERENCES episodes(id) ON DELETE CASCADE`
- `unlock_source` `text NOT NULL CHECK (unlock_source IN ('rewarded_ad', 'admin_grant', 'promo'))`
- `ad_verification_id` `text UNIQUE` (prevents replaying the same AdMob reward callback)
- `unlocked_at` `timestamptz NOT NULL DEFAULT now()`
- **Constraints:** `UNIQUE (user_id, episode_id)`
- **RLS:** User can `SELECT` own rows only (`auth.uid() = user_id`). **Only backend `service_role` / SECURITY DEFINER RPC can `INSERT`**, never the client directly!

### 8. `series_purchases`
Permanent ₹2 (or configured price) one-time series unlock records.
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `user_id` `uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE`
- `series_id` `uuid NOT NULL REFERENCES series(id) ON DELETE RESTRICT`
- `transaction_id` `uuid NOT NULL REFERENCES payment_transactions(id)`
- `status` `text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'refunded', 'revoked'))`
- `purchased_at` `timestamptz NOT NULL DEFAULT now()`
- `revoked_at` `timestamptz`
- **Constraints:** `UNIQUE (user_id, series_id)` (or partial unique index `WHERE status = 'active'`)
- **RLS:** User can `SELECT` own rows only; writes restricted strictly to backend verification functions.

### 9. `daily_ad_limits`
Enforces max **10 rewarded unlocks per user per day** resetting at **midnight `Asia/Kolkata`**.
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `user_id` `uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE`
- `quota_date_ist` `date NOT NULL` (computed server-side via `(now() AT TIME ZONE 'Asia/Kolkata')::date`)
- `unlocks_used` `integer NOT NULL DEFAULT 0 CHECK (unlocks_used >= 0 AND unlocks_used <= 10)`
- `updated_at` `timestamptz NOT NULL DEFAULT now()`
- **Constraints:** `UNIQUE (user_id, quota_date_ist)`
- **RLS:** User can `SELECT` own quota counter; `INSERT`/`UPDATE` strictly restricted to backend rewarded-ad verification RPC.

### 10. `subscriptions`
Tracks optional Premium Membership (₹699/month) and configurable benefit flags.
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `user_id` `uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE`
- `plan_code` `text NOT NULL` (e.g., `'reelgatha_premium_monthly_699'`)
- `provider` `text NOT NULL CHECK (provider IN ('google_play', 'revenuecat'))`
- `provider_subscription_id` `text NOT NULL UNIQUE`
- `status` `text NOT NULL CHECK (status IN ('active', 'grace_period', 'cancelled', 'expired', 'refunded', 'paused'))`
- `price_paise` `integer NOT NULL CHECK (price_paise >= 0)`
- `currency` `text NOT NULL DEFAULT 'INR'`
- `benefits_json` `jsonb NOT NULL DEFAULT '{"ad_free": true, "premium_series": true, "premium_episodes": true, "exclusive_content": true}'::jsonb`
- `current_period_start` `timestamptz NOT NULL`
- `current_period_end` `timestamptz NOT NULL`
- `auto_renew` `boolean NOT NULL DEFAULT true`
- `cancelled_at` `timestamptz`
- `created_at` `timestamptz NOT NULL DEFAULT now()`
- `updated_at` `timestamptz NOT NULL DEFAULT now()`
- **Indexes:** `(user_id, status, current_period_end DESC)`
- **RLS:** User can `SELECT` own subscriptions only; mutations restricted to backend billing webhooks / verification functions.

### 11. `payment_transactions`
Immutable financial audit log for all purchases, subscriptions, renewals, and refunds.
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `user_id` `uuid NOT NULL REFERENCES profiles(id) ON DELETE RESTRICT`
- `transaction_type` `text NOT NULL CHECK (transaction_type IN ('series_purchase', 'subscription_initial', 'subscription_renewal', 'refund', 'chargeback'))`
- `provider` `text NOT NULL CHECK (provider IN ('google_play', 'revenuecat'))`
- `provider_transaction_id` `text NOT NULL`
- `provider_purchase_token_hash` `text`
- `product_id` `text NOT NULL`
- `series_id` `uuid REFERENCES series(id)`
- `amount_paise` `integer NOT NULL`
- `currency` `text NOT NULL DEFAULT 'INR'`
- `status` `text NOT NULL CHECK (status IN ('pending', 'verified', 'failed', 'refunded', 'chargeback'))`
- `is_sandbox` `boolean NOT NULL DEFAULT true`
- `raw_verification_payload` `jsonb`
- `created_at` `timestamptz NOT NULL DEFAULT now()`
- `updated_at` `timestamptz NOT NULL DEFAULT now()`
- **Constraints:** `UNIQUE (provider, provider_transaction_id)` (prevents duplicate billing grants!)
- **RLS:** User can `SELECT` own non-sensitive receipt fields (`status`, `amount_paise`, `transaction_type`, `created_at`); `INSERT`/`UPDATE` strictly backend-only.

### 12. `advertisements`
Configures sponsored placements, banner promos, and ad campaign metadata.
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `title` `text NOT NULL`
- `placement_type` `text NOT NULL CHECK (placement_type IN ('home_sponsored', 'feed_native', 'episode_break', 'rewarded_config'))`
- `sponsor_name` `text`
- `media_url` `text`
- `target_url` `text`
- `admob_unit_id_key` `text` (references config key, never secret keys)
- `is_active` `boolean NOT NULL DEFAULT false`
- `starts_at` `timestamptz`
- `ends_at` `timestamptz`
- `priority` `integer NOT NULL DEFAULT 0`
- `created_at` `timestamptz NOT NULL DEFAULT now()`
- **RLS:** Users can `SELECT` active non-sensitive placements (`is_active = true`); admin-only writes.

### 13. `notifications`
In-app alerts (new episodes, purchase receipts, membership renewal reminders, support updates).
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `user_id` `uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE`
- `title` `text NOT NULL`
- `body` `text NOT NULL`
- `notification_type` `text NOT NULL CHECK (notification_type IN ('new_episode', 'purchase', 'membership', 'system', 'support'))`
- `deep_link` `text`
- `is_read` `boolean NOT NULL DEFAULT false`
- `created_at` `timestamptz NOT NULL DEFAULT now()`
- **Indexes:** `(user_id, is_read, created_at DESC)`
- **RLS:** User can `SELECT` and `UPDATE` (`is_read` only) their own notifications.

### 14. `support_tickets`
Customer support & refund/playback issue requests from mobile users.
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `user_id` `uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE`
- `category` `text NOT NULL CHECK (category IN ('playback', 'payment', 'rewarded_ad', 'account', 'content', 'other'))`
- `subject` `text NOT NULL`
- `description` `text NOT NULL`
- `status` `text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'in_progress', 'resolved', 'closed'))`
- `admin_reply` `text`
- `created_at` `timestamptz NOT NULL DEFAULT now()`
- `updated_at` `timestamptz NOT NULL DEFAULT now()`
- **RLS:** User can `SELECT` and `INSERT` own tickets; only admins can update `status` and `admin_reply`.

### 15. `admin_users`
Authorized administrator access control table. **Never exposed to normal app users.**
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `user_id` `uuid NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE`
- `role` `text NOT NULL CHECK (role IN ('super_admin', 'content_manager', 'finance_analyst', 'support_agent'))`
- `is_active` `boolean NOT NULL DEFAULT true`
- `created_at` `timestamptz NOT NULL DEFAULT now()`
- `updated_at` `timestamptz NOT NULL DEFAULT now()`
- **RLS:** **ZERO public/authenticated client `SELECT`/`INSERT`/`UPDATE`/`DELETE` policies.** Checked exclusively inside server-side functions (`service_role` or `SECURITY DEFINER` admin guard).
