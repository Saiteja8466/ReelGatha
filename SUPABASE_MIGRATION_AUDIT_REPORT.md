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
| **SQL-09** | **Critical** | `series_purchases` originally had no `expires_at`, used `UNIQUE (user_id, series_id)` (blocking re-purchase after expiry), lacked `'expired'` status, and lacked uniqueness on `transaction_id` (risking transaction replay). | Added `expires_at TIMESTAMPTZ NOT NULL DEFAULT (now() + interval '24 hours')` with exact 24h constraint (`extract(epoch from (expires_at - purchased_at)) = 86400`), removed `UNIQUE (user_id, series_id)`, added `UNIQUE (transaction_id)`, added `'expired'` status, and added partial index `idx_series_purchases_active_access`. |
| **SQL-10** | **Critical** | Nothing in SQL forced `series_purchases` to match a `verified` `payment_transactions` row or auto-revoked series access when Google Play / RevenueCat reported a refund or chargeback. | Added `guard_series_purchase_integrity()` (`BEFORE INSERT OR UPDATE` on `series_purchases`) verifying transaction ownership, `series_purchase` type, `'verified'` status, exact 24h `expires_at`, immutable `purchased_at`, and non-reactivation of refunded/revoked passes; added `sync_series_purchase_refund()` (`AFTER UPDATE OF status` on `payment_transactions`) and `stamp_payment_transaction_verified_at()` (`payment_transactions.verified_at`). |
| **SQL-11** | **Critical** | Client access needed assurance that rewarded-ad unlocks and the 10-per-day IST quota can only be mutated server-side, and that playback entitlement & series purchase RPCs validate series existence, `INR` currency, exact series price (`series_price_paise`), expiry, and refunds before granting access. | Locked `episode_unlocks` and `daily_ad_limits` (`SELECT` own only; zero client writes), required non-empty unique `ad_verification_id` for `'rewarded_ad'` unlocks, updated `grant_series_purchase_server(uuid, uuid, uuid)` and `guard_series_purchase_integrity()` (`INSERT`) to explicitly verify series existence, `currency = 'INR'`, and `amount_paise = series.series_price_paise` before insert, and added `service_role`-only RPCs: `has_active_series_purchase(uuid, uuid)`, `grant_series_purchase_server(uuid, uuid, uuid)`, `grant_rewarded_ad_unlock_server(uuid, uuid, uuid, text)`, and `check_episode_entitlement_server(uuid, uuid)` (`SECURITY DEFINER`, locked `search_path`, revoked from `PUBLIC`/`anon`/`authenticated`). |
| **SQL-12** | **Medium** | `episodes` public `SELECT` RLS policy did not verify parent `series` publication status, risking exposure of episode rows under draft/archived series; `payment_transactions` and `subscriptions` lacked 3-letter ISO currency / non-negative `amount_paise` checks. | Tightened `episodes` RLS policy with parent `series` `publication_status = 'published'` and `release_date` check, plus `amount_paise >= 0`, `currency ~ '^[A-Z]{3}$'`, and `series_id ON DELETE RESTRICT`. |

---

## 2. All 15 Tables Verified

1. `profiles` — Auth-triggered provisioning (`handle_new_user`), column-level update grants, `is_active` guard trigger, own-row RLS.
2. `genres` — Public read active genres only; `service_role` writes only.
3. `series` — Public read published & released only; `service_role` writes only.
4. `episodes` — Public column-restricted metadata read (`video_asset_id` hidden) requiring published episode + published parent series; `service_role` writes only.
5. `user_watch_history` — Own-row RLS with composite FK `(episode_id, series_id)`.
6. `user_watchlist` — Own-row RLS.
7. `episode_unlocks` — Own-row `SELECT` only; `service_role` / `grant_rewarded_ad_unlock_server` writes only; unique non-empty `ad_verification_id` required for `'rewarded_ad'`.
8. `series_purchases` — Own-row `SELECT` only; 24-hour exact `expires_at` (`purchased_at + interval '24 hours'`), `UNIQUE (transaction_id)`, refund/revocation guards, `service_role` writes only.
9. `daily_ad_limits` — Own-row `SELECT` only; `Asia/Kolkata` daily cap `<= 10`; `service_role` / `grant_rewarded_ad_unlock_server` writes only.
10. `subscriptions` — Own-row `SELECT` only; `service_role` writes only.
11. `payment_transactions` — Own-row column-restricted `SELECT` (`provider_purchase_token_hash` and `raw_verification_payload` hidden); `verified_at` stamp + refund sync trigger; `service_role` writes only.
12. `advertisements` — Public read active schedule window only; `service_role` writes only.
13. `notifications` — Own-row `SELECT`; column-restricted `UPDATE (is_read)` + guard trigger.
14. `support_tickets` — Own-row `SELECT`; restricted `INSERT (user_id, category, subject, description)` enforcing `status = 'open'` and `admin_reply IS NULL`.
15. `admin_users` — Zero client grants or policies; `is_active_admin(uuid)` executable solely by `service_role`.

---

## 3. Deployment Notes
1. This migration has **not** been executed against any live Supabase project. Local PostgreSQL tools (`supabase`, `psql`, `docker`) are not installed in this environment, so runtime execution against a real PostgreSQL engine must still occur during Supabase project setup (`supabase db push` or SQL Editor).
2. Mobile Supabase client queries on `episodes` and `payment_transactions` must always request explicit safe columns rather than `select('*')`.
3. Never place `SUPABASE_SERVICE_ROLE_KEY`, AdMob SSV secrets, Cloudflare Stream signing keys, or Google Play / RevenueCat server credentials inside `mobile/`. Store them strictly in Supabase Edge Function secrets.


---

## 4. Additive Migration Review (`202612290002_monetization_membership_hardening.sql`)

To preserve `202612290001_initial_schema.sql` untouched while closing recurring membership lifecycle gaps discovered during Final Monetization review, [202612290002_monetization_membership_hardening.sql](file:///C:/Users/kotha/Desktop/ReelGatha/supabase/migrations/202612290002_monetization_membership_hardening.sql) adds:

| ID | Focus | Summary of Schema / RPC Addition |
|---|---|---|
| **SQL-13** | **₹699 Membership Isolation** | `subscriptions.latest_transaction_id` + `guard_subscription_integrity()` enforce exact `plan_code = 'reelgatha_premium_monthly_699'`, `69900` paise `INR`, exact provider match (`subscription.provider = tx.provider`), and reject `'series_purchase'` (₹2) transactions across trigger and RPCs. |
| **SQL-14** | **Transitions, Cancel & Refund Sync** | `sync_subscription_server(...)` and `guard_subscription_integrity()` reject creating `'cancelled'` memberships without prior verified payment history, keep cancelled access strictly capped at the already-paid `current_period_end`, validate status transitions (`refunded` terminal, reactivation/extension requires new verified tx), normalize `'chargeback'` -> `'refunded'`, and cascade transaction refunds via `sync_subscription_refund()`. |
| **SQL-15** | **Updated Entitlement Priority & Client Snapshot** | `has_active_membership(uuid)`, `check_episode_entitlement_server(uuid, uuid)`, and caller-only `get_my_monetization_state()` join verified `payment_transactions` (`provider`, `69900` `INR`, `status = 'verified'`), inspect `revoked_at` and `benefits_json`, and enforce Priority `free_episode -> subscription -> series_purchase_24h -> episode_unlock -> locked`. |
