-- ReelGatha PostgreSQL Additive Migration 0003: Complete OTT Backend,
-- Seasons, Video Assets, Membership Plans, Razorpay, Wallets, Rewards & Referrals.
-- Extends 202612290001 and 202612290002 WITHOUT modifying previously applied migrations.

-- ============================================================================
-- 1. SERIES CAST INFO & SEASONS
-- ============================================================================

alter table public.series
  add column if not exists cast_info jsonb not null default '[]'::jsonb,
  add column if not exists trailer_url text;

create table if not exists public.seasons (
  id uuid primary key default gen_random_uuid(),
  series_id uuid not null references public.series(id) on delete cascade,
  season_number integer not null check (season_number >= 1),
  title text not null check (length(btrim(title)) >= 1),
  description text,
  poster_url text,
  publication_status text not null default 'published' check (publication_status in ('draft', 'scheduled', 'published', 'archived')),
  release_date timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (series_id, season_number),
  unique (id, series_id)
);

drop trigger if exists trg_seasons_updated_at on public.seasons;
create trigger trg_seasons_updated_at
  before update on public.seasons
  for each row execute function public.set_updated_at();

alter table public.seasons enable row level security;
revoke all on table public.seasons from public, anon, authenticated;
grant select on table public.seasons to anon, authenticated;
grant all on table public.seasons to service_role;

drop policy if exists "Public read published seasons" on public.seasons;
create policy "Public read published seasons" on public.seasons
  for select using (
    publication_status = 'published'
    and (release_date is null or release_date <= now())
    and exists (
      select 1 from public.series s
      where s.id = series_id
        and s.publication_status = 'published'
        and (s.release_date is null or s.release_date <= now())
    )
  );

-- ============================================================================
-- 2. VIDEO ASSETS (SERVER/ADMIN ACCESS ONLY — NEVER RAW BINARY BLOBS IN SQL)
-- ============================================================================

create table if not exists public.video_assets (
  id uuid primary key default gen_random_uuid(),
  series_id uuid references public.series(id) on delete set null,
  storage_provider text not null check (storage_provider in ('local_fs', 'supabase_storage', 'cloudflare_r2', 'cloudflare_stream', 'external_hls')),
  object_key text not null,
  playback_url text,
  hls_manifest_url text,
  thumbnail_url text,
  mime_type text not null default 'video/mp4',
  file_size_bytes bigint not null default 0 check (file_size_bytes >= 0),
  duration_seconds integer not null default 0 check (duration_seconds >= 0),
  processing_status text not null default 'ready' check (processing_status in ('pending', 'processing', 'ready', 'failed')),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_video_assets_updated_at on public.video_assets;
create trigger trg_video_assets_updated_at
  before update on public.video_assets
  for each row execute function public.set_updated_at();

alter table public.video_assets enable row level security;
revoke all on table public.video_assets from public, anon, authenticated;
grant all on table public.video_assets to service_role;

alter table public.episodes
  add column if not exists season_id uuid references public.seasons(id) on delete set null,
  add column if not exists video_asset_ref uuid references public.video_assets(id) on delete set null;

create index if not exists idx_episodes_season_page
  on public.episodes (series_id, season_id, episode_number asc);

-- ============================================================================
-- 3. MEMBERSHIP PLANS & RAZORPAY EXTENSIONS
-- ============================================================================

create table if not exists public.membership_plans (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name text not null,
  description text not null,
  price_paise integer not null check (price_paise > 0),
  currency text not null default 'INR' check (currency = 'INR'),
  billing_cycle_days integer not null check (billing_cycle_days > 0),
  benefits_json jsonb not null default '{"ad_free": true, "premium_series": true, "premium_episodes": true, "exclusive_content": true}'::jsonb,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_membership_plans_updated_at on public.membership_plans;
create trigger trg_membership_plans_updated_at
  before update on public.membership_plans
  for each row execute function public.set_updated_at();

alter table public.membership_plans enable row level security;
revoke all on table public.membership_plans from public, anon, authenticated;
grant select on table public.membership_plans to anon, authenticated;
grant all on table public.membership_plans to service_role;

drop policy if exists "Public read active membership plans" on public.membership_plans;
create policy "Public read active membership plans" on public.membership_plans
  for select using (is_active = true);

insert into public.membership_plans (code, name, description, price_paise, billing_cycle_days, sort_order)
values (
  'reelgatha_premium_monthly_699',
  'ReelGatha Premium Monthly',
  'Ad-free viewing, all eligible premium series and episodes across ReelGatha.',
  69900,
  30,
  1
)
on conflict (code) do nothing;

-- Widen provider checks cleanly to include Razorpay alongside Google Play & RevenueCat
do $$
declare
  v_con name;
begin
  select conname into v_con
  from pg_constraint
  where conrelid = 'public.payment_transactions'::regclass
    and contype = 'c'
    and pg_get_constraintdef(oid) ilike '%google_play%';
  if v_con is not null then
    execute format('alter table public.payment_transactions drop constraint %I', v_con);
  end if;

  select conname into v_con
  from pg_constraint
  where conrelid = 'public.subscriptions'::regclass
    and contype = 'c'
    and pg_get_constraintdef(oid) ilike '%google_play%';
  if v_con is not null then
    execute format('alter table public.subscriptions drop constraint %I', v_con);
  end if;
end $$;

alter table public.payment_transactions
  add constraint chk_payment_transactions_provider
  check (provider in ('google_play', 'revenuecat', 'razorpay'));

alter table public.payment_transactions
  add column if not exists razorpay_order_id text,
  add column if not exists razorpay_payment_id text,
  add column if not exists razorpay_signature_verified boolean not null default false,
  add column if not exists plan_id uuid references public.membership_plans(id) on delete set null;

create unique index if not exists idx_payment_transactions_rp_order_unique
  on public.payment_transactions (razorpay_order_id)
  where razorpay_order_id is not null;

create unique index if not exists idx_payment_transactions_rp_payment_unique
  on public.payment_transactions (razorpay_payment_id)
  where razorpay_payment_id is not null;

alter table public.subscriptions
  add constraint chk_subscriptions_provider
  check (provider in ('google_play', 'revenuecat', 'razorpay'));

alter table public.subscriptions
  add column if not exists plan_id uuid references public.membership_plans(id) on delete set null,
  add column if not exists razorpay_subscription_id text;

create unique index if not exists idx_subscriptions_rp_sub_unique
  on public.subscriptions (razorpay_subscription_id)
  where razorpay_subscription_id is not null;

-- ============================================================================
-- 4. WALLETS, REWARDS & REFERRALS
-- ============================================================================

create table if not exists public.wallets (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  balance_coins integer not null default 0 check (balance_coins >= 0),
  lifetime_earned_coins integer not null default 0 check (lifetime_earned_coins >= 0),
  lifetime_spent_coins integer not null default 0 check (lifetime_spent_coins >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_wallets_updated_at on public.wallets;
create trigger trg_wallets_updated_at
  before update on public.wallets
  for each row execute function public.set_updated_at();

alter table public.wallets enable row level security;
revoke all on table public.wallets from public, anon, authenticated;
grant select on table public.wallets to authenticated;
grant all on table public.wallets to service_role;

drop policy if exists "Users read own wallet" on public.wallets;
create policy "Users read own wallet" on public.wallets
  for select using (auth.uid() = user_id);

create table if not exists public.wallet_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  tx_type text not null check (tx_type in (
    'reward_checkin',
    'reward_ad',
    'referral_bonus',
    'episode_unlock_spend',
    'admin_credit',
    'admin_debit',
    'refund_adjustment'
  )),
  coins_delta integer not null check (coins_delta <> 0),
  balance_after integer not null check (balance_after >= 0),
  reference_id text,
  description text not null,
  created_at timestamptz not null default now()
);

create index if not exists idx_wallet_transactions_user_created
  on public.wallet_transactions (user_id, created_at desc);

alter table public.wallet_transactions enable row level security;
revoke all on table public.wallet_transactions from public, anon, authenticated;
grant select on table public.wallet_transactions to authenticated;
grant all on table public.wallet_transactions to service_role;

drop policy if exists "Users read own wallet transactions" on public.wallet_transactions;
create policy "Users read own wallet transactions" on public.wallet_transactions
  for select using (auth.uid() = user_id);

create table if not exists public.reward_claims (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  reward_type text not null check (reward_type in ('daily_checkin', 'rewarded_ad_coins', 'streak_bonus', 'welcome_bonus')),
  reward_date_ist date not null default ((now() at time zone 'Asia/Kolkata')::date),
  coins_awarded integer not null check (coins_awarded > 0),
  verification_ref text,
  claimed_at timestamptz not null default now(),
  unique (user_id, reward_type, reward_date_ist)
);

alter table public.reward_claims enable row level security;
revoke all on table public.reward_claims from public, anon, authenticated;
grant select on table public.reward_claims to authenticated;
grant all on table public.reward_claims to service_role;

drop policy if exists "Users read own reward claims" on public.reward_claims;
create policy "Users read own reward claims" on public.reward_claims
  for select using (auth.uid() = user_id);

create table if not exists public.user_referral_codes (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  referral_code text not null unique check (length(btrim(referral_code)) >= 6),
  created_at timestamptz not null default now()
);

alter table public.user_referral_codes enable row level security;
revoke all on table public.user_referral_codes from public, anon, authenticated;
grant select on table public.user_referral_codes to authenticated;
grant all on table public.user_referral_codes to service_role;

drop policy if exists "Users read own referral code" on public.user_referral_codes;
create policy "Users read own referral code" on public.user_referral_codes
  for select using (auth.uid() = user_id);

create table if not exists public.referrals (
  id uuid primary key default gen_random_uuid(),
  referrer_user_id uuid not null references public.profiles(id) on delete cascade,
  referred_user_id uuid not null unique references public.profiles(id) on delete cascade,
  referral_code text not null,
  status text not null default 'rewarded' check (status in ('pending', 'rewarded', 'rejected')),
  referrer_coins integer not null default 50 check (referrer_coins >= 0),
  referred_coins integer not null default 25 check (referred_coins >= 0),
  created_at timestamptz not null default now(),
  rewarded_at timestamptz,
  check (referrer_user_id <> referred_user_id)
);

alter table public.referrals enable row level security;
revoke all on table public.referrals from public, anon, authenticated;
grant select on table public.referrals to authenticated;
grant all on table public.referrals to service_role;

drop policy if exists "Users read own referrals" on public.referrals;
create policy "Users read own referrals" on public.referrals
  for select using (auth.uid() = referrer_user_id or auth.uid() = referred_user_id);

-- ============================================================================
-- 5. UPDATED SUBSCRIPTION GUARD & ATOMIC WALLET / REWARD SERVER RPCS
-- ============================================================================

create or replace function public.guard_subscription_integrity()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $$
declare
  v_tx public.payment_transactions%rowtype;
begin
  if new.currency is distinct from 'INR' then
    raise exception 'Invalid subscription currency: expected INR, got %', coalesce(new.currency, '<null>');
  end if;

  if new.plan_code is distinct from 'reelgatha_premium_monthly_699' then
    raise exception 'Invalid plan_code: expected reelgatha_premium_monthly_699, got %', coalesce(new.plan_code, '<null>');
  end if;

  if new.price_paise is distinct from 69900 then
    raise exception 'Invalid monthly membership price: expected 69900 paise (₹699), got %', new.price_paise;
  end if;

  if new.provider not in ('google_play', 'revenuecat', 'razorpay') then
    raise exception 'Unsupported subscription provider: %', coalesce(new.provider, '<null>');
  end if;

  if new.latest_transaction_id is null then
    raise exception 'Forbidden: subscription requires a verified latest_transaction_id';
  end if;

  select * into v_tx from public.payment_transactions where id = new.latest_transaction_id;
  if not found then
    raise exception 'Invalid subscription: latest_transaction_id % not found', new.latest_transaction_id;
  end if;

  if v_tx.user_id <> new.user_id then
    raise exception 'Invalid subscription: transaction ownership mismatch';
  end if;

  if v_tx.provider is distinct from new.provider then
    raise exception 'Provider mismatch: subscription provider % does not match transaction provider %',
      new.provider, v_tx.provider;
  end if;

  if v_tx.transaction_type not in ('subscription_initial', 'subscription_renewal') then
    raise exception 'Forbidden: transaction_type % cannot grant a recurring membership', v_tx.transaction_type;
  end if;

  if v_tx.series_id is not null then
    raise exception 'Invalid subscription: subscription transaction must not bind a single series_id';
  end if;

  if v_tx.currency is distinct from 'INR' or v_tx.amount_paise is distinct from 69900 then
    raise exception 'Subscription amount/currency mismatch: expected 69900 INR';
  end if;

  if tg_op = 'INSERT' then
    if new.status not in ('active', 'grace_period') then
      raise exception 'Forbidden: new subscription must be created in active or grace_period state, got %', new.status;
    end if;
    if v_tx.status <> 'verified' then
      raise exception 'Forbidden: creating a subscription requires a verified payment_transactions row';
    end if;
  elsif tg_op = 'UPDATE' then
    if new.user_id is distinct from old.user_id then
      raise exception 'Forbidden: subscription user_id cannot be reassigned';
    end if;
    if new.provider is distinct from old.provider then
      raise exception 'Forbidden: subscription provider cannot change';
    end if;
    if old.status = 'refunded' and new.status <> 'refunded' then
      raise exception 'Forbidden: refunded subscription cannot transition to %', new.status;
    elsif old.status = 'expired' and new.status in ('cancelled', 'paused') then
      raise exception 'Forbidden: expired subscription cannot transition to %', new.status;
    elsif old.status = 'cancelled' and new.status = 'paused' then
      raise exception 'Forbidden: cancelled subscription cannot transition to paused';
    end if;
    if (
      old.status in ('cancelled', 'expired', 'paused')
      and new.status in ('active', 'grace_period')
    ) or (
      new.current_period_end > old.current_period_end
    ) then
      if new.latest_transaction_id is not distinct from old.latest_transaction_id then
        raise exception 'Forbidden: renewing, reactivating, or extending current_period_end requires a new verified latest_transaction_id';
      end if;
      if v_tx.status <> 'verified' then
        raise exception 'Forbidden: renewing or extending membership requires a verified payment transaction';
      end if;
    end if;
    if new.status in ('cancelled', 'expired', 'paused')
       and new.current_period_end > old.current_period_end then
      raise exception 'Forbidden: % status cannot extend current_period_end beyond already-paid period', new.status;
    end if;
  end if;

  if new.status in ('active', 'grace_period') then
    if v_tx.status <> 'verified' then
      raise exception 'Forbidden: active subscription requires a verified payment_transactions row';
    end if;
    if new.revoked_at is not null then
      raise exception 'Invalid subscription state: active subscription cannot have revoked_at';
    end if;
  elsif new.status = 'cancelled' then
    new.auto_renew := false;
    new.cancelled_at := coalesce(new.cancelled_at, now());
  elsif new.status = 'expired' then
    new.auto_renew := false;
  elsif new.status = 'refunded' then
    new.auto_renew := false;
    new.revoked_at := coalesce(new.revoked_at, now());
    new.revoke_reason := coalesce(new.revoke_reason, 'refunded');
  end if;

  return new;
end;
$$;

create or replace function public.sync_subscription_server(
  p_user_id uuid,
  p_transaction_id uuid,
  p_plan_code text,
  p_provider text,
  p_provider_subscription_id text,
  p_status text,
  p_period_start timestamptz,
  p_period_end timestamptz,
  p_auto_renew boolean default true,
  p_benefits_json jsonb default null
)
returns public.subscriptions
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_user_active boolean;
  v_tx public.payment_transactions%rowtype;
  v_existing public.subscriptions%rowtype;
  v_clean_sub_id text;
  v_clean_status text;
  v_target_status text;
  v_revoke_reason text;
  v_effective_tx_id uuid;
  v_effective_start timestamptz;
  v_effective_end timestamptz;
  v_effective_auto_renew boolean;
  v_result public.subscriptions%rowtype;
begin
  v_clean_sub_id := nullif(btrim(coalesce(p_provider_subscription_id, '')), '');
  v_clean_status := lower(btrim(coalesce(p_status, '')));
  if p_user_id is null or v_clean_sub_id is null or v_clean_status = '' then
    raise exception 'user_id, provider_subscription_id, and status are required';
  end if;
  if p_plan_code is distinct from 'reelgatha_premium_monthly_699' then
    raise exception 'Invalid plan_code: expected reelgatha_premium_monthly_699';
  end if;
  if p_provider not in ('google_play', 'revenuecat', 'razorpay') then
    raise exception 'Unsupported provider: %', coalesce(p_provider, '<null>');
  end if;
  if v_clean_status not in ('active', 'grace_period', 'cancelled', 'expired', 'refunded', 'chargeback', 'paused') then
    raise exception 'Invalid subscription sync status: %', v_clean_status;
  end if;

  v_target_status := case when v_clean_status = 'chargeback' then 'refunded' else v_clean_status end;
  v_revoke_reason := case when v_clean_status in ('refunded', 'chargeback') then v_clean_status else null end;

  select p.is_active into v_user_active from public.profiles p where p.id = p_user_id;
  if v_user_active is not true then
    raise exception 'User profile % not found or inactive', p_user_id;
  end if;

  select * into v_existing from public.subscriptions where provider_subscription_id = v_clean_sub_id for update;
  if not found then
    if v_target_status not in ('active', 'grace_period') then
      raise exception 'Forbidden: cannot create a subscription with status % without an existing verified subscription', v_target_status;
    end if;
    if p_transaction_id is null or p_period_start is null or p_period_end is null or p_period_end <= p_period_start then
      raise exception 'Verified transaction_id and valid period bounds are required';
    end if;

    select * into v_tx from public.payment_transactions where id = p_transaction_id for update;
    if not found or v_tx.user_id <> p_user_id or v_tx.provider is distinct from p_provider
       or v_tx.transaction_type not in ('subscription_initial', 'subscription_renewal')
       or v_tx.series_id is not null or v_tx.currency is distinct from 'INR'
       or v_tx.amount_paise is distinct from 69900 or v_tx.status <> 'verified' then
      raise exception 'Payment transaction % failed membership verification checks', p_transaction_id;
    end if;

    insert into public.subscriptions (
      user_id, plan_code, provider, provider_subscription_id, latest_transaction_id,
      status, price_paise, currency, benefits_json, current_period_start, current_period_end, auto_renew
    ) values (
      p_user_id, 'reelgatha_premium_monthly_699', p_provider, v_clean_sub_id, p_transaction_id,
      v_target_status, 69900, 'INR',
      coalesce(p_benefits_json, '{"ad_free": true, "premium_series": true, "premium_episodes": true, "exclusive_content": true}'::jsonb),
      p_period_start, p_period_end, coalesce(p_auto_renew, true)
    ) returning * into v_result;
    return v_result;
  end if;

  if v_existing.user_id <> p_user_id or v_existing.provider is distinct from p_provider then
    raise exception 'Subscription ownership or provider mismatch';
  end if;
  if v_existing.status = 'refunded' and v_target_status <> 'refunded' then
    raise exception 'Forbidden: refunded subscription cannot transition';
  end if;
  if v_existing.status = 'expired' and v_target_status in ('cancelled', 'paused') then
    raise exception 'Forbidden: expired subscription cannot transition';
  end if;
  if v_existing.status = 'cancelled' and v_target_status = 'paused' then
    raise exception 'Forbidden: cancelled subscription cannot pause';
  end if;

  if p_transaction_id is not null then
    select * into v_tx from public.payment_transactions where id = p_transaction_id for update;
    if not found or v_tx.user_id <> p_user_id or v_tx.provider is distinct from p_provider
       or v_tx.transaction_type not in ('subscription_initial', 'subscription_renewal')
       or v_tx.series_id is not null or v_tx.currency is distinct from 'INR'
       or v_tx.amount_paise is distinct from 69900 then
      raise exception 'Payment transaction % failed validation', p_transaction_id;
    end if;
    v_effective_tx_id := p_transaction_id;
  else
    v_effective_tx_id := v_existing.latest_transaction_id;
  end if;

  if v_effective_tx_id is null then
    raise exception 'Forbidden: subscription lacks verified transaction history';
  end if;

  if v_target_status in ('active', 'grace_period') then
    select * into v_tx from public.payment_transactions where id = v_effective_tx_id;
    if not found or v_tx.status <> 'verified' then
      raise exception 'Membership transaction is not verified';
    end if;
    v_effective_start := coalesce(p_period_start, v_existing.current_period_start);
    v_effective_end := coalesce(p_period_end, v_existing.current_period_end);
    if v_effective_end <= v_effective_start then
      raise exception 'Invalid period bounds';
    end if;
    if (v_existing.status in ('cancelled', 'expired', 'paused') or v_effective_end > v_existing.current_period_end)
       and (p_transaction_id is null or p_transaction_id = v_existing.latest_transaction_id) then
      raise exception 'Forbidden: reactivation/extension requires new verified transaction';
    end if;
    v_effective_auto_renew := coalesce(p_auto_renew, true);
  else
    v_effective_start := v_existing.current_period_start;
    v_effective_end := v_existing.current_period_end;
    if v_target_status = 'cancelled' then
      select * into v_tx from public.payment_transactions where id = v_effective_tx_id;
      if not found or v_tx.status <> 'verified' then
        raise exception 'Forbidden: cannot cancel unverified subscription';
      end if;
    end if;
    v_effective_auto_renew := case when v_target_status in ('cancelled', 'expired', 'refunded') then false else coalesce(p_auto_renew, false) end;
  end if;

  update public.subscriptions
  set plan_code = 'reelgatha_premium_monthly_699',
      latest_transaction_id = v_effective_tx_id,
      status = v_target_status,
      price_paise = 69900,
      benefits_json = coalesce(p_benefits_json, v_existing.benefits_json),
      current_period_start = v_effective_start,
      current_period_end = v_effective_end,
      auto_renew = v_effective_auto_renew,
      cancelled_at = case when v_target_status = 'cancelled' then coalesce(v_existing.cancelled_at, now()) when v_target_status = 'active' then null else v_existing.cancelled_at end,
      revoked_at = case when v_target_status = 'refunded' then coalesce(v_existing.revoked_at, now()) else v_existing.revoked_at end,
      revoke_reason = case when v_target_status = 'refunded' then coalesce(v_existing.revoke_reason, v_revoke_reason, 'refunded') else v_existing.revoke_reason end
  where id = v_existing.id
  returning * into v_result;
  return v_result;
end;
$$;

revoke all on function public.sync_subscription_server(uuid, uuid, text, text, text, text, timestamptz, timestamptz, boolean, jsonb) from public, anon, authenticated;
grant execute on function public.sync_subscription_server(uuid, uuid, text, text, text, text, timestamptz, timestamptz, boolean, jsonb) to service_role;

-- Atomic server-only wallet mutation (prevents negative balance or race conditions)
create or replace function public.apply_wallet_transaction_server(
  p_user_id uuid,
  p_tx_type text,
  p_coins_delta integer,
  p_reference_id text,
  p_description text
)
returns public.wallet_transactions
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_wallet public.wallets%rowtype;
  v_next_balance integer;
  v_tx public.wallet_transactions%rowtype;
begin
  if p_user_id is null or p_coins_delta = 0 or nullif(btrim(coalesce(p_description, '')), '') is null then
    raise exception 'Invalid wallet transaction parameters';
  end if;

  insert into public.wallets (user_id, balance_coins)
  values (p_user_id, 0)
  on conflict (user_id) do nothing;

  select * into v_wallet from public.wallets where user_id = p_user_id for update;
  v_next_balance := v_wallet.balance_coins + p_coins_delta;
  if v_next_balance < 0 then
    raise exception 'Insufficient wallet coin balance';
  end if;

  update public.wallets
  set balance_coins = v_next_balance,
      lifetime_earned_coins = lifetime_earned_coins + case when p_coins_delta > 0 then p_coins_delta else 0 end,
      lifetime_spent_coins = lifetime_spent_coins + case when p_coins_delta < 0 then -p_coins_delta else 0 end
  where user_id = p_user_id;

  insert into public.wallet_transactions (user_id, tx_type, coins_delta, balance_after, reference_id, description)
  values (p_user_id, p_tx_type, p_coins_delta, v_next_balance, p_reference_id, btrim(p_description))
  returning * into v_tx;

  return v_tx;
end;
$$;

revoke all on function public.apply_wallet_transaction_server(uuid, text, integer, text, text) from public, anon, authenticated;
grant execute on function public.apply_wallet_transaction_server(uuid, text, integer, text, text) to service_role;

-- Atomic server-only daily check-in reward (Asia/Kolkata)
create or replace function public.claim_daily_checkin_server(p_user_id uuid)
returns table (coins_awarded integer, balance_after integer, reward_date_ist date)
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_today_ist date;
  v_coins constant integer := 15;
  v_wtx public.wallet_transactions%rowtype;
begin
  if p_user_id is null then
    raise exception 'p_user_id is required';
  end if;
  v_today_ist := (now() at time zone 'Asia/Kolkata')::date;

  if exists (
    select 1 from public.reward_claims rc
    where rc.user_id = p_user_id
      and rc.reward_type = 'daily_checkin'
      and rc.reward_date_ist = v_today_ist
  ) then
    raise exception 'Daily check-in reward already claimed for % (IST)', v_today_ist;
  end if;

  insert into public.reward_claims (user_id, reward_type, reward_date_ist, coins_awarded)
  values (p_user_id, 'daily_checkin', v_today_ist, v_coins);

  v_wtx := public.apply_wallet_transaction_server(
    p_user_id,
    'reward_checkin',
    v_coins,
    'checkin_' || v_today_ist::text,
    'Daily check-in reward (' || v_today_ist::text || ' IST)'
  );

  return query select v_coins, v_wtx.balance_after, v_today_ist;
end;
$$;

revoke all on function public.claim_daily_checkin_server(uuid) from public, anon, authenticated;
grant execute on function public.claim_daily_checkin_server(uuid) to service_role;

-- Atomic coin unlock for eligible locked episodes
create or replace function public.unlock_episode_with_coins_server(
  p_user_id uuid,
  p_series_id uuid,
  p_episode_id uuid,
  p_coin_cost integer default 30
)
returns public.episode_unlocks
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_ep public.episodes%rowtype;
  v_series public.series%rowtype;
  v_unlock public.episode_unlocks%rowtype;
begin
  if p_coin_cost <= 0 then
    raise exception 'Coin cost must be positive';
  end if;
  select * into v_series from public.series where id = p_series_id and publication_status = 'published';
  if not found then
    raise exception 'Published series not found';
  end if;
  select * into v_ep from public.episodes where id = p_episode_id and series_id = p_series_id and publication_status = 'published';
  if not found then
    raise exception 'Published episode not found';
  end if;
  if v_series.is_premium_only or v_ep.access_rule = 'premium_only' then
    raise exception 'Premium-only episodes require membership';
  end if;
  if v_ep.access_rule = 'free' or v_ep.episode_number <= v_series.free_episode_count then
    raise exception 'Episode is already free';
  end if;
  if exists (select 1 from public.episode_unlocks where user_id = p_user_id and episode_id = p_episode_id) then
    raise exception 'Episode is already unlocked';
  end if;

  perform public.apply_wallet_transaction_server(
    p_user_id,
    'episode_unlock_spend',
    -p_coin_cost,
    p_episode_id::text,
    'Unlocked episode ' || v_ep.episode_number::text || ' with coins'
  );

  insert into public.episode_unlocks (user_id, series_id, episode_id, unlock_source)
  values (p_user_id, p_series_id, p_episode_id, 'promo')
  returning * into v_unlock;

  return v_unlock;
end;
$$;

revoke all on function public.unlock_episode_with_coins_server(uuid, uuid, uuid, integer) from public, anon, authenticated;
grant execute on function public.unlock_episode_with_coins_server(uuid, uuid, uuid, integer) to service_role;

-- Provision wallet & referral code alongside auth signup profile provisioning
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
  v_code text;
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

  insert into public.profiles (id, full_name, phone_number, avatar_url, preferred_language)
  values (new.id, v_full_name, v_phone, v_avatar_url, v_lang)
  on conflict (id) do nothing;

  insert into public.wallets (user_id, balance_coins)
  values (new.id, 0)
  on conflict (user_id) do nothing;

  v_code := 'RG' || upper(substr(replace(new.id::text, '-', ''), 1, 8));
  insert into public.user_referral_codes (user_id, referral_code)
  values (new.id, v_code)
  on conflict (user_id) do nothing;

  return new;
end;
$$;

revoke all on function public.handle_new_user() from public, anon, authenticated;

-- Atomic server-only referral code redemption (blocks self-referral and repeat claims)
create or replace function public.redeem_referral_code_server(
  p_referred_user_id uuid,
  p_referral_code text
)
returns public.referrals
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_clean_code text;
  v_referrer_id uuid;
  v_ref public.referrals%rowtype;
begin
  v_clean_code := upper(nullif(btrim(coalesce(p_referral_code, '')), ''));
  if p_referred_user_id is null or v_clean_code is null then
    raise exception 'referred_user_id and referral_code are required';
  end if;

  select urc.user_id into v_referrer_id
  from public.user_referral_codes urc
  where upper(urc.referral_code) = v_clean_code;

  if not found then
    raise exception 'Invalid referral code';
  end if;

  if v_referrer_id = p_referred_user_id then
    raise exception 'Self-referral is not allowed';
  end if;

  if exists (select 1 from public.referrals r where r.referred_user_id = p_referred_user_id) then
    raise exception 'Referral bonus already claimed for this account';
  end if;

  insert into public.referrals (
    referrer_user_id, referred_user_id, referral_code, status, referrer_coins, referred_coins, rewarded_at
  ) values (
    v_referrer_id, p_referred_user_id, v_clean_code, 'rewarded', 50, 25, now()
  ) returning * into v_ref;

  perform public.apply_wallet_transaction_server(
    v_referrer_id,
    'referral_bonus',
    50,
    v_ref.id::text,
    'Referral bonus for inviting user'
  );
  perform public.apply_wallet_transaction_server(
    p_referred_user_id,
    'referral_bonus',
    25,
    v_ref.id::text,
    'Welcome referral bonus (' || v_clean_code || ')'
  );

  return v_ref;
end;
$$;

revoke all on function public.redeem_referral_code_server(uuid, text) from public, anon, authenticated;
grant execute on function public.redeem_referral_code_server(uuid, text) to service_role;
