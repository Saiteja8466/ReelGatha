# ReelGatha REST API & Streaming Documentation

Base URL (local development): `http://localhost:4000`

All JSON endpoints live under `/api/v1`. Protected routes require header:
`Authorization: Bearer <accessToken>`

---

## 1. Health & Runtime Telemetry

- `GET /health` -> Returns `{ service, status, dbMode, storageMode, razorpayMode, ffmpegAvailable, postgres }`.

## 2. Authentication & Profile

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| `POST` | `/api/v1/auth/register` | Public | Register user (`fullName`, `email`, `password` min 8 chars, optional `phoneNumber`, `preferredLanguage`, `referralCode`). Awards +25 welcome coins (+25/+50 on valid referral). |
| `POST` | `/api/v1/auth/login` | Public | Authenticate email + password, returns `{ accessToken, refreshToken, user, wallet, membership, dailyAdQuota }`. |
| `POST` | `/api/v1/auth/refresh` | Public | Exchange valid `refreshToken` for fresh tokens. |
| `GET` | `/api/v1/auth/me` | `Bearer` | Returns current profile, wallet, referral code, membership, and daily IST ad quota. |
| `PATCH` | `/api/v1/auth/me` | `Bearer` | Updates safe profile fields (`fullName`, `phoneNumber`, `preferredLanguage`, `avatarIndex`). |
| `POST` | `/api/v1/auth/forgot-password` | Public | Initiates password recovery notice (uses Supabase SMTP when configured). |

## 3. Public Catalog, Guest Browse & Reels Feed

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| `GET` | `/api/v1/catalog/bootstrap` | Optional | Returns active genres, membership plans, featured/popular/trending/recent/recommended dramas, and user's `continueWatching`. |
| `GET` | `/api/v1/catalog/series` | Optional | Paginated drama discovery (`?genre=`, `?language=`, `?q=`, `?page=1&limit=20`). |
| `GET` | `/api/v1/catalog/series/:seriesId` | Optional | Series metadata, `castInfo`, `seasons`, paginated `episodes` with live entitlement lock status, and watchlist flag. |
| `GET` | `/api/v1/catalog/feed` | Optional | Vertical discovery feed of teaser/playable episodes across dramas. |

## 4. Protected Video Streaming & Artwork Media

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| `POST` | `/api/v1/episodes/:episodeId/playback-session` | Optional (Guest OK for Eps 1-6) | Checks entitlement (`Free -> Membership -> 24h ₹2 Pass -> Ad/Coin Unlock`). Returns `streamUrl` with 600s HMAC stream token or `403 LOGIN_REQUIRED`/`EPISODE_LOCKED`. |
| `GET` | `/api/v1/streams/play/:episodeId?token=...` | Signed Stream Token | Verifies HMAC token and serves video via HTTP `206 Partial Content` byte ranges (`Accept-Ranges: bytes`) or HLS redirect. |
| `GET` | `/api/v1/media/poster/:seriesId.svg` | Public | Dynamic obsidian/gold fallback SVG poster when no custom artwork image was uploaded. |
| `GET` | `/api/v1/media/files/:category/:filename` | Public (`posters`/`banners`/`thumbnails` only) | Serves uploaded images. Requests for `videos/` are strictly rejected with `403`. |

## 5. Watch Progress & Watchlist

- `GET /api/v1/watch/history`, `POST /api/v1/watch/progress`, `DELETE /api/v1/watch/history/:episodeId`, `DELETE /api/v1/watch/history`
- `GET /api/v1/watchlist`, `POST /api/v1/watchlist/:seriesId`, `DELETE /api/v1/watchlist/:seriesId`

## 6. Wallet, Rewards & Referrals

- `GET /api/v1/wallet/summary` -> Balance, coin unlock cost (`30`), daily IST check-in status, referral code, transaction ledger.
- `POST /api/v1/wallet/checkin` -> Claims `+15` coins once per `Asia/Kolkata` calendar day (`409 ALREADY_CHECKED_IN` on repeat).
- `POST /api/v1/wallet/unlock-episode` -> Atomically spends `30` coins to unlock one locked episode (`episode_unlocks.unlock_source = 'coin_wallet'`).
- `POST /api/v1/wallet/apply-referral` -> Applies referral code (`+50` referrer, `+25` referred; self-referral and duplicate redemptions blocked).

## 7. Monetization, Razorpay Payments & Webhooks

- `GET /api/v1/monetization/summary` -> Active membership, active 24h passes, daily IST ad quota, transactions.
- `POST /api/v1/monetization/rewarded-ad/verify` -> Verifies `adVerificationId` (unique), rejects free episodes, enforces `10/day` `Asia/Kolkata` cap, unlocks 1 episode + awards `+5` bonus coins.
- `POST /api/v1/payments/razorpay/create-order` -> Accepts `{ productType: 'series_pass' | 'membership', seriesId?, planCode? }`. Computes authoritative INR price on server (`200` paise for pass, `69900`+ paise for plans).
- `POST /api/v1/payments/razorpay/verify` -> Constant-time HMAC-SHA256 verification of `razorpay_order_id|razorpay_payment_id` against `RAZORPAY_KEY_SECRET`.
- `POST /api/v1/payments/razorpay/sandbox-complete` -> Local non-production sandbox test completion (`RAZORPAY_MODE=sandbox_local` only; disabled with `403` in production/`razorpay_live`).
- `POST /api/v1/subscriptions/cancel` -> Cancels `auto_renew` while preserving paid access strictly until `current_period_end`.
- `POST /api/v1/webhooks/razorpay` -> Verifies `x-razorpay-signature` HMAC against `rawBody` and processes idempotent `payment.captured`, `payment.failed`, `refund.created`, and `payment.refunded` events.

## 8. Admin Studio Console (`/api/v1/admin/*`, Requires `admin_users` Role)

- `GET /api/v1/admin/overview` -> Users, dramas, episodes, uploaded assets, views, verified revenue INR, refunds, subscriptions, ad unlocks, runtime status.
- `GET/POST /api/v1/admin/series`, `GET/PATCH/DELETE /api/v1/admin/series/:seriesId?confirm=true`
- `POST /api/v1/admin/series/:seriesId/poster`, `POST /api/v1/admin/series/:seriesId/banner` (Multipart form `file`)
- `POST /api/v1/admin/series/:seriesId/seasons`
- `POST /api/v1/admin/series/:seriesId/episodes`, `PATCH/DELETE /api/v1/admin/episodes/:episodeId?confirm=true`
- `POST /api/v1/admin/episodes/:episodeId/video` (Multipart MP4/WebM/MOV `file`), `POST /api/v1/admin/episodes/:episodeId/thumbnail`, `POST /api/v1/admin/episodes/:episodeId/external-video`
- `GET/POST /api/v1/admin/genres`, `GET/PATCH /api/v1/admin/plans/:planId`
- `GET/PATCH /api/v1/admin/users/:userId`
- `GET /api/v1/admin/transactions`, `POST /api/v1/admin/transactions/:txId/refund` (`refunded`/`chargeback` immediately revokes entitlements!)
- `GET /api/v1/admin/subscriptions`, `GET/PATCH /api/v1/admin/support-tickets/:ticketId`, `GET /api/v1/admin/rewards-analytics`


---

## Payment Reconciliation & Dispute Endpoints (Added Dec 2026)

| Endpoint | Method | Auth | Purpose |
| --- | --- | --- | --- |
| `/api/v1/payments/razorpay/reconcile/:transactionId` | `POST` | User Bearer | Queries Razorpay Orders/Payments API (`razorpay_test`/`razorpay_live`) or sandbox record to safely recover missed client callbacks after checkout and grant entitlements idempotently. |
| `/api/v1/admin/transactions/:txId/reconcile` | `POST` | Admin Bearer | Allows Finance/Admin operators in Admin Studio to reconcile a `pending` Razorpay order against Razorpay's server API without trusting client input. |
| `/api/v1/webhooks/razorpay` | `POST` | `x-razorpay-signature` HMAC | Now also handles `payment.dispute.created` (alongside `payment.captured`, `payment.failed`, `refund.processed`, `subscription.activated`, `subscription.charged`, `subscription.cancelled`), revoking disputed series passes or memberships immediately. |

### Production Guard
- `RAZORPAY_MODE=razorpay_live` rejects `rzp_test_*` keys at startup (`assertRazorpayLiveSecurity`) and fails closed on webhook verification unless explicit production secrets are set.
