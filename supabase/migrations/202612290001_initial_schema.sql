-- ReelGatha PostgreSQL Initial Migration (Supabase)
-- Covers all 15 tables, constraints, indexes, IST daily ad quota logic,
-- automatic auth.users -> public.profiles provisioning, column-level privileges,
-- trigger guards, and strict Row Level Security (RLS).

create extension if not exists "pgcrypto";

-- ============================================================================
-- HELPER FUNCTIONS
-- ============================================================================

-- Helper: updated_at trigger with locked search_path
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ============================================================================
-- 15. ADMIN_USERS (declared early; zero client policies)
-- ============================================================================

create table if not exists public.admin_users (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete cascade,
  role text not null check (role in ('super_admin', 'content_manager', 'finance_analyst', 'support_agent')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_admin_users_updated_at on public.admin_users;
create trigger trg_admin_users_updated_at
  before update on public.admin_users
  for each row execute function public.set_updated_at();

alter table public.admin_users enable row level security;
revoke all on table public.admin_users from public, anon, authenticated;
grant select, insert, update, delete on table public.admin_users to service_role;

-- Server-only admin check (never callable by anon/authenticated to prevent user enumeration)
create or replace function public.is_active_admin(check_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, public
as $$
  select exists (
    select 1
    from public.admin_users a
    where a.user_id = check_user_id
      and a.is_active = true
  );
$$;

revoke all on function public.is_active_admin(uuid) from public, anon, authenticated;
grant execute on function public.is_active_admin(uuid) to service_role;

-- ============================================================================
-- 1. PROFILES + AUTH SIGNUP PROVISIONING + PRIVILEGE GUARD
-- ============================================================================

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  phone_number text unique check (phone_number is null or length(btrim(phone_number)) > 0),
  avatar_url text,
  preferred_language text not null default 'en' check (preferred_language in ('en', 'te', 'hi')),
  country_code text not null default 'IN' check (country_code ~ '^[A-Z]{2}$'),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- Defense-in-depth trigger preventing normal users from modifying is_active, id, created_at, or country_code
create or replace function public.guard_profile_privileged_fields()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $$
begin
  if current_user not in ('postgres', 'supabase_admin', 'service_role')
     and coalesce(current_setting('request.jwt.claim.role', true), '') <> 'service_role' then
    if new.is_active is distinct from old.is_active
       or new.id is distinct from old.id
       or new.created_at is distinct from old.created_at
       or new.country_code is distinct from old.country_code then
      raise exception 'Forbidden: cannot modify privileged profile fields';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_profiles_guard_privileged on public.profiles;
create trigger trg_profiles_guard_privileged
  before update on public.profiles
  for each row execute function public.guard_profile_privileged_fields();

-- Automatically provision a profile row whenever a user registers in Supabase Auth
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_full_name text;
  v_avatar_url text;
  v_phone text;
  v_lang text;
begin
  v_full_name := nullif(btrim(coalesce(
    new.raw_user_meta_data ->> 'full_name',
    new.raw_user_meta_data ->> 'name',
    ''
  )), '');
  v_avatar_url := nullif(btrim(coalesce(
    new.raw_user_meta_data ->> 'avatar_url',
    new.raw_user_meta_data ->> 'picture',
    ''
  )), '');
  v_phone := nullif(btrim(coalesce(new.phone, '')), '');
  v_lang := coalesce(new.raw_user_meta_data ->> 'preferred_language', 'en');
  if v_lang not in ('en', 'te', 'hi') then
    v_lang := 'en';
  end if;

  insert into public.profiles (
    id,
    full_name,
    phone_number,
    avatar_url,
    preferred_language
  )
  values (
    new.id,
    v_full_name,
    v_phone,
    v_avatar_url,
    v_lang
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

revoke all on function public.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

alter table public.profiles enable row level security;
revoke all on table public.profiles from public, anon, authenticated;
grant select on table public.profiles to authenticated;
grant insert (id, full_name, phone_number, avatar_url, preferred_language, country_code) on table public.profiles to authenticated;
grant update (full_name, phone_number, avatar_url, preferred_language) on table public.profiles to authenticated;
grant all on table public.profiles to service_role;

drop policy if exists "Users select own profile" on public.profiles;
create policy "Users select own profile" on public.profiles
  for select using (auth.uid() = id);

drop policy if exists "Users update own profile" on public.profiles;
create policy "Users update own profile" on public.profiles
  for update
  using (auth.uid() = id and is_active = true)
  with check (auth.uid() = id and is_active = true);

drop policy if exists "Users insert own profile" on public.profiles;
create policy "Users insert own profile" on public.profiles
  for insert with check (auth.uid() = id and is_active = true);

-- ============================================================================
-- 2. GENRES
-- ============================================================================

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
revoke all on table public.genres from public, anon, authenticated;
grant select on table public.genres to anon, authenticated;
grant all on table public.genres to service_role;

drop policy if exists "Public read active genres" on public.genres;
create policy "Public read active genres" on public.genres
  for select using (is_active = true);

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

-- ============================================================================
-- 3. SERIES
-- ============================================================================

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
  view_count bigint not null default 0 check (view_count >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_series_published_release
  on public.series (publication_status, release_date desc);
create index if not exists idx_series_genre_status
  on public.series (primary_genre_id, publication_status);
create index if not exists idx_series_featured_published
  on public.series (release_date desc)
  where is_featured = true and publication_status = 'published';
create index if not exists idx_series_trending_published
  on public.series (view_count desc)
  where is_trending = true and publication_status = 'published';

drop trigger if exists trg_series_updated_at on public.series;
create trigger trg_series_updated_at
  before update on public.series
  for each row execute function public.set_updated_at();

alter table public.series enable row level security;
revoke all on table public.series from public, anon, authenticated;
grant select on table public.series to anon, authenticated;
grant all on table public.series to service_role;

drop policy if exists "Public read published series" on public.series;
create policy "Public read published series" on public.series
  for select using (
    publication_status = 'published'
    and (release_date is null or release_date <= now())
  );

-- ============================================================================
-- 4. EPISODES (video_asset_id hidden from anon/authenticated table reads)
-- ============================================================================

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
  unique (series_id, episode_number),
  unique (id, series_id)
);

create index if not exists idx_episodes_series_page
  on public.episodes (series_id, episode_number asc)
  where publication_status = 'published';

drop trigger if exists trg_episodes_updated_at on public.episodes;
create trigger trg_episodes_updated_at
  before update on public.episodes
  for each row execute function public.set_updated_at();

alter table public.episodes enable row level security;
revoke all on table public.episodes from public, anon, authenticated;
grant select (
  id,
  series_id,
  episode_number,
  title,
  description,
  thumbnail_url,
  duration_seconds,
  access_rule,
  publication_status,
  release_date,
  created_at,
  updated_at
) on table public.episodes to anon, authenticated;
grant all on table public.episodes to service_role;

drop policy if exists "Public read published episodes metadata" on public.episodes;
create policy "Public read published episodes metadata" on public.episodes
  for select using (
    publication_status = 'published'
    and (release_date is null or release_date <= now())
    and exists (
      select 1
      from public.series s
      where s.id = series_id
        and s.publication_status = 'published'
        and (s.release_date is null or s.release_date <= now())
    )
  );

-- ============================================================================
-- 5. USER_WATCH_HISTORY
-- ============================================================================

create table if not exists public.user_watch_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  series_id uuid not null references public.series(id) on delete cascade,
  episode_id uuid not null,
  progress_seconds integer not null default 0 check (progress_seconds >= 0),
  completed boolean not null default false,
  last_watched_at timestamptz not null default now(),
  unique (user_id, episode_id),
  foreign key (episode_id, series_id) references public.episodes(id, series_id) on delete cascade
);

create index if not exists idx_watch_history_recent
  on public.user_watch_history (user_id, last_watched_at desc);

alter table public.user_watch_history enable row level security;
revoke all on table public.user_watch_history from public, anon, authenticated;
grant select, insert, update, delete on table public.user_watch_history to authenticated;
grant all on table public.user_watch_history to service_role;

drop policy if exists "Users manage own watch history" on public.user_watch_history;
create policy "Users manage own watch history" on public.user_watch_history
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- ============================================================================
-- 6. USER_WATCHLIST
-- ============================================================================

create table if not exists public.user_watchlist (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  series_id uuid not null references public.series(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (user_id, series_id)
);

create index if not exists idx_watchlist_user_created
  on public.user_watchlist (user_id, created_at desc);

alter table public.user_watchlist enable row level security;
revoke all on table public.user_watchlist from public, anon, authenticated;
grant select, insert, delete on table public.user_watchlist to authenticated;
grant all on table public.user_watchlist to service_role;

drop policy if exists "Users manage own watchlist" on public.user_watchlist;
create policy "Users manage own watchlist" on public.user_watchlist
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- ============================================================================
-- 11. PAYMENT_TRANSACTIONS (declared before series_purchases FK)
-- ============================================================================

create table if not exists public.payment_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete restrict,
  transaction_type text not null check (transaction_type in ('series_purchase', 'subscription_initial', 'subscription_renewal', 'refund', 'chargeback')),
  provider text not null check (provider in ('google_play', 'revenuecat')),
  provider_transaction_id text not null,
  provider_purchase_token_hash text,
  product_id text not null,
  series_id uuid references public.series(id) on delete restrict,
  amount_paise integer not null check (amount_paise >= 0),
  currency text not null default 'INR' check (currency ~ '^[A-Z]{3}$'),
  status text not null check (status in ('pending', 'verified', 'failed', 'refunded', 'chargeback')),
  is_sandbox boolean not null default true,
  raw_verification_payload jsonb,
  verified_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (provider, provider_transaction_id)
);

create index if not exists idx_payment_transactions_user_created
  on public.payment_transactions (user_id, created_at desc);

drop trigger if exists trg_payment_transactions_updated_at on public.payment_transactions;
create trigger trg_payment_transactions_updated_at
  before update on public.payment_transactions
  for each row execute function public.set_updated_at();

create or replace function public.stamp_payment_transaction_verified_at()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $$
begin
  if new.status = 'verified' and new.verified_at is null then
    new.verified_at := now();
  end if;
  return new;
end;
$$;

drop trigger if exists trg_payment_transactions_verified_at on public.payment_transactions;
create trigger trg_payment_transactions_verified_at
  before insert or update on public.payment_transactions
  for each row execute function public.stamp_payment_transaction_verified_at();

alter table public.payment_transactions enable row level security;
revoke all on table public.payment_transactions from public, anon, authenticated;
grant select (
  id,
  user_id,
  transaction_type,
  provider,
  provider_transaction_id,
  product_id,
  series_id,
  amount_paise,
  currency,
  status,
  is_sandbox,
  verified_at,
  created_at,
  updated_at
) on table public.payment_transactions to authenticated;
grant all on table public.payment_transactions to service_role;

drop policy if exists "Users read own payment transactions" on public.payment_transactions;
create policy "Users read own payment transactions" on public.payment_transactions
  for select using (auth.uid() = user_id);

-- ============================================================================
-- 7. EPISODE_UNLOCKS (writes strictly restricted to service_role / server RPC)
-- ============================================================================

create table if not exists public.episode_unlocks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  series_id uuid not null references public.series(id) on delete cascade,
  episode_id uuid not null,
  unlock_source text not null check (unlock_source in ('rewarded_ad', 'admin_grant', 'promo')),
  ad_verification_id text unique,
  unlocked_at timestamptz not null default now(),
  unique (user_id, episode_id),
  check (unlock_source <> 'rewarded_ad' or (ad_verification_id is not null and length(btrim(ad_verification_id)) > 0)),
  foreign key (episode_id, series_id) references public.episodes(id, series_id) on delete cascade
);

create index if not exists idx_episode_unlocks_user_series
  on public.episode_unlocks (user_id, series_id);

alter table public.episode_unlocks enable row level security;
revoke all on table public.episode_unlocks from public, anon, authenticated;
grant select on table public.episode_unlocks to authenticated;
grant all on table public.episode_unlocks to service_role;

drop policy if exists "Users read own episode unlocks" on public.episode_unlocks;
create policy "Users read own episode unlocks" on public.episode_unlocks
  for select using (auth.uid() = user_id);

-- ============================================================================
-- 8. SERIES_PURCHASES (24-hour ₹2 passes; one pass per verified transaction)
-- ============================================================================

create table if not exists public.series_purchases (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  series_id uuid not null references public.series(id) on delete restrict,
  transaction_id uuid not null unique references public.payment_transactions(id) on delete restrict,
  status text not null default 'active' check (status in ('active', 'expired', 'refunded', 'revoked')),
  purchased_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '24 hours'),
  revoked_at timestamptz,
  check (expires_at > purchased_at and extract(epoch from (expires_at - purchased_at)) = 86400),
  check (status not in ('refunded', 'revoked') or revoked_at is not null),
  check (status <> 'active' or revoked_at is null)
);

create index if not exists idx_series_purchases_active_access
  on public.series_purchases (user_id, series_id, expires_at desc)
  where status = 'active' and revoked_at is null;

create index if not exists idx_series_purchases_user_purchased
  on public.series_purchases (user_id, purchased_at desc);

-- Enforce verified payment transaction linkage and exact 24-hour validity window
create or replace function public.guard_series_purchase_integrity()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $$
declare
  v_tx public.payment_transactions%rowtype;
  v_series public.series%rowtype;
begin
  select *
    into v_tx
  from public.payment_transactions
  where id = new.transaction_id;

  if not found then
    raise exception 'Invalid series purchase: transaction_id % not found', new.transaction_id;
  end if;

  if v_tx.user_id <> new.user_id or v_tx.series_id is distinct from new.series_id then
    raise exception 'Invalid series purchase: transaction ownership or series_id mismatch';
  end if;

  if v_tx.transaction_type <> 'series_purchase' then
    raise exception 'Invalid series purchase: transaction_type must be series_purchase';
  end if;

  if tg_op = 'INSERT' then
    select *
      into v_series
    from public.series s
    where s.id = new.series_id;

    if not found then
      raise exception 'Invalid series purchase: series % does not exist', new.series_id;
    end if;

    if v_tx.currency is distinct from 'INR' then
      raise exception 'Invalid series purchase currency: expected INR, got %', coalesce(v_tx.currency, '<null>');
    end if;

    if v_tx.amount_paise is distinct from v_series.series_price_paise then
      raise exception 'Invalid series purchase amount: expected % paise for series %, got %',
        v_series.series_price_paise, new.series_id, v_tx.amount_paise;
    end if;
  end if;

  -- Lock expires_at to exact 24 hours from purchased_at
  new.expires_at := new.purchased_at + interval '24 hours';

  if tg_op = 'UPDATE' then
    if old.status in ('refunded', 'revoked') and new.status = 'active' then
      raise exception 'Forbidden: refunded or revoked series purchase cannot be reactivated';
    end if;
    if new.purchased_at is distinct from old.purchased_at then
      raise exception 'Forbidden: purchased_at is immutable once recorded';
    end if;
  end if;

  if new.status = 'active' then
    if v_tx.status <> 'verified' then
      raise exception 'Forbidden: active series purchase requires a verified payment transaction';
    end if;
    if new.revoked_at is not null then
      raise exception 'Invalid series purchase: active purchase cannot have revoked_at';
    end if;
  elsif new.status in ('refunded', 'revoked') then
    new.revoked_at := coalesce(new.revoked_at, now());
  end if;

  return new;
end;
$$;

drop trigger if exists trg_series_purchases_integrity on public.series_purchases;
create trigger trg_series_purchases_integrity
  before insert or update on public.series_purchases
  for each row execute function public.guard_series_purchase_integrity();

-- Automatically revoke series access when a linked transaction is refunded or charged back
create or replace function public.sync_series_purchase_refund()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
begin
  if new.status in ('refunded', 'chargeback') and old.status is distinct from new.status then
    update public.series_purchases
    set status = 'refunded',
        revoked_at = coalesce(revoked_at, now())
    where transaction_id = new.id
      and status <> 'refunded';
  end if;
  return new;
end;
$$;

revoke all on function public.sync_series_purchase_refund() from public, anon, authenticated;

drop trigger if exists trg_payment_transactions_refund_sync on public.payment_transactions;
create trigger trg_payment_transactions_refund_sync
  after update of status on public.payment_transactions
  for each row execute function public.sync_series_purchase_refund();

alter table public.series_purchases enable row level security;
revoke all on table public.series_purchases from public, anon, authenticated;
grant select on table public.series_purchases to authenticated;
grant all on table public.series_purchases to service_role;

drop policy if exists "Users read own series purchases" on public.series_purchases;
create policy "Users read own series purchases" on public.series_purchases
  for select using (auth.uid() = user_id);

-- ============================================================================
-- 9. DAILY_AD_LIMITS (midnight Asia/Kolkata reset)
-- ============================================================================

create table if not exists public.daily_ad_limits (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  quota_date_ist date not null default ((now() at time zone 'Asia/Kolkata')::date),
  unlocks_used integer not null default 0 check (unlocks_used >= 0 and unlocks_used <= 10),
  updated_at timestamptz not null default now(),
  unique (user_id, quota_date_ist)
);

drop trigger if exists trg_daily_ad_limits_updated_at on public.daily_ad_limits;
create trigger trg_daily_ad_limits_updated_at
  before update on public.daily_ad_limits
  for each row execute function public.set_updated_at();

alter table public.daily_ad_limits enable row level security;
revoke all on table public.daily_ad_limits from public, anon, authenticated;
grant select on table public.daily_ad_limits to authenticated;
grant all on table public.daily_ad_limits to service_role;

drop policy if exists "Users read own daily ad limit" on public.daily_ad_limits;
create policy "Users read own daily ad limit" on public.daily_ad_limits
  for select using (auth.uid() = user_id);

-- Strictly scoped to the authenticated caller (auth.uid()); prevents reading any other user's quota
create or replace function public.get_remaining_ad_unlocks_ist()
returns integer
language sql
stable
security definer
set search_path = pg_catalog, public
as $$
  select case
    when auth.uid() is null then 0
    else greatest(
      0,
      10 - coalesce(
        (
          select d.unlocks_used
          from public.daily_ad_limits d
          where d.user_id = auth.uid()
            and d.quota_date_ist = (now() at time zone 'Asia/Kolkata')::date
        ),
        0
      )
    )
  end;
$$;

revoke all on function public.get_remaining_ad_unlocks_ist() from public, anon;
grant execute on function public.get_remaining_ad_unlocks_ist() to authenticated, service_role;

-- ============================================================================
-- 10. SUBSCRIPTIONS
-- ============================================================================

create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  plan_code text not null,
  provider text not null check (provider in ('google_play', 'revenuecat')),
  provider_subscription_id text not null unique,
  status text not null check (status in ('active', 'grace_period', 'cancelled', 'expired', 'refunded', 'paused')),
  price_paise integer not null check (price_paise >= 0),
  currency text not null default 'INR' check (currency ~ '^[A-Z]{3}$'),
  benefits_json jsonb not null default '{"ad_free": true, "premium_series": true, "premium_episodes": true, "exclusive_content": true}'::jsonb,
  current_period_start timestamptz not null,
  current_period_end timestamptz not null,
  auto_renew boolean not null default true,
  cancelled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (current_period_end > current_period_start)
);

create index if not exists idx_subscriptions_user_active
  on public.subscriptions (user_id, status, current_period_end desc);

drop trigger if exists trg_subscriptions_updated_at on public.subscriptions;
create trigger trg_subscriptions_updated_at
  before update on public.subscriptions
  for each row execute function public.set_updated_at();

alter table public.subscriptions enable row level security;
revoke all on table public.subscriptions from public, anon, authenticated;
grant select on table public.subscriptions to authenticated;
grant all on table public.subscriptions to service_role;

drop policy if exists "Users read own subscriptions" on public.subscriptions;
create policy "Users read own subscriptions" on public.subscriptions
  for select using (auth.uid() = user_id);

-- ============================================================================
-- 12. ADVERTISEMENTS
-- ============================================================================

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
  created_at timestamptz not null default now(),
  check (starts_at is null or ends_at is null or ends_at >= starts_at)
);

create index if not exists idx_advertisements_active_placement
  on public.advertisements (placement_type, priority desc)
  where is_active = true;

alter table public.advertisements enable row level security;
revoke all on table public.advertisements from public, anon, authenticated;
grant select on table public.advertisements to anon, authenticated;
grant all on table public.advertisements to service_role;

drop policy if exists "Public read active ads config" on public.advertisements;
create policy "Public read active ads config" on public.advertisements
  for select using (
    is_active = true
    and (starts_at is null or starts_at <= now())
    and (ends_at is null or ends_at >= now())
  );

-- ============================================================================
-- 13. NOTIFICATIONS (users may ONLY toggle is_read)
-- ============================================================================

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

create or replace function public.guard_notification_update()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $$
begin
  if current_user not in ('postgres', 'supabase_admin', 'service_role')
     and coalesce(current_setting('request.jwt.claim.role', true), '') <> 'service_role' then
    if new.id is distinct from old.id
       or new.user_id is distinct from old.user_id
       or new.title is distinct from old.title
       or new.body is distinct from old.body
       or new.notification_type is distinct from old.notification_type
       or new.deep_link is distinct from old.deep_link
       or new.created_at is distinct from old.created_at then
      raise exception 'Forbidden: users may only update is_read on notifications';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_notifications_guard_update on public.notifications;
create trigger trg_notifications_guard_update
  before update on public.notifications
  for each row execute function public.guard_notification_update();

alter table public.notifications enable row level security;
revoke all on table public.notifications from public, anon, authenticated;
grant select on table public.notifications to authenticated;
grant update (is_read) on table public.notifications to authenticated;
grant all on table public.notifications to service_role;

drop policy if exists "Users read own notifications" on public.notifications;
create policy "Users read own notifications" on public.notifications
  for select using (auth.uid() = user_id);

drop policy if exists "Users mark own notifications read" on public.notifications;
create policy "Users mark own notifications read" on public.notifications
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- ============================================================================
-- 14. SUPPORT_TICKETS (users cannot forge status or admin_reply)
-- ============================================================================

create table if not exists public.support_tickets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  category text not null check (category in ('playback', 'payment', 'rewarded_ad', 'account', 'content', 'other')),
  subject text not null check (length(btrim(subject)) >= 3),
  description text not null check (length(btrim(description)) >= 10),
  status text not null default 'open' check (status in ('open', 'in_progress', 'resolved', 'closed')),
  admin_reply text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_support_tickets_user_created
  on public.support_tickets (user_id, created_at desc);

drop trigger if exists trg_support_tickets_updated_at on public.support_tickets;
create trigger trg_support_tickets_updated_at
  before update on public.support_tickets
  for each row execute function public.set_updated_at();

alter table public.support_tickets enable row level security;
revoke all on table public.support_tickets from public, anon, authenticated;
grant select on table public.support_tickets to authenticated;
grant insert (user_id, category, subject, description) on table public.support_tickets to authenticated;
grant all on table public.support_tickets to service_role;

drop policy if exists "Users read own support tickets" on public.support_tickets;
create policy "Users read own support tickets" on public.support_tickets
  for select using (auth.uid() = user_id);

drop policy if exists "Users create own support tickets" on public.support_tickets;
create policy "Users create own support tickets" on public.support_tickets
  for insert with check (
    auth.uid() = user_id
    and status = 'open'
    and admin_reply is null
  );

-- ============================================================================
-- 16. SERVER-SIDE MONETIZATION, 24H PASS & REWARDED AD VERIFICATION RPCS
-- ============================================================================
-- All functions below are SECURITY DEFINER with search_path locked to
-- (pg_catalog, public) and strictly revoked from public, anon, and
-- authenticated so only trusted Edge Functions / backend processes holding
-- service_role may execute them (never callable directly by Flutter clients).

-- Checks whether a user currently holds an active, unexpired (<= 24h),
-- unrevoked, and payment-verified series purchase.
create or replace function public.has_active_series_purchase(
  p_user_id uuid,
  p_series_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, public
as $$
  select exists (
    select 1
    from public.series_purchases sp
    join public.payment_transactions pt on pt.id = sp.transaction_id
    where sp.user_id = p_user_id
      and sp.series_id = p_series_id
      and sp.status = 'active'
      and sp.revoked_at is null
      and sp.purchased_at <= now()
      and sp.expires_at > now()
      and pt.user_id = sp.user_id
      and pt.series_id = sp.series_id
      and pt.transaction_type = 'series_purchase'
      and pt.status = 'verified'
  );
$$;

revoke all on function public.has_active_series_purchase(uuid, uuid) from public, anon, authenticated;
grant execute on function public.has_active_series_purchase(uuid, uuid) to service_role;

-- Records a verified 24-hour ₹2 series purchase idempotently from a verified
-- payment_transactions row (purchased_at = verified timestamp, expires_at = +24h).
create or replace function public.grant_series_purchase_server(
  p_user_id uuid,
  p_series_id uuid,
  p_transaction_id uuid
)
returns public.series_purchases
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_series public.series%rowtype;
  v_tx public.payment_transactions%rowtype;
  v_existing public.series_purchases%rowtype;
  v_created public.series_purchases%rowtype;
  v_verified_at timestamptz;
begin
  if p_user_id is null or p_series_id is null or p_transaction_id is null then
    raise exception 'p_user_id, p_series_id, and p_transaction_id are required';
  end if;

  select *
    into v_series
  from public.series s
  where s.id = p_series_id;

  if not found then
    raise exception 'Series % does not exist', p_series_id;
  end if;

  select *
    into v_tx
  from public.payment_transactions
  where id = p_transaction_id
  for update;

  if not found then
    raise exception 'Verified payment transaction % not found', p_transaction_id;
  end if;

  if v_tx.user_id <> p_user_id or v_tx.series_id is distinct from p_series_id then
    raise exception 'Transaction user_id or series_id mismatch';
  end if;

  if v_tx.transaction_type <> 'series_purchase' or v_tx.status <> 'verified' then
    raise exception 'Payment transaction must be verified series_purchase before granting access';
  end if;

  if v_tx.currency is distinct from 'INR' then
    raise exception 'Invalid payment currency: expected INR, got %', coalesce(v_tx.currency, '<null>');
  end if;

  if v_tx.amount_paise is distinct from v_series.series_price_paise then
    raise exception 'Payment amount mismatch: expected % paise for series %, got %',
      v_series.series_price_paise, p_series_id, v_tx.amount_paise;
  end if;

  select *
    into v_existing
  from public.series_purchases
  where transaction_id = p_transaction_id;

  if found then
    return v_existing;
  end if;

  v_verified_at := coalesce(v_tx.verified_at, now());

  insert into public.series_purchases (
    user_id,
    series_id,
    transaction_id,
    status,
    purchased_at,
    expires_at,
    revoked_at
  )
  values (
    p_user_id,
    p_series_id,
    p_transaction_id,
    'active',
    v_verified_at,
    v_verified_at + interval '24 hours',
    null
  )
  returning * into v_created;

  return v_created;
end;
$$;

revoke all on function public.grant_series_purchase_server(uuid, uuid, uuid) from public, anon, authenticated;
grant execute on function public.grant_series_purchase_server(uuid, uuid, uuid) to service_role;

-- Atomically grants one permanent rewarded-ad episode unlock while enforcing
-- server-side AdMob verification uniqueness and the 10/day Asia/Kolkata limit.
create or replace function public.grant_rewarded_ad_unlock_server(
  p_user_id uuid,
  p_series_id uuid,
  p_episode_id uuid,
  p_ad_verification_id text
)
returns table (
  unlock_id uuid,
  unlocks_used_today integer,
  remaining_today integer,
  quota_date_ist date
)
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_today_ist date;
  v_used integer;
  v_unlock_id uuid;
  v_clean_verification_id text;
  v_user_active boolean;
  v_ep public.episodes%rowtype;
  v_series public.series%rowtype;
begin
  v_clean_verification_id := nullif(btrim(coalesce(p_ad_verification_id, '')), '');
  if p_user_id is null or p_series_id is null or p_episode_id is null or v_clean_verification_id is null then
    raise exception 'user_id, series_id, episode_id, and ad_verification_id are required';
  end if;

  select p.is_active
    into v_user_active
  from public.profiles p
  where p.id = p_user_id;

  if v_user_active is not true then
    raise exception 'Account does not exist or is inactive';
  end if;

  select *
    into v_series
  from public.series s
  where s.id = p_series_id
    and s.publication_status = 'published'
    and (s.release_date is null or s.release_date <= now());

  if not found then
    raise exception 'Series is not available';
  end if;

  select *
    into v_ep
  from public.episodes e
  where e.id = p_episode_id
    and e.series_id = p_series_id
    and e.publication_status = 'published'
    and (e.release_date is null or e.release_date <= now());

  if not found then
    raise exception 'Episode is not available for this series';
  end if;

  if v_series.is_premium_only or v_ep.access_rule = 'premium_only' then
    raise exception 'Premium-only content cannot be unlocked via rewarded ads';
  end if;

  if v_ep.access_rule = 'free' or v_ep.episode_number <= v_series.free_episode_count then
    raise exception 'Episode is already free; rewarded ad quota not consumed';
  end if;

  if exists (
    select 1
    from public.episode_unlocks eu
    where eu.ad_verification_id = v_clean_verification_id
  ) then
    raise exception 'Duplicate rewarded ad verification id';
  end if;

  if exists (
    select 1
    from public.episode_unlocks eu
    where eu.user_id = p_user_id
      and eu.episode_id = p_episode_id
  ) then
    raise exception 'Episode is already unlocked for this user';
  end if;

  v_today_ist := (now() at time zone 'Asia/Kolkata')::date;

  insert into public.daily_ad_limits (user_id, quota_date_ist, unlocks_used)
  values (p_user_id, v_today_ist, 0)
  on conflict (user_id, quota_date_ist) do nothing;

  select d.unlocks_used
    into v_used
  from public.daily_ad_limits d
  where d.user_id = p_user_id
    and d.quota_date_ist = v_today_ist
  for update;

  if v_used >= 10 then
    raise exception 'Daily rewarded ad limit reached (10 per day Asia/Kolkata)';
  end if;

  update public.daily_ad_limits
  set unlocks_used = unlocks_used + 1
  where user_id = p_user_id
    and quota_date_ist = v_today_ist
  returning unlocks_used into v_used;

  insert into public.episode_unlocks (
    user_id,
    series_id,
    episode_id,
    unlock_source,
    ad_verification_id
  )
  values (
    p_user_id,
    p_series_id,
    p_episode_id,
    'rewarded_ad',
    v_clean_verification_id
  )
  returning id into v_unlock_id;

  return query
  select v_unlock_id, v_used, greatest(0, 10 - v_used), v_today_ist;
end;
$$;

revoke all on function public.grant_rewarded_ad_unlock_server(uuid, uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.grant_rewarded_ad_unlock_server(uuid, uuid, uuid, text) to service_role;

-- Authoritative server-side episode entitlement & video_asset_id resolver.
-- Evaluates: published status -> free episodes -> active membership ->
-- unexpired/unrevoked 24h ₹2 series purchase -> permanent rewarded-ad unlock.
create or replace function public.check_episode_entitlement_server(
  p_user_id uuid,
  p_episode_id uuid
)
returns table (
  has_access boolean,
  access_reason text,
  expires_at timestamptz,
  series_id uuid,
  video_asset_id text
)
language plpgsql
stable
security definer
set search_path = pg_catalog, public
as $$
declare
  v_ep public.episodes%rowtype;
  v_series public.series%rowtype;
  v_user_active boolean;
  v_sub_end timestamptz;
  v_purchase_end timestamptz;
begin
  select *
    into v_ep
  from public.episodes e
  where e.id = p_episode_id;

  if not found then
    return query select false, 'episode_not_found'::text, null::timestamptz, null::uuid, null::text;
    return;
  end if;

  select *
    into v_series
  from public.series s
  where s.id = v_ep.series_id;

  if not found
     or v_series.publication_status <> 'published'
     or (v_series.release_date is not null and v_series.release_date > now())
     or v_ep.publication_status <> 'published'
     or (v_ep.release_date is not null and v_ep.release_date > now()) then
    return query select false, 'not_published'::text, null::timestamptz, v_ep.series_id, null::text;
    return;
  end if;

  if p_user_id is not null then
    select p.is_active
      into v_user_active
    from public.profiles p
    where p.id = p_user_id;

    if v_user_active is not true then
      return query select false, 'account_inactive'::text, null::timestamptz, v_series.id, null::text;
      return;
    end if;
  end if;

  -- Free episodes rule (first 6 episodes by default unless marked premium_only)
  if (v_ep.access_rule = 'free' or v_ep.episode_number <= v_series.free_episode_count)
     and not v_series.is_premium_only
     and v_ep.access_rule <> 'premium_only' then
    return query select true, 'free_episode'::text, null::timestamptz, v_series.id, v_ep.video_asset_id;
    return;
  end if;

  if p_user_id is null then
    return query select false, 'auth_required'::text, null::timestamptz, v_series.id, null::text;
    return;
  end if;

  -- Optional active membership (active, grace_period, or cancelled-until-period-end)
  select s.current_period_end
    into v_sub_end
  from public.subscriptions s
  where s.user_id = p_user_id
    and s.status in ('active', 'grace_period', 'cancelled')
    and s.current_period_start <= now()
    and s.current_period_end > now()
  order by s.current_period_end desc
  limit 1;

  if v_sub_end is not null then
    return query select true, 'subscription'::text, v_sub_end, v_series.id, v_ep.video_asset_id;
    return;
  end if;

  if v_series.is_premium_only or v_ep.access_rule = 'premium_only' then
    return query select false, 'subscription_required'::text, null::timestamptz, v_series.id, null::text;
    return;
  end if;

  -- 24-hour ₹2 series purchase (must be active, unrevoked, unexpired, and payment-verified)
  select sp.expires_at
    into v_purchase_end
  from public.series_purchases sp
  join public.payment_transactions pt on pt.id = sp.transaction_id
  where sp.user_id = p_user_id
    and sp.series_id = v_series.id
    and sp.status = 'active'
    and sp.revoked_at is null
    and sp.purchased_at <= now()
    and sp.expires_at > now()
    and pt.user_id = sp.user_id
    and pt.series_id = sp.series_id
    and pt.transaction_type = 'series_purchase'
    and pt.status = 'verified'
  order by sp.expires_at desc
  limit 1;

  if v_purchase_end is not null then
    return query select true, 'series_purchase_24h'::text, v_purchase_end, v_series.id, v_ep.video_asset_id;
    return;
  end if;

  -- Permanent individual episode unlock (rewarded_ad / admin_grant / promo)
  if exists (
    select 1
    from public.episode_unlocks eu
    where eu.user_id = p_user_id
      and eu.episode_id = v_ep.id
  ) then
    return query select true, 'episode_unlock'::text, null::timestamptz, v_series.id, v_ep.video_asset_id;
    return;
  end if;

  return query select false, 'locked'::text, null::timestamptz, v_series.id, null::text;
end;
$$;

revoke all on function public.check_episode_entitlement_server(uuid, uuid) from public, anon, authenticated;
grant execute on function public.check_episode_entitlement_server(uuid, uuid) to service_role;
