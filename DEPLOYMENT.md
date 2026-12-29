# ReelGatha Free-Tier & Production Deployment Guide

This guide covers deploying the full ReelGatha OTT stack (`backend/`, `admin/`, `mobile/`, `supabase/`) using free developer tiers and upgrading safely as viewership grows.

---

## Architecture & Component Map

1. **Database (`supabase/migrations/202612290001..0003`):**
   - Local development: Zero-setup SQLite (`backend/data/reelgatha.db` via Node built-in `node:sqlite`) mirrors all core tables automatically.
   - Cloud database: **Supabase Free** (`500 MB` PostgreSQL, `1 GB` file storage, `5 GB + 5 GB` monthly egress). Note: Free-tier projects pause after 7 days of zero requests.
2. **Backend REST, Billing & Streaming (`backend/`):**
   - Node.js + TypeScript Express API (`backend/src/server.ts`).
   - Free-tier hosting: **Render Free Web Service** (via [`render.yaml`](render.yaml)) or Railway.
3. **Admin Studio Dashboard (`admin/`):**
   - Next.js 15 + TypeScript + Tailwind App Router (`admin/`).
   - Free-tier hosting: **Vercel Hobby** (free custom domain + automatic HTTPS).
4. **Media / Video Storage (`VIDEO_HOSTING_AND_LIMITS.md`):**
   - Local dev: `STORAGE_MODE=local_fs` (`backend/storage/`).
   - Recommended Free Object Storage: **Cloudflare R2** (`10 GB` free storage, `0` egress fees) or Supabase Storage (`50 MB` max file limit on Free tier).
5. **Mobile Application (`mobile/`):**
   - Flutter Material 3 Android & Web client (`C:\Users\kotha\Desktop\ReelGatha\mobile`).

---

## Step 1 — Push Repository to GitHub (Safe Secret Hygiene)

```powershell
git status
# Verify ZERO .env files, private keystores, or SQLite DB files are tracked:
git ls-files | Select-String '\.env$|\.db$'
```
Create a GitHub repository and push `main`:
```powershell
git remote add origin https://github.com/<your-org>/reelgatha.git
git push -u origin main
```

---

## Step 2 — Apply SQL Migrations on Supabase (PostgreSQL)

In your Supabase Dashboard -> SQL Editor, run in exact order:
1. `supabase/migrations/202612290001_initial_schema.sql`
2. `supabase/migrations/202612290002_monetization_membership_hardening.sql`
3. `supabase/migrations/202612290003_full_ott_backend_wallet_seasons.sql`

Validation script before applying:
```powershell
python supabase/scripts/validate_migration.py
```

---

## Step 3 — Configure Razorpay (India Test -> Live)

1. Sign up on **Razorpay Dashboard (India)** and generate Test API Keys (`rzp_test_...`).
2. Never place `RAZORPAY_KEY_SECRET` or `RAZORPAY_WEBHOOK_SECRET` inside Flutter (`mobile/`) or Next.js `NEXT_PUBLIC_*` env vars. Keep them strictly in `backend/.env` / Render environment secrets.
3. Configure your Webhook URL in Razorpay Dashboard -> Webhooks:
   - Endpoint: `https://<your-backend-domain>/api/v1/webhooks/razorpay`
   - Events: `payment.captured`, `payment.failed`, `refund.created`, `payment.refunded`, `payment.dispute.created`
4. Keep `RAZORPAY_MODE=sandbox_local` for local offline QA without keys, switch to `RAZORPAY_MODE=razorpay_test` for Razorpay test sandbox orders, and enable `RAZORPAY_MODE=razorpay_live` only after KYC/merchant activation and checkout tests pass.

---

## Step 4 — Deploy Backend (`backend/`) on Render Free Tier

1. Connect your GitHub repo on Render and choose the included `render.yaml` Blueprint.
2. Fill secret env vars:
   - `JWT_SECRET` & `STREAM_SIGNING_SECRET` (generate 32+ random characters)
   - `PUBLIC_BASE_URL` (e.g. `https://reelgatha-backend.onrender.com`)
   - `CORS_ORIGINS` (include your Vercel Admin domain, e.g. `https://studio.yourdomain.com`)
   - `ADMIN_BOOTSTRAP_EMAIL` & `ADMIN_BOOTSTRAP_PASSWORD` (rotate password after initial login!)
   - `RAZORPAY_MODE`, `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`

---

## Step 5 — Deploy Next.js Admin Console (`admin/`) on Vercel

1. Import repository in Vercel with **Root Directory = `admin`**.
2. Set Environment Variable:
   - `NEXT_PUBLIC_API_URL=https://reelgatha-backend.onrender.com`
3. Deploy and sign in using your bootstrap Admin credentials.

---

## Step 6 — Build Flutter Mobile App (`mobile/`)

Point Flutter to your deployed backend:
```powershell
cd mobile
flutter build apk --release --dart-define=API_BASE_URL=https://reelgatha-backend.onrender.com
flutter build web --dart-define=API_BASE_URL=https://reelgatha-backend.onrender.com
```
See `VIDEO_HOSTING_AND_LIMITS.md` before uploading full production episodes.


---

## Verified Local Build Notes (Android OneDrive Workaround & Migrations)

### Applying Database Migrations In Order (Manual Deployment)
Execute inside your Supabase SQL Editor or CLI cleanly in strict numerical order (never modify `0001`–`0003`):
1. `supabase/migrations/202612290001_initial_schema.sql`
2. `supabase/migrations/202612290002_monetization_membership_hardening.sql`
3. `supabase/migrations/202612290003_full_ott_backend_wallet_seasons.sql`

Verify before deployment locally with:
```bash
python supabase/scripts/validate_migration.py
```

### Android APK Build on OneDrive-Synced Windows Machines
If the repository resides under a Windows OneDrive Files On-Demand folder (`ReparsePoint` tag `0x9000201a`), Gradle fails with `not a regular file`. Use the repeatable staging build script outside OneDrive:
```powershell
powershell -ExecutionPolicy Bypass -File "mobile\scripts\build_android_apk.ps1"
```
This mirrors `mobile/` into `%LOCALAPPDATA%\rg_apk`, excludes accidental `* - Copy*` files, clears reparse attributes, runs `flutter build apk --debug --no-tree-shake-icons`, copies `app-debug.apk` back to `mobile/build/app/outputs/flutter-apk/app-debug.apk`, and removes temporary staging files.

### Flutter Web Build Note (Windows Smart App Control)
On Windows hosts with Smart App Control blocking `font-subset.exe`, pass `--no-tree-shake-icons`:
```powershell
flutter build web --no-tree-shake-icons --dart-define=API_BASE_URL=http://localhost:4000
```
