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
- **Constraints:** `UNIQUE (series_id, episode_number)`, `UNIQUE (id, series_id)` (supports composite foreign keys preventing cross-series episode mismatches).
- **Indexes:** `INDEX idx_episodes_series_page ON episodes (series_id, episode_number ASC) WHERE publication_status = 'published'` (powers fast 15-item pagination).
- **RLS:** Public column-level metadata (`id`, `series_id`, `episode_number`, `title`, `description`, `thumbnail_url`, `duration_seconds`, `access_rule`, `publication_status`, `release_date`, `created_at`, `updated_at`) is readable only when BOTH the episode and its parent `series` are `'published'` and released (`release_date IS NULL OR release_date <= now()`). `video_asset_id` is excluded from `anon`/`authenticated` `SELECT` grants and returned only via server-side `check_episode_entitlement_server`.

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
Time-limited **24-hour** ₹2 (or configured series price) one-time series unlock pass records. Once expired, refunded, or revoked, access stops immediately; users may purchase a fresh 24-hour pass later under a new verified transaction.
- `id` `uuid PRIMARY KEY DEFAULT gen_random_uuid()`
- `user_id` `uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE`
- `series_id` `uuid NOT NULL REFERENCES series(id) ON DELETE RESTRICT`
- `transaction_id` `uuid NOT NULL UNIQUE REFERENCES payment_transactions(id) ON DELETE RESTRICT`
- `status` `text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'expired', 'refunded', 'revoked'))`
- `purchased_at` `timestamptz NOT NULL DEFAULT now()`
- `expires_at` `timestamptz NOT NULL DEFAULT (now() + interval '24 hours')`
- `revoked_at` `timestamptz`
- **Constraints:** `UNIQUE (transaction_id)` (prevents transaction reuse); `CHECK (expires_at > purchased_at AND extract(epoch FROM (expires_at - purchased_at)) = 86400)` (enforces exact 24h duration); `CHECK (status NOT IN ('refunded', 'revoked') OR revoked_at IS NOT NULL)`; `CHECK (status <> 'active' OR revoked_at IS NULL)`.
- **Indexes:** Partial index `idx_series_purchases_active_access` on `(user_id, series_id, expires_at DESC) WHERE status = 'active' AND revoked_at IS NULL`; history index `idx_series_purchases_user_purchased` on `(user_id, purchased_at DESC)`.
- **Triggers:**
  - `trg_series_purchases_integrity` (`guard_series_purchase_integrity`): forces `expires_at := purchased_at + interval '24 hours'`, requires the referenced `payment_transactions` row to belong to the same `(user_id, series_id)` with `transaction_type = 'series_purchase'` and `status = 'verified'` for active rows, keeps `purchased_at` immutable, and forbids reactivating refunded/revoked rows.
  - Linked `trg_payment_transactions_refund_sync` (`sync_series_purchase_refund`) automatically sets `status = 'refunded'` and `revoked_at` if the underlying `payment_transactions` row transitions to `'refunded'` or `'chargeback'`.
- **RLS:** User can `SELECT` own rows only (`auth.uid() = user_id`); `INSERT`/`UPDATE`/`DELETE` restricted strictly to `service_role` / `grant_series_purchase_server`.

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

---

## Server-Side Security Guards, Triggers & Verification RPCs (Phase 3)

### Column & Trigger Protections Added
- **`payment_transactions`:** Added `verified_at timestamptz` (auto-stamped via `stamp_payment_transaction_verified_at()`), `ON DELETE RESTRICT` on `series_id`, `CHECK (amount_paise >= 0)`, `CHECK (currency ~ '^[A-Z]{3}$')`, column-level `SELECT` grant (omitting `provider_purchase_token_hash` and `raw_verification_payload`), and `trg_payment_transactions_refund_sync` (`sync_series_purchase_refund()`) to automatically mark any linked `series_purchases` row as `'refunded'` with `revoked_at` upon refund or chargeback.
- **`episode_unlocks`:** Client writes remain revoked (`SELECT` own only); enforced `CHECK (unlock_source <> 'rewarded_ad' OR (ad_verification_id IS NOT NULL AND length(btrim(ad_verification_id)) > 0))` alongside `UNIQUE (ad_verification_id)` and `UNIQUE (user_id, episode_id)`.
- **`daily_ad_limits`:** Client writes remain revoked (`SELECT` own only); enforces `quota_date_ist = (now() AT TIME ZONE 'Asia/Kolkata')::date` and `unlocks_used <= 10`.
- **`subscriptions`:** Client writes remain revoked (`SELECT` own only); enforces `CHECK (currency ~ '^[A-Z]{3}$')` and `CHECK (current_period_end > current_period_start)`.

### Trusted Backend (`service_role` Only) Functions
All server monetization RPCs use `SECURITY DEFINER`, `SET search_path = pg_catalog, public`, and `REVOKE ALL ... FROM public, anon, authenticated; GRANT EXECUTE ... TO service_role;`:
1. **`public.has_active_series_purchase(p_user_id uuid, p_series_id uuid) -> boolean`**: Verifies `status = 'active'`, `revoked_at IS NULL`, `purchased_at <= now()`, `expires_at > now()`, and matching `payment_transactions.status = 'verified'`.
2. **`public.grant_series_purchase_server(p_user_id uuid, p_series_id uuid, p_transaction_id uuid) -> series_purchases`**: Verifies requested `series` exists, locks the `payment_transactions` row (`FOR UPDATE`), enforces ownership, `series_purchase` type, `'verified'` status, `currency = 'INR'`, and exact `amount_paise = series.series_price_paise` before inserting a 24-hour `series_purchases` row idempotently (`expires_at = verified_at + interval '24 hours'`).
3. **`public.grant_rewarded_ad_unlock_server(p_user_id uuid, p_series_id uuid, p_episode_id uuid, p_ad_verification_id text)`**: Rejects inactive profiles, unpublished or `premium_only` content, already-free or already-unlocked episodes, and duplicate `ad_verification_id`; row-locks today's `Asia/Kolkata` quota (`FOR UPDATE`), enforces `< 10` per IST day, atomically increments `daily_ad_limits`, and inserts `episode_unlocks`.
4. **`public.check_episode_entitlement_server(p_user_id uuid, p_episode_id uuid)`**: Authoritatively resolves playback eligibility and returns `video_asset_id` strictly to server callers in order: published checks -> free episode rule -> active subscription -> unexpired/unrevoked/verified 24-hour `series_purchases` pass -> permanent `episode_unlocks`.
5. **`public.get_remaining_ad_unlocks_ist()`**: Callable by `authenticated` strictly for `auth.uid()` (returns `0` if `NULL`), never accepting another user's UUID.


---

## Additive Migration 0002 — Membership Lifecycle & Final Monetization Hardening (`202612290002_monetization_membership_hardening.sql`)

Created as a separate additive migration so `202612290001_initial_schema.sql` remains unmodified after deployment readiness review.
- **`subscriptions` extensions:** Added `latest_transaction_id uuid UNIQUE REFERENCES payment_transactions(id) ON DELETE RESTRICT`, `revoked_at timestamptz`, `revoke_reason text`, active lookup index `idx_subscriptions_active_valid`, and `chk_subscriptions_refund_revoked_at`.
- **`guard_subscription_integrity()` trigger:** Enforces `INR` currency, exact `plan_code = 'reelgatha_premium_monthly_699'`, exact `price_paise = 69900` (`₹699`), exact `provider` match between subscription and transaction (`'google_play'` / `'revenuecat'`), verified `payment_transactions` match (`transaction_type IN ('subscription_initial', 'subscription_renewal')` — blocking `'series_purchase'` ₹2 transactions), forbids inserting new rows in `'cancelled'`/`'expired'`/`'paused'`/`'refunded'` status, blocks extending `current_period_end` without a new verified transaction, validates status transitions (`refunded` finality, blocks `expired -> cancelled/paused`), and stamps `cancelled_at` / `revoked_at`.
- **`sync_subscription_refund()` trigger:** Automatically flips linked `subscriptions` rows to `status = 'refunded'`, `auto_renew = false`, and stamps `revoked_at` on `payment_transactions` `'refunded'` / `'chargeback'` updates.
- **New / updated server-only RPCs (`service_role` only, `SECURITY DEFINER`, locked `search_path`):**
  - `has_active_membership(uuid) -> boolean` (joins verified `payment_transactions` matching `provider`, `plan_code`, `INR`, `69900` paise; cancelled memberships retain access only until already-paid `current_period_end`)
  - `sync_subscription_server(...)` (blocks creating a `'cancelled'` subscription without prior verified payment history, preserves `current_period_end` on cancellation/pause, normalizes `'chargeback'` -> `'refunded'`, and validates status transitions)
  - Updated `check_episode_entitlement_server(uuid, uuid)` checking Priority `1. free_episode -> 2. active verified ₹699 membership (plan_code, provider, revoked_at & benefits_json) -> 3. active 24h ₹2 series_purchase -> 4. rewarded-ad episode_unlock -> 5. locked`
  - `expire_lapsed_entitlements_server()`
- **Auth-scoped summary RPC (`authenticated` only):** `get_my_monetization_state()` scoped strictly to `auth.uid()` (returns `NULL` for unauthenticated guests and joins verified ₹699 transactions).


---

## Additive Migration 0003 — Seasons, Video Assets, Cast, Membership Plans, Razorpay & Wallet/Rewards (`202612290003_full_ott_backend_wallet_seasons.sql`)

Extends the PostgreSQL schema without altering `0001` or `0002` history:
- **`series` additions:** `cast_info jsonb`, `trailer_url text`.
- **New tables (`16–22` in PostgreSQL):**
  - `seasons` (`series_id`, unique `(series_id, season_number)`, `publication_status`).
  - `video_assets` (stores storage metadata only: `storage_provider` `'local_fs' | 'supabase_storage' | 'cloudflare_r2' | 'cloudflare_stream' | 'external_hls'`, `object_key`, `hls_manifest_url`, `mime_type`, `file_size_bytes`, `processing_status`).
  - `episodes` adds `season_id` & `video_asset_ref` FK to `video_assets`.
  - `membership_plans` (`reelgatha_premium_monthly_699`, quarterly, annual plans in `INR`).
  - `payment_transactions` & `subscriptions` widened to support `'razorpay'` alongside `'google_play'` / `'revenuecat'`, adding `razorpay_order_id`, `razorpay_payment_id`, `razorpay_signature_verified`, `plan_id`, `razorpay_subscription_id`.
  - `wallets`, `wallet_transactions` (immutable append ledger with `balance_after >= 0` & atomic `apply_wallet_transaction_server`), `reward_claims` (`UNIQUE(user_id, reward_type, reward_date_ist)`), `user_referral_codes`, `referrals` (`referrer_user_id <> referred_user_id`).
- **Updated server RPCs (`SECURITY DEFINER`, `service_role` only):** `claim_daily_checkin_server`, `unlock_episode_with_coins_server`, `redeem_referral_code_server`, updated `handle_new_user`.


---

## Migration Ordering & SQLite/PostgreSQL Parity Note
- Static validator `supabase/scripts/validate_migration.py` verifies `0001`, `0002`, and `0003` in order across 246 static SQL, RLS, trigger, provider-drop ordering, and SQLite (`backend/src/db/schema.ts`) parity assertions.
- Note on coin unlock provenance: PostgreSQL `unlock_episode_with_coins_server` records `episode_unlocks.unlock_source = 'promo'` under its existing `CHECK` constraint, whereas the local SQLite engine records `'coin_wallet'`. Entitlement checks across both engines treat both sources cleanly as unlocked episodes.
