# ReelGatha — Supabase Migration Security & Correctness Audit

**Reviewed File:** [202612290001_initial_schema.sql](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/supabase/migrations/202612290001_initial_schema.sql)  
**Target Platform:** Supabase PostgreSQL (Not executed against any live database)

---

## 1. Vulnerabilities & Correctness Issues Found and Fixed

| ID | Severity | Issue Found | Fix Applied |
|---|---|---|---|
| **SQL-01** | **Critical** | `is_active_admin(check_user_id)` and `get_remaining_ad_unlocks_ist(target_user_id)` (`SECURITY DEFINER`) accepted arbitrary user UUIDs and remained executable by `PUBLIC`/`anon`/`authenticated`, enabling admin enumeration and reading other users' daily ad quotas. | Revoked `is_active_admin(uuid)` from `PUBLIC`, `anon`, and `authenticated` (granted strictly to `service_role`). Removed `target_user_id` from `get_remaining_ad_unlocks_ist()` so it reads strictly `auth.uid()` (returning `0` if `null`) and revoked from `PUBLIC`/`anon`. |
| **SQL-02** | **Critical** | `profiles` allowed authenticated users to modify `is_active` (re-activating suspended accounts) and `created_at` / `country_code` via REST `UPDATE`, and allowed inserting `is_active = false`. | Added column-level `GRANT UPDATE (full_name, phone_number, avatar_url, preferred_language)` + `guard_profile_privileged_fields()` trigger + RLS `is_active = true` checks + non-empty `phone_number` check. |
| **SQL-03** | **High** | No `auth.users` signup trigger existed to create `public.profiles` rows upon Email, OTP, or Google OAuth registration. | Added `handle_new_user()` (`SECURITY DEFINER`, `set search_path = pg_catalog, public`) triggered `AFTER INSERT ON auth.users` with `ON CONFLICT (id) DO NOTHING`. |
| **SQL-04** | **High** | `notifications` `UPDATE` policy allowed users to rewrite `title`, `body`, `notification_type`, and `deep_link`; `support_tickets` `INSERT` allowed pre-setting `status = 'resolved'` and `admin_reply`. | Restricted `notifications` to `GRANT UPDATE (is_read)` + `guard_notification_update()` trigger. Restricted `support_tickets` to `GRANT INSERT (user_id, category, subject, description)` + `WITH CHECK (status = 'open' AND admin_reply IS NULL)`. |
| **SQL-05** | **High** | `episodes.video_asset_id` and `payment_transactions.raw_verification_payload` / `provider_purchase_token_hash` were exposed to client `SELECT` policies. | Applied column-level `GRANT SELECT` excluding `video_asset_id` on `episodes` and excluding `raw_verification_payload` & `provider_purchase_token_hash` on `payment_transactions`. *(Note: mobile client queries must select explicit columns rather than `select('*')` on these two tables.)* |
| **SQL-06** | **Medium** | `user_watch_history` and `episode_unlocks` referenced `episodes(id)` and `series(id)` independently, allowing a mismatched `(episode_id, series_id)` pair. | Added `unique (id, series_id)` on `episodes` and composite foreign keys `(episode_id, series_id)` on both child tables. |
| **SQL-07** | **Medium** | Missing `trg_admin_users_updated_at`, missing `view_count >= 0` and `current_period_end > current_period_start` / `ends_at >= starts_at` checks, and missing `set search_path` on `set_updated_at()`. | Added missing trigger, date/non-negative `CHECK` constraints, featured/trending/watchlist/unlocks/transactions/tickets indexes, and locked `search_path = pg_catalog, public` on every function. |
| **SQL-08** | **Low** | Triggers and RLS policies were not re-run idempotent (`drop trigger if exists` / `drop policy if exists`). | Added safe `drop trigger if exists` and `drop policy if exists` guards without touching table rows. |

---

## 2. Deployment Notes
1. This migration has **not** been executed against any live Supabase project.
2. When applying via `supabase db push` or Supabase SQL Editor in Phase 3:
   - Ensure mobile Supabase queries on `episodes` and `payment_transactions` request explicit non-sensitive columns (never `select('*')`).
   - Store `SUPABASE_SERVICE_ROLE_KEY`, Cloudflare signing keys, and billing verification keys strictly in Edge Function secrets, never in `mobile/`.
