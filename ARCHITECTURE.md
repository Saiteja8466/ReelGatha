# ReelGatha — System Architecture

**App Name:** ReelGatha  
**Tagline:** Every Reel Has a Story.

---

## 1. Plain-English Overview (How Everything Connects)

ReelGatha has **four main building blocks**, each doing one job well:

1. **Mobile App (`mobile/` — Flutter + Dart):** What viewers install on their Android phones. It displays posters, plays vertical short-drama episodes, and asks the backend before unlocking paid or ad-gated episodes.
2. **Backend & Database (`supabase/` — Supabase + PostgreSQL):** The "source of truth." It stores user accounts, drama metadata, watch history, purchase receipts, and daily ad limits. It enforces strict security rules so nobody can cheat payments or view another user's private history.
3. **Video Streaming Engine (Cloudflare Stream):** Stores and delivers video files. Video files are large, so we never put them inside PostgreSQL. Cloudflare converts each uploaded video into multiple quality levels (e.g., 360p, 720p, 1080p) so playback stays smooth on both slow 4G and fast Wi-Fi.
4. **Admin Dashboard (`admin/` — Next.js + TypeScript):** A private website for the ReelGatha team to upload episodes, publish series, configure ads/memberships, handle support tickets, and monitor revenue.

---

## 2. Repository Structure (Monorepo)

```text
ReelGatha/
├── mobile/                     # Flutter Android-first mobile application
│   ├── lib/
│   │   ├── app/                # App root, theme, router, localization
│   │   ├── core/               # Reusable constants, widgets, formatters, error handling
│   │   ├── data/               # Models, repositories (sample data -> Supabase later)
│   │   └── features/           # Feature modules (splash, home, series, episodes, player, etc.)
│   ├── assets/                 # App logo, bundled vector/illustrations, sample posters
│   └── test/                   # Unit and widget tests
├── admin/                      # Next.js + TypeScript Admin Dashboard (Phase 6)
├── supabase/                   # PostgreSQL SQL migrations, RLS policies, Edge Functions (Phase 3/5)
├── PROJECT_ROADMAP.md          # Phased execution plan
├── ARCHITECTURE.md             # This document
├── DATABASE_SCHEMA.md          # 15-table PostgreSQL schema & security specification
├── SETUP_GUIDE.md              # Step-by-step environment & credential setup
└── DEVELOPMENT_LOG.md          # Chronological build & verification log
```

---

## 3. Mobile Application Architecture (`mobile/`)

### Tech Choices
- **Flutter + Material 3:** Single codebase with Android-first polish, smooth 60fps animations, and dark cinematic styling.
- **State Management:** Clean, lightweight reactive architecture (`ChangeNotifier` / `ValueNotifier` initially in Phase 1 with zero heavy magic, evolving cleanly to `Riverpod` or `Provider` once async backend/payment streams are wired in Phase 3+).
- **Navigation:** Declarative routing (`go_router` or strongly-typed Navigator routes) supporting deep links to specific series and episodes (important for push notifications and promo banners).
- **Localization Architecture (English -> Telugu & Hindi ready):**
  - UI copy isolated into localized string resources (`AppStrings` / ARB files) rather than hardcoded across screens.
  - Database `series` and `episodes` support primary language tags (`en`, `te`, `hi`) and localized metadata fields so users can filter or switch UI language cleanly later.

### Visual Design System (Dark Cinematic Theme)
- **Primary Background:** Deep Obsidian Black (`#09090B`)
- **Surface / Cards:** Rich Charcoal (`#141418`, `#1C1C22`)
- **Primary Accent:** Royal Cinema Gold (`#D4AF37` / `#F5C451`)
- **Secondary Accent:** Warm Amber (`#E09F3E`) for badges & progress bars
- **Text Hierarchy:** Crisp Off-White (`#F7F7F9`) primary, Muted Silver (`#A1A1AA`) secondary
- **Typography:** Clean modern sans-serif headings with strong visual contrast on 2:3 vertical drama posters and 9:16 vertical video cards.

### Pagination & Lazy Loading Strategy
Each series contains **30–40+ episodes**. To protect mobile memory and data usage:
- Episode lists load in **pages of 15 episodes** (`offset` / `limit` or cursor by `episode_number`).
- Video thumbnails use cached, sized image requests (`memCacheWidth` / `cacheWidth`).
- The video player initializes **only the active episode** (plus optional metadata/manifest pre-warm for `episode + 1`), never downloading all episodes at once.

---

## 4. Video Streaming & Playback Security

```text
User taps Episode #8
        │
        ▼
[Mobile App] ──► [Backend Edge Function: request-playback-token]
                        │
                        ├── Is episode_number <= 6 (free)? ──► Yes ─┐
                        ├── Has active subscription? ────────► Yes ─┤
                        ├── Has series_purchases record? ────► Yes ─┼─► Generate short-lived
                        ├── Has episode_unlocks record? ─────► Yes ─┘   Cloudflare signed token
                        └── Otherwise ───────────────────────► Return LOCKED + unlock options
```

- **Why this matters:** Even if someone inspects network traffic on their phone, they never receive a permanent video URL for locked episodes. Playback URLs expire quickly and require a valid entitlement row in PostgreSQL.

---

## 5. Monetization & Rewarded Ad Architecture

All entitlement rules live on the **backend** and are mirrored (for UI display only) on the client:

1. **Free Tier (Episodes 1–6):** Every published series gives episodes `1..6` free (`is_free = true` or `episode_number <= 6`, configurable per series).
2. **Rewarded Ads (AdMob):**
   - Triggered only when the user explicitly taps **"Watch Ad to Unlock"**.
   - **Never unlock on ad start.** We use AdMob **Server-Side Verification (SSV)** callback + an authenticated claim endpoint so the server verifies the ad completion token.
   - **Daily Limit:** Maximum **10 unlocks/day** per user, tracked in `daily_ad_limits` keyed by `(user_id, quota_date_ist)` where `quota_date_ist = (now() AT TIME ZONE 'Asia/Kolkata')::date`.
   - **Permanence:** Once unlocked in `episode_unlocks`, that episode remains unlocked forever for that user. Failed ads never increment `daily_ad_limits`.
3. **One-Time Series Purchase (Intro Price: ₹2):**
   - Google Play Billing non-consumable / managed one-time product mapped to `series_id`.
   - Backend verifies the Google Play `purchaseToken` using Google Play Developer API before inserting into `series_purchases` and `payment_transactions`.
   - Idempotent (`UNIQUE (provider, provider_transaction_id)`) so duplicate callbacks never double-charge or corrupt entitlements.
4. **Optional Premium Membership (₹699/month):**
   - Separate explicit flow with clear renewal date, monthly INR price, and cancellation guide.
   - Managed via Google Play Billing + RevenueCat (optional entitlement layer) with webhook verification into `subscriptions` and `payment_transactions`.
   - Handles cancellations, grace periods, and refunds/chargebacks automatically.

---

## 6. Security Principles

1. **Zero Hardcoded Secrets:** API keys, service role keys, Cloudflare API tokens, and billing secrets reside strictly in backend environment variables (`.env` locally, encrypted secrets in cloud hosting). Mobile clients only receive public anon keys / publishable IDs.
2. **Row Level Security (RLS):** Enabled on every PostgreSQL table. Normal users can only read/write their own rows (`auth.uid() = user_id`) and read published content. Admin tables (`admin_users`) deny all normal user access.
3. **Rate Limiting & Anti-Abuse:** Edge functions validate user JWTs, enforce per-user cooldowns on ad unlock claims, and reject replayed transaction tokens.
4. **Never Trust Client-Side Success:** Neither an AdMob client `onUserEarnedReward` callback nor a Play Billing client `PurchaseStatus.purchased` event grants permanent access without backend confirmation.
