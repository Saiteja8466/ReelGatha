# ReelGatha — Phase 2 Remaining Work & Cloud Integration Checklist

Every item below intentionally awaits external credentials, merchant setup, or dedicated cloud phases and is NOT claimed operational in Phase 2.

---

## 1. Supabase Backend & Auth (Phase 3)
- **Needed from Founder:** Create a Supabase project -> provide `SUPABASE_URL` and public `SUPABASE_ANON_KEY` (via `--dart-define`), keeping `SUPABASE_SERVICE_ROLE_KEY` strictly on server/Edge Functions.
- **Work Pending:**
  - Apply [202612290001_initial_schema.sql](file:///c:/Users/kotha/OneDrive/Desktop/ReelGatha/supabase/migrations/202612290001_initial_schema.sql) to live PostgreSQL.
  - Configure Google OAuth Client ID & Indian SMS OTP provider in Supabase Auth.
  - Replace `LocalPreviewAuthRepository` and `SampleCatalogRepository` with live `SupabaseAuthRepository` and `SupabaseCatalogRepository`.

## 2. Cloudflare Stream Video Delivery (Phase 4)
- **Needed from Founder:** Cloudflare Stream enabled + scoped API token + signing key ID/JWK private key (stored strictly in Supabase Edge Function secrets).
- **Work Pending:**
  - Upload vertical short-drama test assets and thumbnails.
  - Build `request-playback-token` Edge Function verifying entitlement before issuing short-lived signed HLS URLs.
  - Connect `video_player` + `PreviewVideoStreamRepository` -> `CloudflareVideoStreamRepository`.

## 3. Google AdMob, Google Play Billing & RevenueCat (Phase 5)
- **Needed from Founder:** AdMob account (use official test IDs first), Google Play Developer Console closed-test products (`₹2` one-time series unlock, `₹699/mo` subscription), Play Service Account JSON, and optional RevenueCat project.
- **Work Pending:**
  - AdMob Rewarded, Native, and Episode-Break ad SDK wiring + AdMob Server-Side Verification (SSV) Edge Function enforcing the `10/day Asia/Kolkata` cap.
  - Server-side Google Play `purchaseToken` verification + duplicate/refund webhooks.

## 4. Admin Dashboard & Physical Device QA (Phases 6–8)
- **Work Pending:**
  - Build `admin/` Next.js + TypeScript admin portal secured by `admin_users`.
  - Run live interactive testing on a physical Android phone (`adb devices` currently has no attached hardware/emulator).
  - Prepare release app icon, store screenshots, legal review, and signed `.aab` bundle.
