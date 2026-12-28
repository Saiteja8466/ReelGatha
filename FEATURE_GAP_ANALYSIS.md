# ReelGatha — OTT Feature Gap Analysis

Updated comparison of the ReelGatha codebase against the 20-screen specification and modern Indian short-drama OTT platforms.

---

## Mobile Screen Coverage Matrix (All 20 Required Screens)

| # | Required Screen | Current Status | Implementation Notes |
|---|---|---|---|
| 1 | Splash Screen | **Implemented** | Animated gold emblem + tagline; dark Android cold start; routes to Onboarding or Shell |
| 2 | Onboarding | **Implemented (Local Persisted)** | 3-slide vertical cinema walkthrough + EN/TE/HI picker (`OnboardingScreen`) |
| 3 | Login | **Implemented (Preview Contract)** | Email/password validation, guest option, Supabase `AuthRepository` boundary (`LoginScreen`) |
| 4 | Registration | **Implemented (Preview Contract)** | Name, email, +91 optional phone, password validation (`RegisterScreen`) |
| 5 | Home Screen | **Implemented** | Featured carousel, live Continue Watching, 10 Categories, Popular, Sponsored slot, Trending, Recently Added, Recommended, Search & Notifications shortcuts |
| 6 | Vertical Video Feed | **Implemented (Preview Stage)** | Swipeable 9:16 vertical `PageView` teaser feed with Watchlist, Episodes, Details & Full Player actions (`VerticalFeedScreen`) |
| 7 | Series Details | **Implemented** | Banner/poster, ratings/views, Resume/Watch CTA, Watchlist snackbar, Pricing Guide, loading/error states (`SeriesDetailsScreen`) |
| 8 | Episode List | **Implemented** | True 15-item lazy pagination across 32–40 episodes per series + auto-load highlight + locked gate (`EpisodeListScreen`) |
| 9 | Full-screen Video Player | **Implemented (Preview Stage)** | Portrait 9:16 controls, play/pause, seek slider, ±10s skip, Quality (`Auto–360p`), Speed (`0.75x–2.0x`), Auto-Next countdown, Episode switcher, Resume Watch sync (`VideoPlayerScreen`) |
| 10 | Search | **Implemented** | Live multi-language search (EN/TE/HI), Genre filter, Audio language filter, Sort modes, Recent searches (`SearchScreen`) |
| 11 | Categories | **Implemented** | Responsive grid for all 10 required genres with live series counts (`MainShellScreen`) |
| 12 | My Watchlist | **Implemented (Persisted)** | Persists across restarts via `shared_preferences` (`MainShellScreen`) |
| 13 | Watch History | **Implemented (Persisted)** | Updates live from player progress, resume playback, clear confirmation (`WatchHistoryScreen`) |
| 14 | Notifications | **Implemented (Persisted Read State)** | Unread badge counter, mark-read, mark-all-read, deep links to Series Details (`NotificationsScreen`) |
| 15 | User Profile | **Implemented** | Complete account hub linking Auth, History, Watchlist, Notifications, Membership, Purchases, Payment Status, Settings, Support (`ProfileScreen`) |
| 16 | Membership Page | **Implemented (Phase 5 Ready)** | Transparent `₹699/month` optional plan, configurable benefits, cancellation disclosures (`MembershipScreen`) |
| 17 | Purchase History | **Implemented (Phase 5 Ready)** | Verified transaction ledger + Play Billing readiness link (`PurchaseHistoryScreen`) |
| 18 | Payment Status | **Implemented (Phase 5 Ready)** | Play Billing, AdMob SSV, and duplicate/refund protection status (`PaymentStatusScreen`) |
| 19 | Settings | **Implemented (Persisted)** | Language (`EN/TE/HI`), Auto-Play Next, Preferred Quality, Wi-Fi Only toggle, Clear History, Replay Onboarding (`SettingsScreen`) |
| 20 | Help and Support | **Implemented (Local Persisted)** | Monetization/playback FAQs + validated support ticket submission (`HelpSupportScreen`) |

---

## Remaining Cloud & Platform Gaps (Requires Founder Credentials / Next Phases)
- **P0 Pending External Credentials:** Live Supabase project connection (`Auth`, `PostgreSQL`, `Edge Functions`), Cloudflare Stream video uploads & signed HLS playback URLs.
- **P1 Pending Merchant/Ad Setup:** Google AdMob test-unit -> live SSV callback verification; Google Play Console closed-track billing (`₹2` one-time & `₹699/mo`) + RevenueCat webhook sync.
- **P1 Separate Sub-Project:** Next.js + TypeScript Admin Dashboard (`admin/`).
