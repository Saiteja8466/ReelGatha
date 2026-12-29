-- ReelGatha PostgreSQL Additive Migration 0002: Membership & Final Monetization Hardening
-- Extends 202612290001_initial_schema.sql WITHOUT modifying already-applied migration 0001.
-- Covers:
--   1. Subscription lifecycle integrity (latest_transaction_id, revoked_at, revoke_reason)
--   2. ₹2 series_purchase vs ₹699 recurring membership isolation & price verification
--   3. Automatic refund/chargeback cascade from payment_transactions -> subscriptions
--   4. Server-only subscription sync & check RPCs (sync_subscription_server, has_active_membership)
--   5. Updated check_episode_entitlement_server honoring Priority:
--      Free Ep (1-6) -> Active Membership -> Active 24h ₹2 Pass -> Rewarded-Ad Unlock -> Locked
--   6. Auth-scoped read summary (get_my_monetization_state) & lapse sweeper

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

-- Prevents reactivating refunded subscriptions, blocks ₹2 series_purchase
-- transactions from ever activating memberships, and enforces ₹699 INR checks.
create or replace function public.guard_subscription_integrity()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $$
declare
  v_tx public.payment_transactions%rowtype;
begin
  if tg_op = 'UPDATE' then
    if old.status = 'refunded' and new.status in ('active', 'grace_period', 'cancelled') then
      raise exception 'Forbidden: refunded subscription cannot be reactivated; start a new verified subscription';
    end if;
    if new.user_id is distinct from old.user_id then
      raise exception 'Forbidden: subscription user_id cannot be reassigned';
    end if;
  end if;

  if new.currency is distinct from 'INR' then
    raise exception 'Invalid subscription currency: expected INR, got %', coalesce(new.currency, '<null>');
  end if;

  if new.plan_code = 'reelgatha_premium_monthly_699' and new.price_paise is distinct from 69900 then
    raise exception 'Invalid monthly membership price: expected 69900 paise (₹699), got %', new.price_paise;
  end if;

  if new.status in ('active', 'grace_period') and new.latest_transaction_id is null then
    raise exception 'Forbidden: active or grace_period subscription requires a verified latest_transaction_id';
  end if;

  if new.latest_transaction_id is not null then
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

    if v_tx.transaction_type not in ('subscription_initial', 'subscription_renewal') then
      raise exception 'Forbidden: transaction_type % cannot grant a recurring membership', v_tx.transaction_type;
    end if;

    if v_tx.series_id is not null then
      raise exception 'Invalid subscription: subscription transaction must not bind a single series_id';
    end if;

    if v_tx.currency is distinct from 'INR' then
      raise exception 'Invalid subscription transaction currency: expected INR, got %', coalesce(v_tx.currency, '<null>');
    end if;

    if new.status in ('active', 'grace_period') then
      if v_tx.status <> 'verified' then
        raise exception 'Forbidden: active subscription requires a verified payment_transactions row';
      end if;
      if v_tx.amount_paise is distinct from new.price_paise then
        raise exception 'Subscription amount mismatch: expected % paise, got %', new.price_paise, v_tx.amount_paise;
      end if;
    end if;
  end if;

  if new.status in ('active', 'grace_period') and new.revoked_at is not null then
    raise exception 'Invalid subscription state: active subscription cannot have revoked_at';
  end if;

  if new.status = 'cancelled' then
    new.auto_renew := false;
    new.cancelled_at := coalesce(new.cancelled_at, now());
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

-- Checks whether user holds an active, unrevoked, unexpired membership.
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
    where s.user_id = p_user_id
      and p.is_active = true
      and s.revoked_at is null
      and s.status in ('active', 'grace_period', 'cancelled')
      and s.current_period_start <= now()
      and s.current_period_end > now()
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
  v_price_paise integer;
  v_clean_sub_id text;
  v_result public.subscriptions%rowtype;
begin
  v_clean_sub_id := nullif(btrim(coalesce(p_provider_subscription_id, '')), '');
  if p_user_id is null
     or v_clean_sub_id is null
     or nullif(btrim(coalesce(p_plan_code, '')), '') is null
     or p_period_start is null
     or p_period_end is null then
    raise exception 'user_id, plan_code, provider_subscription_id, period_start, and period_end are required';
  end if;

  if p_period_end <= p_period_start then
    raise exception 'Subscription current_period_end must be greater than current_period_start';
  end if;

  select p.is_active
    into v_user_active
  from public.profiles p
  where p.id = p_user_id;

  if v_user_active is not true then
    raise exception 'User profile % not found or inactive', p_user_id;
  end if;

  v_price_paise := case
    when p_plan_code = 'reelgatha_premium_monthly_699' then 69900
    else null
  end;

  if p_status in ('active', 'grace_period') and p_transaction_id is null then
    raise exception 'Verified payment transaction_id is required before activating membership';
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

    if v_tx.transaction_type not in ('subscription_initial', 'subscription_renewal') then
      raise exception 'Transaction % of type % cannot grant membership', p_transaction_id, v_tx.transaction_type;
    end if;

    if v_tx.currency is distinct from 'INR' then
      raise exception 'Invalid subscription currency: expected INR, got %', coalesce(v_tx.currency, '<null>');
    end if;

    v_price_paise := coalesce(v_price_paise, v_tx.amount_paise);

    if p_status in ('active', 'grace_period') and v_tx.status <> 'verified' then
      raise exception 'Payment transaction % must be verified before activating membership', p_transaction_id;
    end if;

    if p_status in ('active', 'grace_period') and v_tx.amount_paise is distinct from v_price_paise then
      raise exception 'Membership payment amount mismatch: expected % paise, got %', v_price_paise, v_tx.amount_paise;
    end if;
  else
    v_price_paise := coalesce(v_price_paise, 69900);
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
    p_plan_code,
    p_provider,
    v_clean_sub_id,
    p_transaction_id,
    p_status,
    v_price_paise,
    'INR',
    coalesce(
      p_benefits_json,
      '{"ad_free": true, "premium_series": true, "premium_episodes": true, "exclusive_content": true}'::jsonb
    ),
    p_period_start,
    p_period_end,
    case when p_status in ('cancelled', 'refunded', 'expired') then false else coalesce(p_auto_renew, true) end,
    case when p_status = 'cancelled' then now() else null end,
    case when p_status = 'refunded' then now() else null end,
    case when p_status = 'refunded' then 'refunded' else null end
  )
  on conflict (provider_subscription_id) do update
  set plan_code = excluded.plan_code,
      latest_transaction_id = coalesce(excluded.latest_transaction_id, public.subscriptions.latest_transaction_id),
      status = excluded.status,
      price_paise = excluded.price_paise,
      benefits_json = excluded.benefits_json,
      current_period_start = excluded.current_period_start,
      current_period_end = excluded.current_period_end,
      auto_renew = excluded.auto_renew,
      cancelled_at = case
        when excluded.status = 'cancelled' then coalesce(public.subscriptions.cancelled_at, now())
        when excluded.status = 'active' then null
        else public.subscriptions.cancelled_at
      end,
      revoked_at = case
        when excluded.status = 'refunded' then coalesce(public.subscriptions.revoked_at, now())
        else public.subscriptions.revoked_at
      end,
      revoke_reason = case
        when excluded.status = 'refunded' then coalesce(public.subscriptions.revoke_reason, 'refunded')
        else public.subscriptions.revoke_reason
      end
  returning * into v_result;

  return v_result;
end;
$$;

revoke all on function public.sync_subscription_server(uuid, uuid, text, text, text, text, timestamptz, timestamptz, boolean, jsonb) from public, anon, authenticated;
grant execute on function public.sync_subscription_server(uuid, uuid, text, text, text, text, timestamptz, timestamptz, boolean, jsonb) to service_role;

-- Updates authoritative episode entitlement check to enforce:
--   1. Free episodes (first 6 unless premium_only; accessible to Guests p_user_id IS NULL)
--   2. Active ₹699 membership (respecting revoked_at and benefits_json flags)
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

  -- Priority 2: Active optional ₹699 membership (respects expiry, revocation, and benefits_json)
  select s.current_period_end
    into v_sub_end
  from public.subscriptions s
  where s.user_id = p_user_id
    and s.revoked_at is null
    and s.status in ('active', 'grace_period', 'cancelled')
    and s.current_period_start <= now()
    and s.current_period_end > now()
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
-- Strictly uses auth.uid(); returns NULL when unauthenticated (Guest Mode).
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
          where s.user_id = auth.uid()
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
