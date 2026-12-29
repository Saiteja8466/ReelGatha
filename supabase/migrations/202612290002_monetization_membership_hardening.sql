-- ReelGatha PostgreSQL Additive Migration 0002: Membership & Final Monetization Hardening
-- Extends 202612290001_initial_schema.sql WITHOUT modifying already-applied migration 0001.
-- Covers:
--   1. Subscription lifecycle integrity (latest_transaction_id, revoked_at, revoke_reason)
--   2. Strict plan_code ('reelgatha_premium_monthly_699'), ₹699 (69900 paise) INR, and provider matching
--   3. Strict status transition validation preventing phantom cancelled memberships or unverified period extensions
--   4. ₹2 series_purchase vs ₹699 recurring membership isolation
--   5. Automatic refund/chargeback cascade from payment_transactions -> subscriptions
--   6. Server-only sync & entitlement RPCs (sync_subscription_server, has_active_membership, check_episode_entitlement_server)
--   7. Auth-scoped summary (get_my_monetization_state) & lapse sweeper

-- ============================================================================
-- 1. SUBSCRIPTIONS LIFECYCLE COLUMNS, INDEX & CONSTRAINTS
-- ============================================================================

alter table public.subscriptions
  add column if not exists latest_transaction_id uuid references public.payment_transactions(id) on delete restrict,
  add column if not exists revoked_at timestamptz,
  add column if not exists revoke_reason text;

create unique index if not exists idx_subscriptions_latest_tx_unique
  on public.subscriptions (latest_transaction_id)
  where latest_transaction_id is not null;

create index if not exists idx_subscriptions_active_valid
  on public.subscriptions (user_id, current_period_end desc)
  where status in ('active', 'grace_period', 'cancelled') and revoked_at is null;

alter table public.subscriptions
  drop constraint if exists chk_subscriptions_refund_revoked_at;
alter table public.subscriptions
  add constraint chk_subscriptions_refund_revoked_at
  check (status <> 'refunded' or revoked_at is not null);

-- ============================================================================
-- 2. SUBSCRIPTION INTEGRITY TRIGGER & REFUND/CHARGEBACK CASCADE
-- ============================================================================

-- Enforces exact plan_code ('reelgatha_premium_monthly_699'), 69900 paise INR,
-- provider matching against payment_transactions, blocking ₹2 series_purchase
-- transactions, requiring verified initial payment before any subscription creation,
-- and validating legal subscription status transitions.
create or replace function public.guard_subscription_integrity()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $$
declare
  v_tx public.payment_transactions%rowtype;
begin
  -- Strict currency, plan code, and ₹699 price validation
  if new.currency is distinct from 'INR' then
    raise exception 'Invalid subscription currency: expected INR, got %', coalesce(new.currency, '<null>');
  end if;

  if new.plan_code is distinct from 'reelgatha_premium_monthly_699' then
    raise exception 'Invalid plan_code: expected reelgatha_premium_monthly_699, got %', coalesce(new.plan_code, '<null>');
  end if;

  if new.price_paise is distinct from 69900 then
    raise exception 'Invalid monthly membership price: expected 69900 paise (₹699), got %', new.price_paise;
  end if;

  if new.provider not in ('google_play', 'revenuecat') then
    raise exception 'Unsupported subscription provider: %', coalesce(new.provider, '<null>');
  end if;

  -- Every subscription record (including cancelled/expired history) must be
  -- backed by a verified subscription payment transaction.
  if new.latest_transaction_id is null then
    raise exception 'Forbidden: subscription requires a verified latest_transaction_id';
  end if;

  select *
    into v_tx
  from public.payment_transactions
  where id = new.latest_transaction_id;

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

  if v_tx.currency is distinct from 'INR' then
    raise exception 'Invalid subscription transaction currency: expected INR, got %', coalesce(v_tx.currency, '<null>');
  end if;

  if v_tx.amount_paise is distinct from 69900 then
    raise exception 'Subscription amount mismatch: expected 69900 paise (₹699), got %', v_tx.amount_paise;
  end if;

  if tg_op = 'INSERT' then
    -- Prevent inserting a pre-cancelled, expired, paused, or refunded membership row
    -- without an already-verified prior active subscription lifecycle.
    if new.status not in ('active', 'grace_period') then
      raise exception 'Forbidden: new subscription must be created in active or grace_period state after payment verification, got %', new.status;
    end if;
    if v_tx.status <> 'verified' then
      raise exception 'Forbidden: creating a subscription requires a verified payment_transactions row';
    end if;
  elsif tg_op = 'UPDATE' then
    if new.user_id is distinct from old.user_id then
      raise exception 'Forbidden: subscription user_id cannot be reassigned';
    end if;

    if new.provider is distinct from old.provider then
      raise exception 'Forbidden: subscription provider cannot change from % to %', old.provider, new.provider;
    end if;

    -- Legal status transition matrix
    if old.status = 'refunded' and new.status <> 'refunded' then
      raise exception 'Forbidden: refunded subscription cannot transition to %', new.status;
    elsif old.status = 'expired' and new.status in ('cancelled', 'paused') then
      raise exception 'Forbidden: expired subscription cannot transition to %', new.status;
    elsif old.status = 'cancelled' and new.status = 'paused' then
      raise exception 'Forbidden: cancelled subscription cannot transition to paused';
    end if;

    -- Reactivating/renewing out of cancelled/expired/paused or extending period
    -- requires a NEW verified payment transaction.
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

    -- Voluntary cancellation, expiration, or pause cannot extend the already-paid period.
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
    -- Retains access only until already-paid current_period_end; never renews automatically.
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

drop trigger if exists trg_subscriptions_integrity on public.subscriptions;
create trigger trg_subscriptions_integrity
  before insert or update on public.subscriptions
  for each row execute function public.guard_subscription_integrity();

-- Automatically revokes linked subscriptions when Google Play / RevenueCat
-- records a refund or chargeback on a subscription payment transaction.
create or replace function public.sync_subscription_refund()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
begin
  if new.status in ('refunded', 'chargeback')
     and old.status is distinct from new.status
     and new.transaction_type in ('subscription_initial', 'subscription_renewal') then
    update public.subscriptions
    set status = 'refunded',
        auto_renew = false,
        revoked_at = coalesce(revoked_at, now()),
        revoke_reason = coalesce(revoke_reason, new.status)
    where latest_transaction_id = new.id
      and status <> 'refunded';
  end if;
  return new;
end;
$$;

revoke all on function public.sync_subscription_refund() from public, anon, authenticated;

drop trigger if exists trg_payment_transactions_sub_refund_sync on public.payment_transactions;
create trigger trg_payment_transactions_sub_refund_sync
  after update of status on public.payment_transactions
  for each row execute function public.sync_subscription_refund();

-- ============================================================================
-- 3. SERVER-ONLY MEMBERSHIP CHECK, SYNC & ENTITLEMENT PRIORITY RPCS
-- ============================================================================

-- Checks whether user holds an active, unrevoked, unexpired, verified ₹699 membership.
create or replace function public.has_active_membership(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, public
as $$
  select exists (
    select 1
    from public.subscriptions s
    join public.profiles p on p.id = s.user_id
    join public.payment_transactions pt on pt.id = s.latest_transaction_id
    where s.user_id = p_user_id
      and p.is_active = true
      and s.plan_code = 'reelgatha_premium_monthly_699'
      and s.price_paise = 69900
      and s.currency = 'INR'
      and s.revoked_at is null
      and s.status in ('active', 'grace_period', 'cancelled')
      and s.current_period_start <= now()
      and s.current_period_end > now()
      and pt.user_id = s.user_id
      and pt.provider = s.provider
      and pt.transaction_type in ('subscription_initial', 'subscription_renewal')
      and pt.currency = 'INR'
      and pt.amount_paise = 69900
      and pt.series_id is null
      and pt.status = 'verified'
  );
$$;

revoke all on function public.has_active_membership(uuid) from public, anon, authenticated;
grant execute on function public.has_active_membership(uuid) to service_role;

-- Trusted Edge Function RPC to synchronize verified ₹699 monthly subscriptions,
-- renewals, voluntary cancellations, expirations, pauses, refunds & chargebacks.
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

  if p_user_id is null
     or v_clean_sub_id is null
     or v_clean_status = '' then
    raise exception 'user_id, provider_subscription_id, and status are required';
  end if;

  -- Require exact monthly membership plan code
  if p_plan_code is distinct from 'reelgatha_premium_monthly_699' then
    raise exception 'Invalid plan_code: expected reelgatha_premium_monthly_699, got %',
      coalesce(p_plan_code, '<null>');
  end if;

  if p_provider not in ('google_play', 'revenuecat') then
    raise exception 'Unsupported provider: %', coalesce(p_provider, '<null>');
  end if;

  if v_clean_status not in (
    'active',
    'grace_period',
    'cancelled',
    'expired',
    'refunded',
    'chargeback',
    'paused'
  ) then
    raise exception 'Invalid subscription sync status: %', v_clean_status;
  end if;

  v_target_status := case
    when v_clean_status = 'chargeback' then 'refunded'
    else v_clean_status
  end;
  v_revoke_reason := case
    when v_clean_status in ('refunded', 'chargeback') then v_clean_status
    else null
  end;

  select p.is_active
    into v_user_active
  from public.profiles p
  where p.id = p_user_id;

  if v_user_active is not true then
    raise exception 'User profile % not found or inactive', p_user_id;
  end if;

  select *
    into v_existing
  from public.subscriptions
  where provider_subscription_id = v_clean_sub_id
  for update;

  if not found then
    -- Brand-new subscription must be backed by a verified ₹699 payment transaction
    -- and cannot be born in cancelled, expired, paused, or refunded state.
    if v_target_status not in ('active', 'grace_period') then
      raise exception 'Forbidden: cannot create a subscription with status % without an existing verified subscription',
        v_target_status;
    end if;

    if p_transaction_id is null then
      raise exception 'Verified payment transaction_id is required before creating membership';
    end if;

    if p_period_start is null or p_period_end is null or p_period_end <= p_period_start then
      raise exception 'Valid current_period_start and current_period_end (> start) are required';
    end if;

    select *
      into v_tx
    from public.payment_transactions
    where id = p_transaction_id
    for update;

    if not found then
      raise exception 'Payment transaction % not found', p_transaction_id;
    end if;

    if v_tx.user_id <> p_user_id then
      raise exception 'Transaction ownership mismatch';
    end if;

    if v_tx.provider is distinct from p_provider then
      raise exception 'Provider mismatch: subscription provider % does not match transaction provider %',
        p_provider, v_tx.provider;
    end if;

    if v_tx.transaction_type not in ('subscription_initial', 'subscription_renewal') then
      raise exception 'Forbidden: transaction % of type % cannot activate ₹699 membership',
        p_transaction_id, v_tx.transaction_type;
    end if;

    if v_tx.series_id is not null then
      raise exception 'Forbidden: transaction % binds a single series and cannot activate membership',
        p_transaction_id;
    end if;

    if v_tx.currency is distinct from 'INR' then
      raise exception 'Invalid subscription currency: expected INR, got %', coalesce(v_tx.currency, '<null>');
    end if;

    if v_tx.amount_paise is distinct from 69900 then
      raise exception 'Membership payment amount mismatch: expected 69900 paise (₹699), got %', v_tx.amount_paise;
    end if;

    if v_tx.status <> 'verified' then
      raise exception 'Payment transaction % must be verified before activating membership', p_transaction_id;
    end if;

    insert into public.subscriptions (
      user_id,
      plan_code,
      provider,
      provider_subscription_id,
      latest_transaction_id,
      status,
      price_paise,
      currency,
      benefits_json,
      current_period_start,
      current_period_end,
      auto_renew,
      cancelled_at,
      revoked_at,
      revoke_reason
    )
    values (
      p_user_id,
      'reelgatha_premium_monthly_699',
      p_provider,
      v_clean_sub_id,
      p_transaction_id,
      v_target_status,
      69900,
      'INR',
      coalesce(
        p_benefits_json,
        '{"ad_free": true, "premium_series": true, "premium_episodes": true, "exclusive_content": true}'::jsonb
      ),
      p_period_start,
      p_period_end,
      coalesce(p_auto_renew, true),
      null,
      null,
      null
    )
    returning * into v_result;

    return v_result;
  end if;

  -- Existing subscription path: enforce ownership, provider match, and valid transitions
  if v_existing.user_id <> p_user_id then
    raise exception 'Subscription ownership mismatch';
  end if;

  if v_existing.provider is distinct from p_provider then
    raise exception 'Provider mismatch: subscription belongs to %, got %', v_existing.provider, p_provider;
  end if;

  if v_existing.status = 'refunded' and v_target_status <> 'refunded' then
    raise exception 'Forbidden: refunded subscription cannot transition to %', v_target_status;
  end if;

  if v_existing.status = 'expired' and v_target_status in ('cancelled', 'paused') then
    raise exception 'Forbidden: expired subscription cannot transition to %', v_target_status;
  end if;

  if v_existing.status = 'cancelled' and v_target_status = 'paused' then
    raise exception 'Forbidden: cancelled subscription cannot transition to paused';
  end if;

  if p_transaction_id is not null then
    select *
      into v_tx
    from public.payment_transactions
    where id = p_transaction_id
    for update;

    if not found then
      raise exception 'Payment transaction % not found', p_transaction_id;
    end if;

    if v_tx.user_id <> p_user_id then
      raise exception 'Transaction ownership mismatch';
    end if;

    if v_tx.provider is distinct from p_provider then
      raise exception 'Provider mismatch: subscription provider % does not match transaction provider %',
        p_provider, v_tx.provider;
    end if;

    if v_tx.transaction_type not in ('subscription_initial', 'subscription_renewal') then
      raise exception 'Forbidden: transaction % of type % cannot grant membership',
        p_transaction_id, v_tx.transaction_type;
    end if;

    if v_tx.series_id is not null then
      raise exception 'Forbidden: single-series transaction % cannot update membership', p_transaction_id;
    end if;

    if v_tx.currency is distinct from 'INR' then
      raise exception 'Invalid subscription currency: expected INR, got %', coalesce(v_tx.currency, '<null>');
    end if;

    if v_tx.amount_paise is distinct from 69900 then
      raise exception 'Membership payment amount mismatch: expected 69900 paise (₹699), got %', v_tx.amount_paise;
    end if;

    v_effective_tx_id := p_transaction_id;
  else
    v_effective_tx_id := v_existing.latest_transaction_id;
  end if;

  if v_effective_tx_id is null then
    raise exception 'Forbidden: subscription has no verified transaction history';
  end if;

  -- Active/grace_period transitions and any extension beyond current_period_end
  -- require an explicit verified transaction.
  if v_target_status in ('active', 'grace_period') then
    if p_transaction_id is not null then
      if v_tx.status <> 'verified' then
        raise exception 'Payment transaction % must be verified before activating/renewing membership', p_transaction_id;
      end if;
    else
      select *
        into v_tx
      from public.payment_transactions
      where id = v_effective_tx_id;

      if not found or v_tx.status <> 'verified' then
        raise exception 'Existing transaction % is not verified', v_effective_tx_id;
      end if;
    end if;

    if p_period_start is not null and p_period_end is not null then
      if p_period_end <= p_period_start then
        raise exception 'Subscription current_period_end must be greater than current_period_start';
      end if;
      v_effective_start := p_period_start;
      v_effective_end := p_period_end;
    else
      v_effective_start := v_existing.current_period_start;
      v_effective_end := v_existing.current_period_end;
    end if;

    -- Require a new verified transaction if reactivating from terminal/non-active states
    -- or extending the billing period beyond the already-paid period_end.
    if (
      v_existing.status in ('cancelled', 'expired', 'paused')
      or v_effective_end > v_existing.current_period_end
    ) and (
      p_transaction_id is null or p_transaction_id = v_existing.latest_transaction_id
    ) then
      raise exception 'Forbidden: reactivating or extending membership requires a new verified payment transaction';
    end if;

    v_effective_auto_renew := coalesce(p_auto_renew, true);
  else
    -- Voluntary cancellation, expiration, pause, or refund/chargeback preserves
    -- the already-paid billing window (cannot extend current_period_end).
    v_effective_start := v_existing.current_period_start;
    v_effective_end := v_existing.current_period_end;

    -- Verify underlying payment wasn't unpaid/pending if entering cancelled state
    if v_target_status = 'cancelled' then
      select *
        into v_tx
      from public.payment_transactions
      where id = v_effective_tx_id;

      if not found or v_tx.status <> 'verified' then
        raise exception 'Forbidden: cannot cancel unverified subscription without verified payment history';
      end if;
    end if;

    v_effective_auto_renew := case
      when v_target_status in ('cancelled', 'expired', 'refunded') then false
      else coalesce(p_auto_renew, false)
    end;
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
      cancelled_at = case
        when v_target_status = 'cancelled' then coalesce(v_existing.cancelled_at, now())
        when v_target_status = 'active' then null
        else v_existing.cancelled_at
      end,
      revoked_at = case
        when v_target_status = 'refunded' then coalesce(v_existing.revoked_at, now())
        else v_existing.revoked_at
      end,
      revoke_reason = case
        when v_target_status = 'refunded' then coalesce(v_existing.revoke_reason, v_revoke_reason, 'refunded')
        else v_existing.revoke_reason
      end
  where id = v_existing.id
  returning * into v_result;

  return v_result;
end;
$$;

revoke all on function public.sync_subscription_server(uuid, uuid, text, text, text, text, timestamptz, timestamptz, boolean, jsonb) from public, anon, authenticated;
grant execute on function public.sync_subscription_server(uuid, uuid, text, text, text, text, timestamptz, timestamptz, boolean, jsonb) to service_role;

-- Updates authoritative episode entitlement check to enforce:
--   1. Free episodes (first 6 unless premium_only; accessible to Guests p_user_id IS NULL)
--   2. Active verified ₹699 membership (respecting plan_code, provider match, revoked_at, and benefits_json)
--   3. Active 24h ₹2 series purchase (non-premium-only series/episodes)
--   4. Existing rewarded-ad episode unlock (non-premium-only series/episodes)
--   5. Locked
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

  -- Priority 1: Free episodes (first 6 unless marked premium_only)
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

  -- Priority 2: Active verified ₹699 membership (cancelled retains access only until paid current_period_end)
  select s.current_period_end
    into v_sub_end
  from public.subscriptions s
  join public.payment_transactions pt on pt.id = s.latest_transaction_id
  where s.user_id = p_user_id
    and s.plan_code = 'reelgatha_premium_monthly_699'
    and s.price_paise = 69900
    and s.currency = 'INR'
    and s.revoked_at is null
    and s.status in ('active', 'grace_period', 'cancelled')
    and s.current_period_start <= now()
    and s.current_period_end > now()
    and pt.user_id = s.user_id
    and pt.provider = s.provider
    and pt.transaction_type in ('subscription_initial', 'subscription_renewal')
    and pt.currency = 'INR'
    and pt.amount_paise = 69900
    and pt.series_id is null
    and pt.status = 'verified'
    and coalesce((s.benefits_json ->> 'premium_episodes')::boolean, false) = true
    and (
      not v_series.is_premium_only
      or coalesce((s.benefits_json ->> 'premium_series')::boolean, false) = true
    )
    and (
      v_ep.access_rule <> 'premium_only'
      or coalesce((s.benefits_json ->> 'exclusive_content')::boolean, true) = true
    )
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

  -- Priority 3: Active 24-hour ₹2 series purchase (must be unrevoked, unexpired, payment-verified)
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

  -- Priority 4: Existing rewarded-ad episode unlock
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

-- Optional scheduled sweeper to transition expired active rows cleanly.
-- Real-time entitlement checks already compare expires_at / current_period_end > now().
create or replace function public.expire_lapsed_entitlements_server()
returns table (
  expired_series_passes integer,
  expired_subscriptions integer
)
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_passes integer := 0;
  v_subs integer := 0;
begin
  update public.series_purchases
  set status = 'expired'
  where status = 'active'
    and revoked_at is null
    and expires_at <= now();
  get diagnostics v_passes = row_count;

  update public.subscriptions
  set status = 'expired',
      auto_renew = false
  where status in ('active', 'grace_period', 'cancelled')
    and revoked_at is null
    and current_period_end <= now();
  get diagnostics v_subs = row_count;

  return query select v_passes, v_subs;
end;
$$;

revoke all on function public.expire_lapsed_entitlements_server() from public, anon, authenticated;
grant execute on function public.expire_lapsed_entitlements_server() to service_role;

-- Safe caller-scoped monetization snapshot for authenticated mobile UI hydration.
-- Strictly uses auth.uid(); returns NULL when unauthenticated (Guest Mode) and only
-- includes verified ₹699 memberships and verified active 24h passes.
create or replace function public.get_my_monetization_state()
returns jsonb
language sql
stable
security definer
set search_path = pg_catalog, public
as $$
  select case
    when auth.uid() is null then null
    else jsonb_build_object(
      'remaining_ad_unlocks_today', public.get_remaining_ad_unlocks_ist(),
      'quota_date_ist', (now() at time zone 'Asia/Kolkata')::date,
      'active_membership', (
        select to_jsonb(sub_row)
        from (
          select
            s.id,
            s.plan_code,
            s.provider,
            s.status,
            s.price_paise,
            s.currency,
            s.benefits_json,
            s.current_period_start,
            s.current_period_end,
            s.auto_renew,
            s.cancelled_at
          from public.subscriptions s
          join public.payment_transactions pt on pt.id = s.latest_transaction_id
          where s.user_id = auth.uid()
            and s.plan_code = 'reelgatha_premium_monthly_699'
            and s.price_paise = 69900
            and pt.user_id = s.user_id
            and pt.provider = s.provider
            and pt.transaction_type in ('subscription_initial', 'subscription_renewal')
            and pt.amount_paise = 69900
            and pt.currency = 'INR'
            and pt.status = 'verified'
          order by s.current_period_end desc
          limit 1
        ) sub_row
      ),
      'active_series_passes', coalesce((
        select jsonb_agg(
          jsonb_build_object(
            'id', sp.id,
            'series_id', sp.series_id,
            'transaction_id', sp.transaction_id,
            'purchased_at', sp.purchased_at,
            'expires_at', sp.expires_at,
            'status', sp.status
          )
          order by sp.expires_at desc
        )
        from public.series_purchases sp
        join public.payment_transactions pt on pt.id = sp.transaction_id
        where sp.user_id = auth.uid()
          and sp.status = 'active'
          and sp.revoked_at is null
          and sp.purchased_at <= now()
          and sp.expires_at > now()
          and pt.status = 'verified'
      ), '[]'::jsonb),
      'unlocked_episode_ids', coalesce((
        select jsonb_agg(eu.episode_id)
        from public.episode_unlocks eu
        where eu.user_id = auth.uid()
      ), '[]'::jsonb)
    )
  end;
$$;

revoke all on function public.get_my_monetization_state() from public, anon;
grant execute on function public.get_my_monetization_state() to authenticated, service_role;
