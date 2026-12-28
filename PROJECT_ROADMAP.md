# ReelGatha — Project Roadmap

**Tagline:** Every Reel Has a Story.  
**Initial Market:** India (Currency: `INR ₹`, Primary UI: `English`, Multi-language architecture: `English`, `Telugu`, `Hindi`)

---

## How to Read This Roadmap (For the Founder)

Think of building **ReelGatha** like constructing a movie studio and theatre app step by step:
1. First we lay the **foundation** (blueprints, folders, tools, dark cinematic theme).
2. Next we build the **screens people see** using safe sample drama data so you can click through the app early.
3. Then we connect the **brain and memory** (Supabase database & user accounts).
4. Next we connect **real video streaming** (Cloudflare Stream).
5. Then we add **monetization** (free episodes, rewarded ads, ₹2 series unlocks, optional ₹699/month membership — always verified securely on the server).
6. Then we build the **Admin Dashboard** so your team can upload series, manage episodes, and view revenue.
7. Finally we run **thorough testing** and prepare for the **Google Play Store launch**.

We never skip verification: every phase ends with commands, tests, and real error checks.

---

## Phase 1: Project Foundation (Completed)
**Goal:** Inspect environment, establish clean architecture, initialize Git, configure Flutter app and dark cinematic theme, and render initial core screens cleanly.

- [x] Inspect workspace and installed development tools
- [x] Create `PROJECT_ROADMAP.md`, `ARCHITECTURE.md`, `DATABASE_SCHEMA.md`, `SETUP_GUIDE.md`, and `DEVELOPMENT_LOG.md`
- [x] Initialize Git repository with safe `.gitignore`
- [x] Install/verify Flutter SDK, Java JDK 17, and Android SDK toolchain
- [x] Create Flutter application in `mobile/` with Material 3 dark charcoal + gold cinematic theme
- [x] Build initial Phase 1 UI set:
  - Splash Screen (`ReelGatha` branding + tagline)
  - Home Screen (Featured banner, Continue Watching, Popular, Recently Added, Trending, Recommended, Categories strip, Sponsored placement slot)
  - Series Details Screen
  - Episode List Screen (30–40 episodes with pagination/lazy loading and clear Free vs Ad/Purchase lock badges)
- [x] Add sample drama series and original procedural poster artwork (no copyrighted assets)
- [x] Run static analysis, widget tests, and build Web + Android debug APK cleanly

---

## Phase 2: Complete Mobile UI & Navigation (20 Screens — Completed in Local/Contract Mode)
**Goal:** Build all remaining mobile screens with smooth transitions, responsive Android-first layout, loading animations, empty states, error states, and English/Telugu/Hindi localization scaffolding.

- [x] Onboarding & Language + Interest Selection (4-step walkthrough, English initial, Telugu/Hindi ready)
- [x] Login, Registration, Forgot Password, OTP Verification, and Google Sign-In UI (with form validation & Supabase `AuthRepository` boundary)
- [x] Vertical Video Feed (Instagram Reels-style swipeable feed with like, bookmark, share, creator follow, engagement counts)
- [x] Full-screen Video Player UI (portrait controls, play/pause, seek bar, quality/speed, auto-play next, episode switcher, loading/error states, locked gate, Cloudflare Stream boundary)
- [x] Search (suggestions, recent searches, trending, title/genre/language filters) & Categories Grid
- [x] My Watchlist & Watch History Screens (persisted locally with individual remove & clear confirmation)
- [x] Notifications (episode, membership & promo alerts, filters, read/unread state), User Profile + Edit Profile, Settings (language, AMOLED theme, notifications, privacy, legal docs), Help & Support
- [x] Membership Page (₹699/mo & ₹2 series comparison + renewal/cancellation disclosures), Purchase History, Payment Status Screens
- [x] Responsive multi-viewport tests (`320x568`, `390x844`, `430x932`, `820x1180`) + Web & Android APK builds

---

## Phase 3: Backend & Database (Supabase + PostgreSQL — SQL Migration Ready; Cloud Keys Pending)
**Goal:** Replace sample data with real cloud persistence and strict Row Level Security (RLS).

- [x] Create SQL migrations for all 15 PostgreSQL tables (`supabase/migrations/202612290001_initial_schema.sql`)
- [ ] Connect live Supabase project & configure Auth (Email/OTP/Google Sign-In)
- [ ] Verify Row Level Security in live Supabase environment
- [ ] Wire paginated Series & Episode APIs (`SupabaseCatalogRepository`)
- [ ] Sync Watch History & Watchlist to cloud profiles

---

## Phase 4: Scalable Video Streaming (Cloudflare Stream)
**Goal:** Stream vertical short-drama videos smoothly even on fluctuating Indian mobile networks.

- [ ] Configure Cloudflare Stream integration via backend Edge Functions (API tokens stay strictly server-side)
- [ ] Adaptive bitrate streaming (HLS) with automatic quality adjustment
- [ ] Short-lived signed playback URLs verified against user episode entitlement
- [ ] Thumbnail generation and resume-watching timestamp sync
- [ ] Playback error recovery & network-aware preloading of only the next episode

---

## Phase 5: Monetization & Rewarded Ads (Test Mode First)
**Goal:** Implement the complete revenue engine safely using test IDs and backend verification.

- [ ] **Free Access Rule:** First 6 episodes of every series are unlocked for all users
- [ ] **Rewarded Ad Unlocking (Google AdMob):**
  - Explicit opt-in ("Watch Ad to Unlock")
  - Server-Side Verification (SSV) + idempotency key to prevent duplicate rewards
  - Max 10 unlocks/day per user, resetting at midnight `Asia/Kolkata` (IST)
  - Failed ads never consume daily quota; unlocked episodes stay unlocked permanently
  - Native, feed, and episode-break ad placements (disabled for ad-free active members)
- [ ] **Series Purchase (₹2 Intro Price):**
  - Google Play Billing one-time in-app product (`consumable = false` / non-consumable entitlement)
  - Backend receipt verification + duplicate transaction protection
  - Clear disclosure (one-time purchase, never auto-enrolls in subscription)
- [ ] **Optional Premium Membership (₹699/month):**
  - Google Play Billing subscription + RevenueCat entitlement sync + backend webhook verification
  - Transparent renewal date, price disclosure, and cancellation instructions
  - Configurable benefits (ad-free viewing, premium series/episodes, exclusives)
  - Refund & chargeback revocation handling

---

## Phase 6: Secure Admin Dashboard (Next.js + TypeScript)
**Goal:** Build `admin/` web portal protected by strict `admin_users` role verification.

- [ ] Admin authentication & server-side RBAC check
- [ ] Overview analytics (Total users, DAU, MAU, series/episode counts, views, ad completions, purchases, active subscriptions, gross revenue, refunds)
- [ ] Series & Episode CRUD (including 30–40+ episode management, publish/unpublish, scheduled releases)
- [ ] Direct Cloudflare Stream video & thumbnail upload workflow
- [ ] Payment, Subscription, Advertisement, and Support Ticket management

---

## Phase 7: Automated Testing & Security Verification
**Goal:** Verify reliability, security, and edge cases before touching production credentials.

- [ ] Flutter unit tests (monetization rules, IST midnight quota reset, pagination logic)
- [ ] Flutter widget & integration tests (all 20 screens, navigation, error/empty states)
- [ ] PostgreSQL RLS policy & privilege-escalation tests (verify normal users cannot read `admin_users` or other users' transactions)
- [ ] Google Play Billing test-track sandbox & refund tests
- [ ] AdMob test-ID rewarded verification & duplicate-claim prevention tests
- [ ] Video playback & weak-network buffering tests

---

## Phase 8: Release Preparation (Founder Approval Required)
**Goal:** Prepare compliant store assets and signed release builds (never publish without explicit founder approval).

- [ ] Production app icon & splash screen assets
- [ ] Play Store screenshots, feature graphic, and localized store listing
- [ ] Privacy Policy, Terms & Conditions, and Google Play Data Safety declarations
- [ ] Signed Android App Bundle (`.aab`) build and final QA checklist
