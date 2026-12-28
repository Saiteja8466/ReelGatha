# ReelGatha — Complete Technical Audit Report

**Audit Baseline Commit:** `5934b67` (tag: `phase-1-baseline`)  
**Audited & Hardened Release:** Phase 2 Complete OTT Client + Backend Schema Foundation  
**Flutter / Dart Toolchain:** Flutter `3.50.4` (`stable`), Dart `3.14.4`, Android SDK `36.0.0` (with Platform 35 & CMake 3.22.1), Temurin JDK `17.0.21.1`

---

## 1. Executive Summary
A full audit of the Phase 1 codebase (`mobile/android/`, `mobile/web/`, `mobile/lib/`, `mobile/test/`, and root architecture docs) identified **11 concrete defects/gaps** across Android release configuration, launch theming, Web PWA metadata, state lifecycle/persistence, responsive layouts, backend migrations, and missing OTT screens. All code, config, lifecycle, layout, domain, and SQL schema gaps have now been resolved and verified.

---

## 2. Audit Findings & Resolution Status

| ID | Domain | Finding | Resolution Status |
|---|---|---|---|
| **AUD-01** | Android Release | `INTERNET` & `ACCESS_NETWORK_STATE` missing in `main/AndroidManifest.xml`; missing explicit `usesCleartextTraffic="false"`. | **Fixed** in [AndroidManifest.xml](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/android/app/src/main/AndroidManifest.xml) |
| **AUD-02** | Android Startup | White flash on Android light-mode cold start (`Theme.Light.NoTitleBar` + `@android:color/white`). | **Fixed** with `#09090B` `obsidian_bg` in [colors.xml](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/android/app/src/main/res/values/colors.xml), [styles.xml](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/android/app/src/main/res/values/styles.xml), and launch drawables |
| **AUD-03** | Web / PWA | Default Flutter blue `#0175C2` manifest colors and unstyled white `<body>`. | **Fixed** in [manifest.json](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/web/manifest.json) and [index.html](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/web/index.html) |
| **AUD-04** | Memory Lifecycle | `ReelGathaApp` did not dispose internally created `ReelGathaAppState` (`ChangeNotifier`). | **Fixed** via `_ownsAppState` disposal guard in [app.dart](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/lib/app/app.dart) |
| **AUD-05** | Persistence | Watchlist, language, onboarding, history, and preferences lost on app restart. | **Fixed** with `shared_preferences` via [key_value_storage.dart](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/lib/core/storage/key_value_storage.dart) and `hydrate()` in [catalog_repository.dart](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/lib/data/repositories/catalog_repository.dart) |
| **AUD-06** | Watch Progress | Static Continue Watching list never updated from actual episode viewing. | **Fixed** via `recordWatchProgress` synced cleanly from [video_player_screen.dart](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/lib/features/player/video_player_screen.dart) |
| **AUD-07** | Responsive UI | Wide-screen banner stretch on desktop/web; no quick Clear Filter banner on Home. | **Fixed** with responsive `viewportFraction` in [featured_banner_carousel.dart](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/lib/features/home/widgets/featured_banner_carousel.dart) and Clear Filter button in [home_screen.dart](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/lib/features/home/home_screen.dart) |
| **AUD-08** | Details / List UX | Missing loading/error handling on `SeriesDetailsScreen`; `EpisodeListScreen` did not auto-fetch pages past page 1 when `highlightEpisodeNumber > 15`. | **Fixed** in [series_details_screen.dart](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/lib/features/series/series_details_screen.dart) and [episode_list_screen.dart](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/lib/features/episodes/episode_list_screen.dart) |
| **AUD-09** | Feed Lifecycle | Potential background waste when Vertical Feed is hidden in `IndexedStack`. | **Fixed** with `isActiveTab` awareness in [vertical_feed_screen.dart](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/lib/features/feed/vertical_feed_screen.dart) |
| **AUD-10** | Database | Schema only documented; no deployable PostgreSQL/Supabase migration or RLS policies. | **Fixed** in [202612290001_initial_schema.sql](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/supabase/migrations/202612290001_initial_schema.sql) |
| **AUD-11** | Monetization | No unit-tested domain evaluator for IST midnight resets and episode unlock hierarchy. | **Fixed** in [entitlement_evaluator.dart](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/lib/domain/monetization/entitlement_evaluator.dart) |
| **AUD-12** | Build Environment | OneDrive desktop sync occasionally locks `mobile/build/*` during Windows resource merges (`AccessDeniedException`). | **Documented** workaround (clearing locked `build/` subfolder or pausing OneDrive / cloning outside OneDrive for daily dev) |

---

## 3. Security Posture Audit
- **Credentials:** Zero secrets or private keys in repository; `.env.example` templates added for [mobile/.env.example](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/mobile/.env.example) and [supabase/.env.example](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/supabase/.env.example).
- **Network Security:** `android:usesCleartextTraffic="false"` set explicitly in `AndroidManifest.xml`.
- **Database Isolation:** All 15 tables enable Row Level Security (`RLS`). `admin_users` has zero client policies; `payment_transactions`, `episode_unlocks`, `series_purchases`, `daily_ad_limits`, and `subscriptions` disallow direct client mutations.
- **Anti-Fraud Honesty:** No fake payment grants, no fake ad revenue, and no fake remote HLS streams. All cloud boundaries clearly display preview-mode disclosures until Phase 3–5 credentials are supplied.
