# ReelGatha — Phase 2 Test & Visual QA Report

**Date:** 2026-12-29  
**Toolchain:** Flutter `3.50.4` (`stable`), Dart `3.14.4`, Temurin JDK `17.0.21.1+2`, Android SDK `36.0.0` (with Platform 35 & CMake `3.22.1`)

---

## 1. Static Analysis & Dependencies
- `flutter pub get`: Resolved `shared_preferences: ^2.5.6` cleanly with zero dependency conflicts.
- `flutter analyze`: **`No issues found! (ran in 3.5s)`** — 0 errors, 0 warnings, 0 lints.

---

## 2. Automated Unit, Widget & Multi-Viewport Tests (`flutter test`)
Executed after final code edit: **`00:05 +19: All tests passed!`** (**19 / 19 passed**, 0 skipped):
- **Unit & Persistence Tests (`catalog_repository_test.dart` — 7 tests):** 10 genres, 32–40 episodes with Ep 1–6 free, 15-item pagination slicing, watchlist/likes/follows/genre filter, multi-language EN/TE/HI search, Watch History single-item removal & privacy opt-out, full `KeyValueStorage` round-trip hydration.
- **Monetization & IST Rules (`entitlement_evaluator_test.dart` — 4 tests):** Exact `18:29:59 UTC` vs `18:30:00 UTC` (`00:00:00 Asia/Kolkata`) quota rollover, non-accumulation across days, Ep 1–6 free, Ep 7+ unlocked by Ad / ₹2 Series / Membership.
- **End-to-End Widget Flows (`widget_test.dart` — 4 tests):** Splash -> 4-slide Onboarding -> Home; Series Details -> Paginated Episode List -> VideoPlayerScreen -> Ep 7 Locked Gate -> Full 38-episode scroll pagination; Login -> Forgot Password -> OTP -> VerticalFeedScreen Follow/Like; Search suggestions -> Watch History remove -> Notifications filter/mark-read -> Edit Profile -> Membership -> Purchase History -> Settings -> Privacy Policy -> Support Ticket submission.
- **Responsive Multi-Viewport Suite (`responsive_layouts_test.dart` — 4 tests):** Tested `OnboardingScreen`, `LoginScreen`, `HomeScreen`, `VerticalFeedScreen`, `SearchScreen`, `ProfileScreen`, `MembershipScreen`, and `SettingsScreen` (both initial & scrolled states) at:
  - Small Android (`320x568`) — **PASS (0 overflows)**
  - Standard Android (`390x844`) — **PASS (0 overflows)**
  - Large Android (`430x932`) — **PASS (0 overflows)**
  - Tablet (`820x1180`) — **PASS (0 overflows)**

---

## 3. Platform Builds & Live Browser Visual Inspection
- **Web Build:** `flutter build web --no-tree-shake-icons` succeeded (`√ Built build\web` in 58.7s; `main.dart.js` = `3,037,018` bytes). *(Note: `--no-tree-shake-icons` was used because Windows Application Control blocked `font-subset.exe` on `C:\src\flutter\bin\cache\artifacts\engine\windows-x64\font-subset.exe`.)*
- **Android Debug APK:** `flutter build apk --debug` succeeded (`√ Built build\app\outputs\flutter-apk\app-debug.apk` in 67.0s; `163,606,292` bytes). *(Note: `mobile\build\app` / `mobile\build\web` folders were cleared prior to rebuilds due to OneDrive desktop sync directory locks.)*
- **Live Chrome Visual Inspection:** Verified at `http://127.0.0.1:8789` (`1280x800` and `390x844` across two passes). Pass 1 caught a Back-button/badge overlap on `SeriesDetailsScreen`, left gap in desktop `FeaturedBannerCarousel`, wide full-bleed desktop forms, and dim preview banner text; Pass 2 confirmed all 4 visual issues fixed cleanly.
- **Observed Minor Non-Blocking Note:** On `ProfileScreen` at desktop `1280x800`, the AppBar title (`My Profile`) and trailing edit icon remain full-viewport-width while the body content column centers cleanly at `780px`.
