-- ReelGatha PostgreSQL Initial Migration (Supabase)
-- Covers all 15 tables, constraints, indexes, IST daily ad quota logic, and RLS.

create extension if not exists "pgcrypto";

-- Helper: updated_at trigger
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- 15. admin_users (declared early so admin helper policies can reference it)
create table if not exists public.admin_users (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete cascade,
  role text not null check (role in ('super_admin', 'content_manager', 'finance_analyst', 'support_agent')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.admin_users enable row level security;
-- Zero client policies on admin_users: accessible only via service_role / security definer functions.

create or replace function public.is_active_admin(check_user_id uuid default auth.uid())
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.admin_users a
    where a.user_id = check_user_id
      and a.is_active = true
  );
$$;

-- 1. profiles
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  phone_number text unique,
  avatar_url text,
  preferred_language text not null default 'en' check (preferred_language in ('en', 'te', 'hi')),
  country_code text not null default 'IN',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

alter table public.profiles enable row level security;
create policy "Users select own profile" on public.profiles
  for select using (auth.uid() = id);
create policy "Users update own profile" on public.profiles
  for update using (auth.uid() = id) with check (auth.uid() = id);
create policy "Users insert own profile" on public.profiles
  for insert with check (auth.uid() = id);

-- 2. genres
create table if not exists public.genres (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name_en text not null,
  name_te text,
  name_hi text,
  icon_name text,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

alter table public.genres enable row level security;
create policy "Public read active genres" on public.genres
  for select using (is_active = true);

-- Seed the 10 core drama categories
insert into public.genres (slug, name_en, name_te, name_hi, icon_name, sort_order) values
  ('romance', 'Romance', 'రొమాన్స్', 'रोमांस', 'favorite', 1),
  ('mafia', 'Mafia', 'మాఫియా', 'माफ़िया', 'local_police', 2),
  ('thriller', 'Thriller', 'థ్రిల్లర్', 'थ्रिलर', 'bolt', 3),
  ('fantasy', 'Fantasy', 'ఫాంటసీ', 'फैंटेसी', 'auto_awesome', 4),
  ('horror', 'Horror', 'హారర్', 'हॉरर', 'nights_stay', 5),
  ('comedy', 'Comedy', 'కామెడీ', 'कॉमेडी', 'sentiment_very_satisfied', 6),
  ('family', 'Family', 'ఫ్యామిలీ', 'परिवार', 'home', 7),
  ('mystery', 'Mystery', 'మిస్టరీ', 'रहस्य', 'search', 8),
  ('action', 'Action', 'యాక్షన్', 'एक्शन', 'local_fire_department', 9),
  ('drama', 'Drama', 'డ్రామా', 'ड्रामा', 'theater_comedy', 10)
on conflict (slug) do nothing;

-- 3. series
create table if not exists public.series (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  title text not null,
  title_te text,
  title_hi text,
  description text not null,
  primary_genre_id uuid not null references public.genres(id),
  secondary_genre_ids uuid[] not null default '{}',
  language text not null default 'en' check (language in ('en', 'te', 'hi')),
  poster_url text not null,
  banner_url text not null,
  total_episodes integer not null default 0 check (total_episodes >= 0),
  free_episode_count integer not null default 6 check (free_episode_count >= 0),
  series_price_paise integer not null default 200 check (series_price_paise >= 0),
  is_featured boolean not null default false,
  is_trending boolean not null default false,
  is_premium_only boolean not null default false,
  publication_status text not null default 'draft' check (publication_status in ('draft', 'scheduled', 'published', 'archived')),
  release_date timestamptz,
  view_count bigint not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_series_published_release
  on public.series (publication_status, release_date desc);
create index if not exists idx_series_genre_status
  on public.series (primary_genre_id, publication_status);

create trigger trg_series_updated_at
  before update on public.series
  for each row execute function public.set_updated_at();

alter table public.series enable row level security;
create policy "Public read published series" on public.series
  for select using (
    publication_status = 'published'
    and (release_date is null or release_date <= now())
  );

-- 4. episodes
create table if not exists public.episodes (
  id uuid primary key default gen_random_uuid(),
  series_id uuid not null references public.series(id) on delete cascade,
  episode_number integer not null check (episode_number >= 1),
  title text not null,
  description text,
  thumbnail_url text not null,
  video_asset_id text not null,
  duration_seconds integer not null check (duration_seconds > 0),
  access_rule text not null default 'standard' check (access_rule in ('free', 'standard', 'premium_only')),
  publication_status text not null default 'draft' check (publication_status in ('draft', 'scheduled', 'published', 'archived')),
  release_date timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (series_id, episode_number)
);

create index if not exists idx_episodes_series_page
  on public.episodes (series_id, episode_number asc)
  where publication_status = 'published';

create trigger trg_episodes_updated_at
  before update on public.episodes
  for each row execute function public.set_updated_at();

alter table public.episodes enable row level security;
create policy "Public read published episodes metadata" on public.episodes
  for select using (
    publication_status = 'published'
    and (release_date is null or release_date <= now())
  );

-- 5. user_watch_history
create table if not exists public.user_watch_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  series_id uuid not null references public.series(id) on delete cascade,
  episode_id uuid not null references public.episodes(id) on delete cascade,
  progress_seconds integer not null default 0 check (progress_seconds >= 0),
  completed boolean not null default false,
  last_watched_at timestamptz not null default now(),
  unique (user_id, episode_id)
);

create index if not exists idx_watch_history_recent
  on public.user_watch_history (user_id, last_watched_at desc);

alter table public.user_watch_history enable row level security;
create policy "Users manage own watch history" on public.user_watch_history
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- 6. user_watchlist
create table if not exists public.user_watchlist (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  series_id uuid not null references public.series(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (user_id, series_id)
);

alter table public.user_watchlist enable row level security;
create policy "Users manage own watchlist" on public.user_watchlist
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- 11. payment_transactions (created before series_purchases FK)
create table if not exists public.payment_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete restrict,
  transaction_type text not null check (transaction_type in ('series_purchase', 'subscription_initial', 'subscription_renewal', 'refund', 'chargeback')),
  provider text not null check (provider in ('google_play', 'revenuecat')),
  provider_transaction_id text not null,
  provider_purchase_token_hash text,
  product_id text not null,
  series_id uuid references public.series(id),
  amount_paise integer not null,
  currency text not null default 'INR',
  status text not null check (status in ('pending', 'verified', 'failed', 'refunded', 'chargeback')),
  is_sandbox boolean not null default true,
  raw_verification_payload jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (provider, provider_transaction_id)
);

create trigger trg_payment_transactions_updated_at
  before update on public.payment_transactions
  for each row execute function public.set_updated_at();

alter table public.payment_transactions enable row level security;
create policy "Users read own payment transactions" on public.payment_transactions
  for select using (auth.uid() = user_id);
-- Inserts/updates restricted exclusively to backend service_role verification functions.

-- 7. episode_unlocks
create table if not exists public.episode_unlocks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  series_id uuid not null references public.series(id) on delete cascade,
  episode_id uuid not null references public.episodes(id) on delete cascade,
  unlock_source text not null check (unlock_source in ('rewarded_ad', 'admin_grant', 'promo')),
  ad_verification_id text unique,
  unlocked_at timestamptz not null default now(),
  unique (user_id, episode_id)
);

alter table public.episode_unlocks enable row level security;
create policy "Users read own episode unlocks" on public.episode_unlocks
  for select using (auth.uid() = user_id);

-- 8. series_purchases
create table if not exists public.series_purchases (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  series_id uuid not null references public.series(id) on delete restrict,
  transaction_id uuid not null references public.payment_transactions(id),
  status text not null default 'active' check (status in ('active', 'refunded', 'revoked')),
  purchased_at timestamptz not null default now(),
  revoked_at timestamptz,
  unique (user_id, series_id)
);

alter table public.series_purchases enable row level security;
create policy "Users read own series purchases" on public.series_purchases
  for select using (auth.uid() = user_id);

-- 9. daily_ad_limits (midnight Asia/Kolkata reset)
create table if not exists public.daily_ad_limits (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  quota_date_ist date not null default ((now() at time zone 'Asia/Kolkata')::date),
  unlocks_used integer not null default 0 check (unlocks_used >= 0 and unlocks_used <= 10),
  updated_at timestamptz not null default now(),
  unique (user_id, quota_date_ist)
);

create trigger trg_daily_ad_limits_updated_at
  before update on public.daily_ad_limits
  for each row execute function public.set_updated_at();

alter table public.daily_ad_limits enable row level security;
create policy "Users read own daily ad limit" on public.daily_ad_limits
  for select using (auth.uid() = user_id);

-- Server-side helper to compute remaining IST daily ad unlocks
create or replace function public.get_remaining_ad_unlocks_ist(target_user_id uuid default auth.uid())
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select greatest(
    0,
    10 - coalesce(
      (
        select d.unlocks_used
        from public.daily_ad_limits d
        where d.user_id = target_user_id
          and d.quota_date_ist = (now() at time zone 'Asia/Kolkata')::date
      ),
      0
    )
  );
$$;

-- 10. subscriptions
create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  plan_code text not null,
  provider text not null check (provider in ('google_play', 'revenuecat')),
  provider_subscription_id text not null unique,
  status text not null check (status in ('active', 'grace_period', 'cancelled', 'expired', 'refunded', 'paused')),
  price_paise integer not null check (price_paise >= 0),
  currency text not null default 'INR',
  benefits_json jsonb not null default '{"ad_free": true, "premium_series": true, "premium_episodes": true, "exclusive_content": true}'::jsonb,
  current_period_start timestamptz not null,
  current_period_end timestamptz not null,
  auto_renew boolean not null default true,
  cancelled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_subscriptions_user_active
  on public.subscriptions (user_id, status, current_period_end desc);

create trigger trg_subscriptions_updated_at
  before update on public.subscriptions
  for each row execute function public.set_updated_at();

alter table public.subscriptions enable row level security;
create policy "Users read own subscriptions" on public.subscriptions
  for select using (auth.uid() = user_id);

-- 12. advertisements
create table if not exists public.advertisements (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  placement_type text not null check (placement_type in ('home_sponsored', 'feed_native', 'episode_break', 'rewarded_config')),
  sponsor_name text,
  media_url text,
  target_url text,
  admob_unit_id_key text,
  is_active boolean not null default false,
  starts_at timestamptz,
  ends_at timestamptz,
  priority integer not null default 0,
  created_at timestamptz not null default now()
);

alter table public.advertisements enable row level security;
create policy "Public read active ads config" on public.advertisements
  for select using (
    is_active = true
    and (starts_at is null or starts_at <= now())
    and (ends_at is null or ends_at >= now())
  );

-- 13. notifications
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  body text not null,
  notification_type text not null check (notification_type in ('new_episode', 'purchase', 'membership', 'system', 'support')),
  deep_link text,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists idx_notifications_user_unread
  on public.notifications (user_id, is_read, created_at desc);

alter table public.notifications enable row level security;
create policy "Users read own notifications" on public.notifications
  for select using (auth.uid() = user_id);
create policy "Users mark own notifications read" on public.notifications
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- 14. support_tickets
create table if not exists public.support_tickets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  category text not null check (category in ('playback', 'payment', 'rewarded_ad', 'account', 'content', 'other')),
  subject text not null,
  description text not null,
  status text not null default 'open' check (status in ('open', 'in_progress', 'resolved', 'closed')),
  admin_reply text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger trg_support_tickets_updated_at
  before update on public.support_tickets
  for each row execute function public.set_updated_at();

alter table public.support_tickets enable row level security;
create policy "Users read own support tickets" on public.support_tickets
  for select using (auth.uid() = user_id);
create policy "Users create own support tickets" on public.support_tickets
  for insert with check (auth.uid() = user_id);
