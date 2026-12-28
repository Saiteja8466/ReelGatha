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

## Phase 1: Project Foundation (Current Phase)
**Goal:** Inspect environment, establish clean architecture, initialize Git, configure Flutter app and dark cinematic theme, and render initial core screens cleanly.

- [x] Inspect workspace and installed development tools
- [x] Create `PROJECT_ROADMAP.md`, `ARCHITECTURE.md`, `DATABASE_SCHEMA.md`, `SETUP_GUIDE.md`, and `DEVELOPMENT_LOG.md`
- [x] Initialize Git repository with safe `.gitignore`
- [ ] Install/verify Flutter SDK (and Android toolchain for Android builds)
- [ ] Create Flutter application in `mobile/` with Material 3 dark charcoal + gold cinematic theme
- [ ] Build initial Phase 1 UI set:
  - Splash Screen (`ReelGatha` branding + tagline)
  - Home Screen (Featured banner, Continue Watching, Popular, Recently Added, Trending, Recommended, Categories strip, Sponsored placement slot)
  - Series Details Screen
  - Episode List Screen (30–40 episodes with pagination/lazy loading and clear Free vs Ad/Purchase lock badges)
- [ ] Add sample drama series and locally rendered/bundled placeholder posters (no copyrighted assets)
- [ ] Run static analysis, widget tests, and launch app to verify zero compilation errors

---

## Phase 2: Complete Mobile UI & Navigation (20 Screens)
**Goal:** Build the remaining mobile screens with smooth transitions, responsive Android-first layout, loading animations, empty states, error states, and English/Telugu/Hindi localization scaffolding.

- [ ] Onboarding & Language Selection (English initial, Telugu/Hindi architecture ready)
- [ ] Login & Registration UI (with clear form validation)
- [ ] Vertical Video Feed (Instagram Reels-style swipeable preview feed)
- [ ] Full-screen Video Player UI (portrait controls, play/pause, progress bar, episode switcher)
- [ ] Search & Categories Screens (Romance, Mafia, Thriller, Fantasy, Horror, Comedy, Family, Mystery, Action, Drama)
- [ ] My Watchlist & Watch History Screens
- [ ] Notifications, User Profile, Settings, Help & Support Screens
- [ ] Membership Page (₹699/mo transparent disclosure), Purchase History, Payment Status Screens

---

## Phase 3: Backend & Database (Supabase + PostgreSQL)
**Goal:** Replace sample data with real cloud persistence and strict Row Level Security (RLS).

- [ ] Create SQL migrations for all 15 PostgreSQL tables (`profiles`, `series`, `episodes`, `genres`, `user_watch_history`, `user_watchlist`, `episode_unlocks`, `series_purchases`, `daily_ad_limits`, `subscriptions`, `payment_transactions`, `advertisements`, `notifications`, `support_tickets`, `admin_users`)
- [ ] Configure Supabase Auth (Email/OTP/Google Sign-In as configured)
- [ ] Enforce Row Level Security so users only access their own private purchase, watch, and unlock data
- [ ] Build paginated Series & Episode APIs (lazy-loading batches, never loading all 40 episodes at once)
- [ ] Implement Watch History & Watchlist sync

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
