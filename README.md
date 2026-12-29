# ReelGatha — Vertical Short-Drama OTT Platform

**Tagline:** *Every Reel Has a Story.*

ReelGatha is a full-stack Indian short-drama OTT streaming platform engineered for Android, Web, Admin Studio Operations, Razorpay INR Payments, and PostgreSQL / Supabase Cloud.

## Project Modules

- [`mobile/`](mobile): **Flutter Material 3 App** (Obsidian `#09090B`, Charcoal `#18181F`, Cinema Gold `#F5C451`). Includes Guest Mode, multi-language UI (`English`, `Telugu`, `Hindi`), Onboarding, Auth (Login/Register/Referral/Forgot Password/OTP UI), Reels Discovery Feed, Drama Details (Cast & Seasons), Paginated Episodes (`30–40+`), Portrait Video Player (`video_player` adaptive HTTP Range/HLS), Wallet & Coins & Daily IST Check-in & Referrals, Razorpay Checkout & Membership disclosures, Watch History, Watchlist, Notifications, Settings & Support.
- [`backend/`](backend): **Node.js + Express + TypeScript REST & Video Streaming Server**. Uses zero-setup built-in `node:sqlite` locally (mirroring the full Supabase PostgreSQL schema) with `pg` support for PostgreSQL, JWT auth + RBAC, Wallet/Coins/Referral atomic ledger, IST Midnight Rewarded Ad Quota (`10/day`), Razorpay INR order creation + HMAC-SHA256 payment & webhook verification + cancellation/refund/chargeback revocation, and HMAC-token-protected HTTP `206 Partial Content` video range streaming.
- [`admin/`](admin): **Next.js 15 + TypeScript + Tailwind Admin Studio**. Manage Dramas, Cast, Posters, Banners, Seasons, Episodes, Multipart MP4/WebM & HLS Video Uploads with inline Video Preview, Users & Wallets, Categories, Membership Plans, Razorpay Transactions & Refunds, Subscriptions, Support Tickets, and Analytics KPIs.
- [`supabase/`](supabase): **PostgreSQL Migrations (`0001`, `0002`, `0003`) & Static SQL Security Validator** (`19` tables + RLS + server RPCs).

---

## Local End-to-End Quickstart

### 1. Start the Backend API Server (`http://localhost:4000`)

```powershell
cd backend
cp .env.example .env
# Edit backend/.env and set ADMIN_BOOTSTRAP_EMAIL & ADMIN_BOOTSTRAP_PASSWORD
npm install
npm run build
npm test
npm run dev
```

### 2. Start the Admin Studio Dashboard (`http://localhost:3000`)

```powershell
cd admin
cp .env.example .env.local
npm install
npm run build
npm run dev
```
Open `http://localhost:3000`, sign in with the admin credentials set in `backend/.env`, create a drama, upload a poster and episode MP4 videos, and publish!

### 3. Run the Flutter Mobile / Web App

```powershell
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:4000
# For Android Emulator (automatically routes to 10.0.2.2:4000):
flutter run
```

---

## Business Rules & Entitlement Priority

Every episode access decision is verified authoritatively on the server in strict priority order:
1. **Free Episodes:** First 6 episodes (`access_rule = 'free'` or `episode_number <= 6`, non-`premium_only`) are free for both **Guests** and registered users.
2. **Active Membership (₹699/mo or Quarterly/Annual plans):** Unlocks all eligible episodes ad-free; cancelled subscriptions keep access only until `current_period_end`.
3. **₹2 24-Hour Series Pass:** One-time INR purchase unlocking one selected drama for 24 hours; never activates recurring membership.
4. **Unlocked Episode:** Permanent unlock via Server-Verified **Rewarded Ad** (`10/day` `Asia/Kolkata` cap) or **30 ReelGatha Wallet Coins**.
5. **Locked:** Prompts Guest sign-in or unlock options sheet.

---

## Documentation Index

- [`ARCHITECTURE.md`](ARCHITECTURE.md)
- [`DATABASE_SCHEMA.md`](DATABASE_SCHEMA.md)
- [`API_DOCUMENTATION.md`](API_DOCUMENTATION.md)
- [`VIDEO_HOSTING_AND_LIMITS.md`](VIDEO_HOSTING_AND_LIMITS.md)
- [`DEPLOYMENT.md`](DEPLOYMENT.md)
- [`DEVELOPMENT_LOG.md`](DEVELOPMENT_LOG.md)
