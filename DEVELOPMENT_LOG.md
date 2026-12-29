# ReelGatha — Development Log

## Entry 001 — Phase 1: Project Foundation & Initial UI Complete
**Date:** 2026-12-29  

### What Was Completed
1. Inspected `c:\Users\kotha\OneDrive\Desktop\ReelGatha` (initially empty) and audited installed tools.
2. Installed and configured missing mobile toolchain (with founder approval):
   - Flutter SDK `3.50.4` (`stable`) & Dart `3.14.4` in `C:\src\flutter`
   - Eclipse Temurin Java JDK `17.0.21.1+2` in `C:\src\jdk-17`
   - Android SDK Command-Line Tools `19.0`, `platform-tools`, `platforms;android-36`, `build-tools;36.0.0`, `ndk;28.2.13676358`, and accepted Android SDK licenses
   - Registered `JAVA_HOME`, `ANDROID_HOME`, and User `PATH` entries
3. Created foundational documentation and Git repository:
   - `.gitignore`
   - `PROJECT_ROADMAP.md`
   - `ARCHITECTURE.md`
   - `DATABASE_SCHEMA.md` (all 15 PostgreSQL tables + RLS + IST quota rules)
   - `SETUP_GUIDE.md`
   - `DEVELOPMENT_LOG.md`
4. Generated Flutter application in `mobile/` (`com.reelgatha.reelgatha`, platforms: `android`, `web`) with Material 3 dark obsidian/charcoal/gold theme (`package:material_ui/material_ui.dart` for Flutter 3.50+ zero-deprecation compliance).
5. Implemented Phase 1 UI & Domain Architecture:
   - Custom geometric `ReelGathaLogoMark` & `ReelGathaWordmark` (`CustomPainter`, original branding)
   - Procedural `DramaPosterArtwork` with automatic responsive badge hiding on narrow thumbnails
   - `CinematicLoader`, `CinematicEmptyState`, `CinematicErrorState`
   - `SplashScreen` (`ReelGatha` + `"Every Reel Has a Story."`)
   - `MainShellScreen` with `HomeScreen`, `Categories` (10 genres), `Watchlist` (live bookmark state), and `Profile` preview (English/Telugu/Hindi switcher)
   - `HomeScreen` featuring Hero Banner Carousel, Continue Watching rail, 10 Categories filter strip, Popular Dramas, Trending Series (ranked), Recently Added, Recommended Dramas, and clearly labeled `SPONSORED • SAMPLE PLACEMENT` card
   - `SeriesDetailsScreen` with synopsis, language/free-episode chips, watchlist toggle, transparent `Access & Pricing Guide` (`Ep 1–6 Free`, `Watch Ad 10/day IST`, `₹2 one-time`, `₹699/mo optional`), and first-6 preview
   - `EpisodeListScreen` with **true pagination & lazy loading (15 episodes per page)** across 32–40 sample episodes per series, free episode preview sheet, and transparent Phase 5 unlock options sheet (zero fake payments or fake ad rewards)

### Bugs Caught & Fixed During Testing
1. Widget tests caught horizontal `RenderFlex` overflow inside `DramaPosterArtwork` when rendered inside compact (`<110px`) Continue Watching / Episode mini-thumbnails — fixed with `LayoutBuilder` responsive badge rendering and `Flexible` ellipsis.
2. Widget tests caught vertical `RenderFlex` overflow inside bottom sheets (`showUnlockOptionsSheet`) on `600px`-tall viewports — fixed by wrapping modal bottom sheets in `SingleChildScrollView`.

### Verification Results (After Final Code Edit)
- `flutter doctor`: Green checkmarks for Flutter `3.50.4`, Android toolchain (`Android SDK 36.0.0`), and Chrome.
- `flutter analyze`: `No issues found!`
- `flutter test`: All **6 tests passed** (4 unit tests in `catalog_repository_test.dart`, 2 widget/navigation tests in `widget_test.dart`).
- `flutter build web`: `√ Built build\web` (Wasm dry run also succeeded) and verified HTTP 200 serving `index.html` and `main.dart.js`.
- `flutter build apk --debug`: `√ Built build\app\outputs\flutter-apk\app-debug.apk`.

## Entry 002 — Autonomous Audit, Self-Repair, Full 20-Screen Expansion & Backend Schema
**Date:** 2026-12-29  

### What Was Done
1. **Safety Checkpoint:** Created Git tag `phase-1-baseline` on commit `5934b67`.
2. **Full Technical Audit:** Audited Android, Web, Flutter state lifecycle, UI responsiveness, persistence, domain monetization rules, and security posture (`COMPLETE_AUDIT_REPORT.md` & `FEATURE_GAP_ANALYSIS.md`).
3. **Bug Fixes (`BUG_FIX_LOG.md`):**
   - Added `INTERNET`, `ACCESS_NETWORK_STATE`, and `usesCleartextTraffic="false"` to `AndroidManifest.xml`.
   - Fixed Android cold-start white flash (`#09090B` `obsidian_bg` theme/drawable resources).
   - Updated Web PWA `manifest.json` & `index.html` branding and dark load color.
   - Added `dispose()` ownership guard for `ReelGathaAppState` in `app.dart`.
   - Fixed `VideoPlayerScreen.dispose()` frame-lock `notifyListeners()` crash using post-frame callback.
   - Fixed horizontal `LoginScreen` overflow (`Wrap`) and vertical `ContinueWatchingRail` overflow (`162px` height).
   - Added responsive `FeaturedBannerCarousel` width fractions and `SeriesDetailsScreen` loading/error states.
4. **Persistence & Domain Engine:**
   - Added `shared_preferences: ^2.5.6` wrapped behind `KeyValueStorage` (`SharedPreferencesStorage` + `InMemoryKeyValueStorage`) persisting language, onboarding status, watchlist, watch history, playback settings, read notifications, preview user profile, and support tickets.
   - Built pure-Dart `IstQuotaCalculator` (`Asia/Kolkata` midnight resets) & `EntitlementEvaluator`.
   - Added `AuthRepository`, `VideoStreamRepository`, and `MonetizationRepository` contracts plus `.env.example` files.
5. **All 20 Mobile OTT Screens Completed (Local/Contract Ready):**
   - Added `OnboardingScreen`, `LoginScreen`, `RegisterScreen`, `VerticalFeedScreen`, `VideoPlayerScreen`, `SearchScreen`, `WatchHistoryScreen`, `NotificationsScreen`, `ProfileScreen`, `MembershipScreen`, `PurchaseHistoryScreen`, `PaymentStatusScreen`, `SettingsScreen`, and `HelpSupportScreen`.
   - Upgraded `MainShellScreen` to 5 tabs (`Home`, `Reels`, `Categories`, `Watchlist`, `Profile`) and integrated live watch progress syncing across Home, Details, Episode List, History, and Player.
6. **Supabase SQL Schema Foundation:**
   - Created `supabase/migrations/202612290001_initial_schema.sql` covering all 15 PostgreSQL tables, indexes, triggers, 10 seeded genres, `get_remaining_ad_unlocks_ist`, and strict Row Level Security policies.

### Verification Results
- `flutter analyze`: `No issues found!`
- `flutter test`: **13 / 13 tests passed** (`catalog_repository_test.dart`, `entitlement_evaluator_test.dart`, `widget_test.dart`).
- `flutter build web`: `√ Built build\web` (HTTP 200 verified).
- `flutter build apk --debug`: `√ Built build\app\outputs\flutter-apk\app-debug.apk` (`163,563,848` bytes).

## Entry 003 — Phase 2 Complete UI Polish, Multi-Viewport Verification & Visual QA
**Date:** 2026-12-29  

### What Was Completed
1. Created safe checkpoint tag `phase-2-start-checkpoint` on `8526124`.
2. Added remaining Phase 2 sub-features & screens:
   - Upgraded `OnboardingScreen` to 4 steps including **Interest & Favourite Genres selection** (feeding personalized Home recommendations).
   - Added `ForgotPasswordScreen`, `OtpVerificationScreen`, and Google Sign-In UI preview on `LoginScreen`/`RegisterScreen`.
   - Upgraded `VerticalFeedScreen` with creator handle + **Follow/Following**, **Like** counter, **Share** bottom sheet, and `48x48` accessible touch targets.
   - Added explicit stream loading (`CinematicLoader`) & error recovery (`CinematicErrorState`) to `VideoPlayerScreen`.
   - Upgraded `SearchScreen` with quick search suggestions and Trending Now shelf when idle; added single-item removal to `WatchHistoryScreen`; added category filter chips and membership/promo alerts to `NotificationsScreen`.
   - Added `EditProfileScreen` (display name, phone, avatar accent), Favourite Genres chips on `ProfileScreen`, plan comparison + cancellation UI on `MembershipScreen`, `LegalDocumentScreen` (Terms & Conditions + Privacy Policy), AMOLED pure-black theme toggle, Notification & Privacy settings, Contact Support info (`support@reelgatha.in`), and Sign Out confirmation dialogs.
3. Performed multi-viewport automated testing (`320x568`, `390x844`, `430x932`, `820x1180`) and live Chrome visual inspection at `1280x800` & `390x844`:
   - Fixed phone-width overflows on `ReelGathaWordmark`, `HomeScreen` AppBar, `FeaturedBannerCarousel`, `VerticalFeedScreen`, and `SettingsScreen`.
   - Fixed desktop visual issues caught in live browser inspection: eliminated Back button vs badge overlap on `SeriesDetailsScreen`, fixed asymmetric left whitespace in desktop `FeaturedBannerCarousel`, added `ResponsiveCenter` constraints on wide screens, and improved preview banner text contrast.
4. Generated Phase 2 documentation (`PHASE_2_IMPLEMENTATION_REPORT.md`, `PHASE_2_TEST_REPORT.md`, `PHASE_2_REMAINING_WORK.md`) and updated `PROJECT_ROADMAP.md`.

### Final Verification Results
- `flutter pub get`: Clean dependency resolution (`shared_preferences: ^2.5.6`).
- `flutter analyze`: `No issues found! (ran in 3.5s)`
- `flutter test`: **19 / 19 tests passed** (`catalog_repository_test.dart`, `entitlement_evaluator_test.dart`, `widget_test.dart`, `responsive_layouts_test.dart`).
- `flutter build web --no-tree-shake-icons`: `√ Built build\web` (`main.dart.js` = `3,037,018` bytes; visually verified in Chrome).
- `flutter build apk --debug`: `√ Built build\app\outputs\flutter-apk\app-debug.apk` (`163,606,292` bytes).

## Entry 004 — Supabase Migration Security & Correctness Audit
**Date:** 2026-12-29  

### What Was Done
1. Audited [supabase/migrations/202612290001_initial_schema.sql](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/supabase/migrations/202612290001_initial_schema.sql) across all 15 tables, constraints, indexes, triggers, `SECURITY DEFINER` functions, and RLS policies (zero live SQL executed, zero Flutter files modified).
2. Fixed 8 security & correctness issues (`SQL-01` through `SQL-08`) documented in [SUPABASE_MIGRATION_AUDIT_REPORT.md](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/SUPABASE_MIGRATION_AUDIT_REPORT.md):
   - Locked `is_active_admin(uuid)` strictly to `service_role` and removed user-supplied parameter from `get_remaining_ad_unlocks_ist()` (enforcing `auth.uid()` only).
   - Hardened `profiles` against self-modifying `is_active`, `id`, `created_at`, or `country_code` via column-level `GRANT UPDATE`, `guard_profile_privileged_fields()` trigger, and RLS `is_active = true` checks.
   - Added automatic `on_auth_user_created` -> `public.handle_new_user()` profile provisioning trigger on `auth.users`.
   - Restricted `notifications` updates strictly to `is_read` (column privilege + `guard_notification_update()` trigger) and `support_tickets` inserts strictly to `status = 'open' and admin_reply is null`.
   - Hid `episodes.video_asset_id`, `payment_transactions.raw_verification_payload`, and `payment_transactions.provider_purchase_token_hash` from `anon`/`authenticated` `SELECT` grants.
   - Added composite `(episode_id, series_id)` foreign keys on `user_watch_history` and `episode_unlocks`, `trg_admin_users_updated_at`, date/count `CHECK` constraints, and additional query indexes.
3. Validated SQL structure, balanced parentheses/dollar-quotes, topological FK ordering, RLS/REVOKE coverage across all 15 tables, and 3 `SECURITY DEFINER` functions via local Python static analyzer.


---

## Entry 005 — Phase 3 Database Finalization (24h Series Pass Model & Server-Side Verification RPCs)

**What changed:**
- Updated `supabase/migrations/202612290001_initial_schema.sql`:
  - Added `expires_at TIMESTAMPTZ NOT NULL DEFAULT (now() + interval '24 hours')` and exact 24-hour check constraint (`expires_at > purchased_at AND extract(epoch FROM (expires_at - purchased_at)) = 86400`) on `series_purchases`.
  - Replaced `UNIQUE (user_id, series_id)` with `UNIQUE (transaction_id)` (`ON DELETE RESTRICT`), added `'expired'` status, added partial active-access index `idx_series_purchases_active_access`, and added `idx_series_purchases_user_purchased`.
  - Added `guard_series_purchase_integrity()` trigger enforcing verified payment transaction linkage, exact 24-hour expiry, immutable `purchased_at`, and non-reactivation of refunded/revoked rows.
  - Added `stamp_payment_transaction_verified_at()` and `sync_series_purchase_refund()` triggers on `payment_transactions` so refunds/chargebacks automatically flip linked `series_purchases` rows to `'refunded'` with `revoked_at`.
  - Added `CHECK (unlock_source <> 'rewarded_ad' OR (ad_verification_id IS NOT NULL AND length(btrim(ad_verification_id)) > 0))` on `episode_unlocks`.
  - Hardened `episodes` public RLS policy to require the parent `series` to also be `'published'` and released, and added non-negative/ISO-currency checks on `payment_transactions` and `subscriptions`.
  - Added four `SECURITY DEFINER` (`service_role` only, locked `search_path`) server RPCs: `has_active_series_purchase`, `grant_series_purchase_server`, `grant_rewarded_ad_unlock_server`, and `check_episode_entitlement_server`.
- Updated `DATABASE_SCHEMA.md`, `SUPABASE_MIGRATION_AUDIT_REPORT.md`, and `supabase/scripts/validate_migration.py`.

**Verification status:**
- Verified SQL syntax heuristics, table/FK ordering, constraints, triggers, RLS isolation, and server-only RPC grants via `python supabase/scripts/validate_migration.py`. Not executed against a live PostgreSQL / Supabase database (no local `supabase`/`psql`/`docker` binary installed).


---

## Entry 006 — Series Purchase Price, Currency & Series Existence Hardening

**What changed:**
- Updated `grant_series_purchase_server(uuid, uuid, uuid)` and `guard_series_purchase_integrity()` (`INSERT`) in `supabase/migrations/202612290001_initial_schema.sql` to explicitly verify before inserting a `series_purchases` row:
  1. Requested `p_series_id` exists in `public.series`.
  2. `payment_transactions.currency = 'INR'`.
  3. `payment_transactions.amount_paise = series.series_price_paise`.
- Extended `supabase/scripts/validate_migration.py` to assert all three checks exist and execute strictly prior to `INSERT INTO public.series_purchases`.


---

## Entry 007 — Guest Mode Implementation & Automated Verification

**What changed:**
- Added session-scoped `enterGuestMode()` and `isGuest` / `isAuthenticated` / `isGuestSession` state in `mobile/lib/data/repositories/catalog_repository.dart`, keeping account watchlist and watch history inaccessible and unpopulated for guests without creating any fake auth session.
- Updated `EntitlementEvaluator.evaluate` (`mobile/lib/domain/monetization/entitlement_evaluator.dart`) and `VideoStreamRepository.resolvePlayback` (`mobile/lib/data/repositories/service_contracts.dart`) so guests can access verified free episodes (1–6) without login while non-free/locked playback fails closed (`StateError`) without bypassing server-side checks.
- Created reusable `showGuestAuthPrompt()` and `GuestRestrictedPlaceholder` in `mobile/lib/core/widgets/guest_auth_prompt.dart` offering `Login`, `Create Account`, and `Continue Browsing` actions with feature-specific explanations.
- Added prominent **Watch as Guest** actions in `mobile/lib/features/onboarding/onboarding_screen.dart` while keeping existing Login, Registration, Forgot Password, and OTP screens intact (including return-value propagation for nested `popOnSuccess` flows).
- Enforced Guest restrictions across `home_screen.dart`, `main_shell_screen.dart`, `series_details_screen.dart`, `episode_list_screen.dart`, `unlock_options_sheet.dart`, `video_player_screen.dart`, `vertical_feed_screen.dart`, `watch_history_screen.dart`, `membership_screen.dart`, `purchase_history_screen.dart`, `profile_screen.dart`, `edit_profile_screen.dart`, and `settings_screen.dart`.
- Added unit, widget, and multi-viewport responsive tests across `guest_mode_test.dart`, `entitlement_evaluator_test.dart`, `catalog_repository_test.dart`, `responsive_layouts_test.dart`, and `widget_test.dart`.

**Verification status:**
- `flutter analyze` inside `mobile/`: `No issues found!`.
- `flutter test` inside `mobile/`: **25/25 tests passed** across all 5 test suites.
- No live Supabase SQL or cloud streaming endpoints executed.


---

## Entry 008 — Final Monetization System & Additive Subscription Migration

**What changed:**
- Added non-breaking additive migration `supabase/migrations/202612290002_monetization_membership_hardening.sql` (preserving `202612290001_initial_schema.sql` untouched) closing recurring membership verification, renewal/cancellation/expiry/refund/chargeback cascade, ₹2 vs ₹699 isolation, updated entitlement priority (`check_episode_entitlement_server`), and auth-scoped `get_my_monetization_state()`.
- Added typed monetization domain models (`SeriesPassModel`, `MembershipSubscriptionModel`, `DailyAdQuotaState`), time-bound entitlement priority (`Free -> Active ₹699 Membership -> Active 24h ₹2 Pass -> Rewarded-Ad Unlock -> Locked`), fail-closed Play Billing & AdMob SSV verification contracts, and `ReelGathaAppState` server-verified monetization guards.
- Updated `MembershipScreen`, `MonetizationInfoCard`, `EpisodeTile`, `SeriesDetailsScreen`, `EpisodeListScreen`, `UnlockOptionsSheet`, `PaymentStatusScreen`, `HomeScreen` (ad-free hiding for members), `HelpSupportScreen`, and notification promo copy cleanly.
- Updated static SQL validator (`supabase/scripts/validate_migration.py`), `DATABASE_SCHEMA.md`, `SUPABASE_MIGRATION_AUDIT_REPORT.md`, and added `mobile/test/monetization_system_test.dart`.


---

## Entry 009 — Migration 0002 Subscription State-Machine & Provider Hardening

**What changed:**
- Hardened `supabase/migrations/202612290002_monetization_membership_hardening.sql` (`guard_subscription_integrity`, `sync_subscription_server`, `has_active_membership`, `check_episode_entitlement_server`, `get_my_monetization_state`):
  - Blocked creating a `'cancelled'` (or `'expired'` / `'paused'` / `'refunded'`) subscription without an existing verified subscription & verified `payment_transactions` row.
  - Locked cancelled/expired/paused transitions to the already-paid `current_period_end` (`cancelled` retains access only until paid `current_period_end`; cannot extend without a new verified renewal transaction).
  - Enforced exact `plan_code = 'reelgatha_premium_monthly_699'`, `69900` paise (`₹699`), `INR` currency, and `subscription.provider = payment_transactions.provider`.
  - Validated legal subscription status transitions and rejected `series_purchase` (₹2) transactions across trigger, sync RPC, and entitlement checks.
- Extended `supabase/scripts/validate_migration.py`, `DATABASE_SCHEMA.md`, and `SUPABASE_MIGRATION_AUDIT_REPORT.md`. `supabase/migrations/202612290001_initial_schema.sql` remains unmodified.


---

## Entry 010 — End-to-End OTT Platform (`backend/`, `admin/`, `mobile/`, Migration `0003`, Razorpay & Video Streaming)

**What changed:**
- **Database (`supabase/migrations/202612290003_full_ott_backend_wallet_seasons.sql` + `supabase/scripts/validate_migration.py`):** Added `seasons`, `video_assets`, `membership_plans`, Razorpay columns/provider support, `wallets`, `wallet_transactions`, `reward_claims`, `user_referral_codes`, `referrals`, and server wallet/checkin/referral RPCs. Validated with 223+ static checks.
- **Node/TypeScript Backend (`backend/`):** Built Express OTT API server with zero-setup `node:sqlite` + optional `pg` Postgres health check, JWT auth + RBAC, Admin drama/season/episode/poster/banner/thumbnail/MP4 upload endpoints, HMAC-signed HTTP `206 Partial Content` streaming (blocking direct video URL bypasses with `403`), Wallet/Daily IST Check-in/Coin Unlock/Referral system, IST 10/day rewarded-ad verification, and Razorpay INR order creation + HMAC signature & webhook verification + cancellation + admin refunds. Verified with end-to-end HTTP integration tests (`npm test`: 5/5 passed).
- **Next.js Admin Console (`admin/`):** Built Obsidian & Gold App Router Studio Console wired to live backend (`OverviewTab`, `DramasTab` with live upload progress & video preview modal, `UsersTab`, `MonetizationTab`, `OperationsTab`). Verified `tsc --noEmit` & production `next build` succeed cleanly.
- **Flutter App Connected End-to-End (`mobile/`):** Added `BackendApiClient`, `LiveReelGathaAppState`, `BackendCatalogRepository`, `BackendVideoStreamRepository`, `WalletRewardsScreen`, `RazorpayCheckoutSheet`, `VideoPlayerController` integration in `VideoPlayerScreen`, cast/seasons credits in `SeriesDetailsScreen`, live inline Auth error banners, Referral Code field in `RegisterScreen`, and `backend_integration_test.dart`.
- **Deployment & Docs:** Added `README.md`, `DEPLOYMENT.md`, `API_DOCUMENTATION.md`, `VIDEO_HOSTING_AND_LIMITS.md`, `render.yaml`, `.env.example`, updated `.gitignore`.


---

## Entry 011 — Production Hardening, Cloudflare R2 S3 Adapter, Razorpay Reconciliation, Android APK Build, UI/UX Polish & Live E2E Verification
- **Backend (`backend/`)**:
  - Implemented real S3-compatible **Cloudflare R2 Storage Adapter** (`backend/src/services/r2StorageAdapter.ts`) with `@aws-sdk/client-s3` & `@aws-sdk/s3-request-presigner`, configuration validation (`validateR2Config`), buffered upload, HTTP `206` byte-range streaming (`getObjectStream`), presigned URLs, object cleanup on drama/episode deletion, and fixed `loadConfig({ cloudflareR2 })` override handling in `env.ts`.
  - Added **Razorpay reconciliation & dispute handling**: `POST /api/v1/payments/razorpay/reconcile/:transactionId`, `POST /api/v1/admin/transactions/:txId/reconcile`, `payment.dispute.created` webhook immediate revocation, and `assertRazorpayLiveSecurity()` live-mode fail-closed checks.
  - Added `backend/tests/r2_razorpay_reconcile.test.ts` (3 tests verifying R2 CRUD + HTTP 206 streaming via mocked S3 client, R2 config guard, Razorpay test-mode remote order/reconcile recovery, and dispute chargeback revocation).
- **Database Verification (`supabase/`)**:
  - Audited migration ordering (`0001` -> `0002` -> `0003`), provider-constraint replacement ordering, and 22-table SQLite/PostgreSQL schema parity; expanded `supabase/scripts/validate_migration.py` to 246 static checks.
- **Admin Studio (`admin/`)**:
  - Added Drama editing modal, Season creation & episode season-filter pills, episode `releaseDate` scheduling, target season dropdown when creating episodes, and a `Reconcile` action for `pending` Razorpay orders in `MonetizationUsersTab`.
- **Flutter UI/UX Redesign (`mobile/`)**:
  - Applied an Obsidian (`#09090B`) + Champagne Gold (`#EBD089`/`#F5C451`) cinema design system (`cinema_ui.dart`, `app_colors.dart`, `app_theme.dart`, `drama_poster_art.dart`) across Home, Featured Banner Carousel, Trending Poster Rail (fixing rank badge top-left placement after visual QA), Continue Watching Rail, Categories, Vertical Reels Feed, Series Details (`Cast & Credits` cards + Seasons card), Episode List, Unlock Options Sheet, Search, Watch History, Notifications, Onboarding, Auth Recovery, Edit Profile, Razorpay Checkout Sheet, Membership, Wallet & Rewards (10-slot IST daily ad quota meter), and Payment Status — while preserving Guest Mode, monetization rules, and existing test accessibility.
- **Android Debug APK Build Fix (`mobile/scripts/build_android_apk.ps1`)**:
  - Isolated OneDrive `ReparsePoint` (`0x9000201a`) blocker (`launch_background.xml: not a regular file`) and Windows MAX_PATH deletion error; built and verified `mobile/build/app/outputs/flutter-apk/app-debug.apk` in `%LOCALAPPDATA%\rg_apk`.
- **Live End-to-End Browser Verification**:
  - Started local live backend (`:4000`), Admin Studio (`:3000`), and Flutter Web (`:8080`).
  - Verified full **Admin Journey** (`admin@reelgatha.local`): login -> create drama `Nizam Velvet Vault` -> upload PNG poster -> create Season 2 -> create Ep 1 (`free`) & Ep 2 (`standard`) -> upload `sample_episode.mp4` -> publish -> HTTP 206 signed stream preview.
  - Verified full **User Journey** in redesigned Flutter Web UI: Splash -> Onboarding -> `Watch as Guest` -> Home catalog including live `Nizam Velvet Vault` -> Series Details -> Ep 1 video player (`206`) & locked gate prompt -> Register viewer account -> Daily IST check-in (`+15 Coins`) -> Razorpay Sandbox ₹699 Membership checkout (`ACTIVE`).
