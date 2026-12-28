# ReelGatha — Implementation Roadmap (Updated Status)

Execution workflow followed: **AUDIT -> PLAN -> BACKUP -> FIX -> ENHANCE -> TEST -> VERIFY -> DOCUMENT**.

---

## Completed Sprints

### Step 1: Safety Backup & Audit Baseline (Done)
- Created Git tag `phase-1-baseline` on commit `5934b67`.
- Verified baseline `flutter pub get`, `flutter analyze`, and `flutter test` (`6/6` passing).

### Step 2: Core Bug Fixes & Platform Hardening (Done)
- Added `INTERNET`, `ACCESS_NETWORK_STATE`, and `usesCleartextTraffic="false"` to `AndroidManifest.xml`.
- Eliminated Android cold-start white flash via `#09090B` `obsidian_bg` launch resources.
- Branded Web `manifest.json` & `index.html` (`#09090B` / `#D4AF37`).
- Fixed `ReelGathaAppState` disposal lifecycle in `app.dart`.
- Added persistent `KeyValueStorage` (`shared_preferences` + `InMemoryKeyValueStorage` for tests).
- Fixed responsive `FeaturedBannerCarousel` widths, `ContinueWatchingRail` vertical spacing, `LoginScreen` wrapping, and `VideoPlayerScreen.dispose()` frame-lock scheduling.

### Step 3: Domain Logic, Service Contracts & SQL Schema (Done)
- Implemented & unit-tested `IstQuotaCalculator` (`Asia/Kolkata` midnight resets) and `EntitlementEvaluator`.
- Implemented `AuthRepository`, `VideoStreamRepository`, and `MonetizationRepository` boundaries plus `.env.example` files.
- Created deployable 15-table PostgreSQL migration `supabase/migrations/202612290001_initial_schema.sql` with RLS policies and `get_remaining_ad_unlocks_ist`.

### Step 4: All 20 Mobile OTT Screens Implemented (Done)
- Built Onboarding, Login, Registration, Vertical Video Feed, Full-screen Portrait Player, Search, Watch History, Notifications, User Profile, Membership, Purchase History, Payment Status, Settings, and Help & Support alongside Splash, Home, Categories, Watchlist, Series Details, and paginated Episode List.

### Step 5: Automated QA & Multi-Platform Builds (Done)
- Verified `flutter pub get`, `flutter analyze` (0 issues), `flutter test` (`13/13` passing), `flutter build web` (`build\web`, HTTP 200), and `flutter build apk --debug` (`app-debug.apk`).

---

## Recommended Next Phase (Requires Founder Accounts/Credentials)
- **Phase 3 (Supabase Live Backend):** Create Supabase project -> apply `supabase/migrations/202612290001_initial_schema.sql` -> pass `SUPABASE_URL` and `SUPABASE_ANON_KEY` via `--dart-define` and wire `SupabaseAuthRepository` + `SupabaseCatalogRepository`.
- **Phase 4 (Cloudflare Stream Video):** Connect Cloudflare Stream API token on Supabase Edge Functions -> upload sample vertical test clips -> swap `PreviewVideoStreamRepository` + `video_player` HLS renderer.
- **Phase 5 (Play Billing + AdMob Test Track):** Configure Google Play Console test products (`₹2` series unlock, `₹699/mo` subscription) and official AdMob Test Ad Unit IDs with SSV Edge Functions.
- **Phase 6 (Admin Dashboard):** Scaffold `admin/` Next.js + TypeScript portal backed by `admin_users` role checks.
