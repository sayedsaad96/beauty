-- P1-04, P1-05, P1-06, P1-07: Monetization & Promotion P1 backends (all flag-gated OFF).
-- No Commerce entities. Billing-gated flags & CHECK constraints remain untouched.

-- ============================================================================
-- P1-04: Commission ledger and disputes (FR-BO12, FR-M03, AT-19, OD-14)
-- ============================================================================
create table public.fee_ledger (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid not null references public.brands(id),
  booking_id uuid not null unique references public.service_bookings(id),
  fee_policy_version text not null check (btrim(fee_policy_version) <> ''),
  booking_origin text not null,
  customer_relationship text not null,
  attribution_confidence text not null,
  fee_amount_egp numeric(10, 2) not null check (fee_amount_egp >= 0),
  ledger_status text not null check (ledger_status in ('RECORDED', 'DISPUTED', 'WAIVED', 'SETTLED')),
  created_at timestamptz not null default clock_timestamp()
);

create index fee_ledger_brand_idx on public.fee_ledger(brand_id);

create table public.fee_ledger_disputes (
  id uuid primary key default gen_random_uuid(),
  fee_ledger_id uuid not null references public.fee_ledger(id) on delete cascade,
  brand_id uuid not null references public.brands(id),
  opened_by uuid not null references public.profiles(user_id),
  reason_text text not null check (btrim(reason_text) <> '' and char_length(reason_text) <= 500),
  dispute_status text not null default 'OPEN' check (dispute_status in ('OPEN', 'RESOLVED_WAIVED', 'RESOLVED_UPHELD')),
  created_at timestamptz not null default clock_timestamp()
);

create index fee_ledger_disputes_ledger_idx on public.fee_ledger_disputes(fee_ledger_id);
create index fee_ledger_disputes_brand_idx on public.fee_ledger_disputes(brand_id);
create index fee_ledger_disputes_opened_by_idx on public.fee_ledger_disputes(opened_by);

alter table public.fee_ledger enable row level security;
alter table public.fee_ledger_disputes enable row level security;
revoke all on public.fee_ledger, public.fee_ledger_disputes
  from public, anon, authenticated, service_role, edge_command, edge_verification;

create function authz._my_fee_ledger()
returns table (
  id uuid,
  brand_id uuid,
  booking_id uuid,
  fee_policy_version text,
  fee_amount_egp numeric,
  ledger_status text,
  created_at timestamptz
)
language sql stable security definer set search_path = '' as $$
  select f.id, f.brand_id, f.booking_id, f.fee_policy_version, f.fee_amount_egp, f.ledger_status, f.created_at
  from public.fee_ledger f
  where authz.auth_brand_role(f.brand_id) = 'OWNER';
$$;

revoke all on function authz._my_fee_ledger()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._my_fee_ledger() to authenticated;

create or replace view public.v_my_fee_ledger
with (security_invoker = true, security_barrier = true) as
  select * from authz._my_fee_ledger();

revoke all on public.v_my_fee_ledger
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant select on public.v_my_fee_ledger to authenticated;

create function command.p1_record_commission_entry(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'commission.recordEntry';
  actor uuid := command._require_admin(scope, 'GRANTS_MANAGE', true);
  p jsonb := req->'payload';
  req_id uuid := (req->>'request_id')::uuid;
  idem uuid := (req->>'idempotency_key')::uuid;
  target_booking uuid := (req->>'aggregate_id')::uuid;
  booking_row public.service_bookings;
  confidence text := upper(btrim(coalesce(p->>'attribution_confidence', 'UNKNOWN')));
  policy_accepted boolean := coalesce((p->>'fee_policy_accepted')::boolean, false);
  policy_ver text := btrim(coalesce(p->>'fee_policy_version', ''));
  fee_amount numeric(10, 2) := coalesce((p->>'fee_amount_egp')::numeric, 0);
  entry_id uuid;
  audit_id uuid;
  replay jsonb;
begin
  if not command._flag_enabled('MARKETPLACE_COMMISSION') then
    perform public.raise_command_error('FEATURE_DISABLED', 'MARKETPLACE_COMMISSION_DISABLED');
  end if;
  if target_booking is null or fee_amount < 0 then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_COMMISSION_REQUEST');
  end if;

  replay := command._idempotency_begin(actor, scope, idem,
    encode(sha256(convert_to(p::text, 'UTF8')), 'hex'));
  if replay is not null then return replay; end if;

  select * into booking_row from public.service_bookings where id = target_booking;
  if not found then
    perform public.raise_command_error('NOT_FOUND', 'BOOKING_NOT_FOUND');
  end if;

  -- Eligibility matrix: MARKETPLACE_DISCOVERY + NEW + HIGH/MEDIUM + accepted policy only.
  if booking_row.booking_origin <> 'MARKETPLACE_DISCOVERY'
    or booking_row.customer_relationship <> 'NEW'
    or confidence not in ('HIGH', 'MEDIUM')
    or not policy_accepted
    or policy_ver = '' then
    audit_id := command._audit(
      req_id, actor, 'ADMIN', scope, 'service_booking', target_booking,
      'NO_FEE_ELIGIBLE', null, null,
      jsonb_build_object(
        'booking_origin', booking_row.booking_origin,
        'customer_relationship', booking_row.customer_relationship,
        'attribution_confidence', confidence,
        'fee_policy_accepted', policy_accepted
      )
    );
    replay := jsonb_build_object(
      'request_id', req_id,
      'entity_id', target_booking,
      'state', 'NO_FEE_ELIGIBLE',
      'version', 1,
      'next_action', null,
      'audit_event_id', audit_id
    );
    perform command._idempotency_end(actor, scope, idem, replay);
    return replay;
  end if;

  insert into public.fee_ledger(
    brand_id, booking_id, fee_policy_version, booking_origin,
    customer_relationship, attribution_confidence, fee_amount_egp, ledger_status
  ) values (
    booking_row.brand_id, booking_row.id, policy_ver, booking_row.booking_origin,
    booking_row.customer_relationship, confidence, fee_amount, 'RECORDED'
  ) returning id into entry_id;

  audit_id := command._audit(
    req_id, actor, 'ADMIN', scope, 'fee_ledger', entry_id,
    null, null, null,
    jsonb_build_object('booking_id', booking_row.id, 'fee_amount_egp', fee_amount, 'policy_version', policy_ver)
  );
  replay := jsonb_build_object(
    'request_id', req_id,
    'entity_id', entry_id,
    'state', 'RECORDED',
    'version', 1,
    'next_action', null,
    'audit_event_id', audit_id
  );
  perform command._idempotency_end(actor, scope, idem, replay);
  return replay;
end;
$$;

create function command.p1_open_commission_dispute(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'commission.openDispute';
  actor uuid := command._require_authenticated_actor(scope);
  p jsonb := req->'payload';
  req_id uuid := (req->>'request_id')::uuid;
  idem uuid := (req->>'idempotency_key')::uuid;
  ledger_id uuid := (req->>'aggregate_id')::uuid;
  reason text := btrim(coalesce(p->>'reason_text', ''));
  ledger_row public.fee_ledger;
  dispute_id uuid;
  audit_id uuid;
  replay jsonb;
begin
  if not command._flag_enabled('MARKETPLACE_COMMISSION') then
    perform public.raise_command_error('FEATURE_DISABLED', 'MARKETPLACE_COMMISSION_DISABLED');
  end if;
  if ledger_id is null or reason = '' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_COMMISSION_DISPUTE');
  end if;

  replay := command._idempotency_begin(actor, scope, idem,
    encode(sha256(convert_to(p::text, 'UTF8')), 'hex'));
  if replay is not null then return replay; end if;

  select * into ledger_row from public.fee_ledger where id = ledger_id for update;
  if not found then
    perform public.raise_command_error('NOT_FOUND', 'FEE_LEDGER_NOT_FOUND');
  end if;
  if authz.auth_brand_role(ledger_row.brand_id) <> 'OWNER' then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'BRAND_OWNER_REQUIRED');
  end if;

  insert into public.fee_ledger_disputes(fee_ledger_id, brand_id, opened_by, reason_text)
  values (ledger_row.id, ledger_row.brand_id, actor, reason)
  returning id into dispute_id;

  update public.fee_ledger set ledger_status = 'DISPUTED' where id = ledger_row.id;

  audit_id := command._audit(
    req_id, actor, 'USER', scope, 'fee_ledger_dispute', dispute_id,
    null, reason, null,
    jsonb_build_object('fee_ledger_id', ledger_row.id, 'dispute_status', 'OPEN')
  );
  replay := jsonb_build_object(
    'request_id', req_id,
    'entity_id', dispute_id,
    'state', 'DISPUTED',
    'version', 1,
    'next_action', 'ops_review',
    'audit_event_id', audit_id
  );
  perform command._idempotency_end(actor, scope, idem, replay);
  return replay;
end;
$$;

-- ============================================================================
-- P1-05: Paid digital subscriptions (FR-M02, AT-45, AT-46 P1 part, OD-13)
-- ============================================================================
create table public.paid_subscription_receipts (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid not null references public.brands(id),
  billing_channel text not null check (billing_channel in ('GOOGLE_PLAY', 'EXTERNAL_APPROVED')),
  store_tx_ref text not null unique check (btrim(store_tx_ref) <> ''),
  plan_code text not null check (btrim(plan_code) <> ''),
  receipt_state text not null check (receipt_state in ('ACTIVE', 'RESTORE_PENDING', 'CANCELLED', 'REFUNDED')),
  net_amount_egp numeric(10, 2) not null check (net_amount_egp >= 0),
  tax_amount_egp numeric(10, 2) not null check (tax_amount_egp >= 0),
  verified_until timestamptz,
  verified_at timestamptz,
  created_at timestamptz not null default clock_timestamp()
);

create index paid_subscription_receipts_brand_idx on public.paid_subscription_receipts(brand_id);

alter table public.paid_subscription_receipts enable row level security;
revoke all on public.paid_subscription_receipts
  from public, anon, authenticated, service_role, edge_command, edge_verification;

create function private.resolve_brand_entitlement_precedence(p_brand_id uuid)
returns text
language sql stable set search_path = '' as $$
  select case
    when exists (
      select 1 from public.paid_subscription_receipts r
      where r.brand_id = p_brand_id
        and r.receipt_state = 'ACTIVE'
        and r.verified_until > clock_timestamp()
    ) then 'PAID_VERIFIED'
    when exists (
      select 1 from public.promotion_grants g
      where g.target_type = 'BRAND'
        and g.target_id = p_brand_id
        and g.grant_status = 'ACTIVE'
        and g.starts_at <= clock_timestamp()
        and g.expires_at > clock_timestamp()
    ) then 'PROMO_GRANT'
    else 'FREE'
  end;
$$;

create function command.p1_verify_subscription_receipt(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'subscription.verifyReceipt';
  actor uuid := command._require_authenticated_actor(scope);
  p jsonb := req->'payload';
  req_id uuid := (req->>'request_id')::uuid;
  idem uuid := (req->>'idempotency_key')::uuid;
  target_brand uuid := (req->>'aggregate_id')::uuid;
  tx_ref text := btrim(coalesce(p->>'store_tx_ref', ''));
  channel text := btrim(coalesce(p->>'billing_channel', 'GOOGLE_PLAY'));
  plan_code_val text := btrim(coalesce(p->>'plan_code', 'PRO'));
  next_state text := btrim(coalesce(p->>'receipt_state', 'ACTIVE'));
  net_amt numeric(10, 2) := coalesce((p->>'net_amount_egp')::numeric, 0);
  tax_amt numeric(10, 2) := coalesce((p->>'tax_amount_egp')::numeric, 0);
  valid_until timestamptz := (p->>'verified_until')::timestamptz;
  receipt_id uuid;
  audit_id uuid;
  replay jsonb;
begin
  if not command._flag_enabled('PAID_SUBSCRIPTIONS') or not private.billing_is_approved() then
    perform public.raise_command_error('FEATURE_DISABLED', 'PAID_SUBSCRIPTIONS_DISABLED');
  end if;
  if target_brand is null or tx_ref = '' or net_amt < 0 or tax_amt < 0
    or channel not in ('GOOGLE_PLAY', 'EXTERNAL_APPROVED')
    or next_state not in ('ACTIVE', 'RESTORE_PENDING', 'CANCELLED', 'REFUNDED') then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_SUBSCRIPTION_RECEIPT');
  end if;
  if authz.auth_brand_role(target_brand) <> 'OWNER' then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'BRAND_OWNER_REQUIRED');
  end if;

  replay := command._idempotency_begin(actor, scope, idem,
    encode(sha256(convert_to(p::text, 'UTF8')), 'hex'));
  if replay is not null then return replay; end if;

  insert into public.paid_subscription_receipts(
    brand_id, billing_channel, store_tx_ref, plan_code, receipt_state,
    net_amount_egp, tax_amount_egp, verified_until, verified_at
  ) values (
    target_brand, channel, tx_ref, plan_code_val, next_state,
    net_amt, tax_amt, valid_until, clock_timestamp()
  )
  on conflict (store_tx_ref) do update
    set receipt_state = excluded.receipt_state,
        verified_until = excluded.verified_until,
        verified_at = clock_timestamp()
  returning id into receipt_id;

  update public.subscription_states
  set state = case next_state
        when 'ACTIVE' then 'PAID_ACTIVE'::public.subscription_state
        when 'CANCELLED' then 'PAID_CANCEL_SCHEDULED'::public.subscription_state
        when 'REFUNDED' then 'PAID_EXPIRED'::public.subscription_state
        else state
      end,
      paid_verified_until = case when next_state = 'ACTIVE' then valid_until else paid_verified_until end
  where brand_id = target_brand;

  audit_id := command._audit(
    req_id, actor, 'USER', scope, 'paid_subscription_receipt', receipt_id,
    null, null, null,
    jsonb_build_object('receipt_state', next_state, 'billing_channel', channel, 'precedence', private.resolve_brand_entitlement_precedence(target_brand))
  );
  replay := jsonb_build_object(
    'request_id', req_id,
    'entity_id', receipt_id,
    'state', next_state,
    'version', 1,
    'next_action', private.resolve_brand_entitlement_precedence(target_brand),
    'audit_event_id', audit_id
  );
  perform command._idempotency_end(actor, scope, idem, replay);
  return replay;
end;
$$;

-- ============================================================================
-- P1-06: Featured placement (labelled) (FR-M04, AT-47)
-- ============================================================================
create table public.featured_placements (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid not null references public.brands(id),
  slot_key text not null check (btrim(slot_key) <> ''),
  disclosure_label text not null default 'مُروَّج / إعلان'
    check (disclosure_label in ('مُروَّج / إعلان', 'مُروَّج', 'إعلان')),
  placement_status text not null default 'PENDING_APPROVAL'
    check (placement_status in ('PENDING_APPROVAL', 'APPROVED', 'PAUSED', 'EXPIRED')),
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at > starts_at),
  approved_by uuid references public.profiles(user_id),
  created_at timestamptz not null default clock_timestamp()
);

create index featured_placements_brand_idx on public.featured_placements(brand_id);
create index featured_placements_approved_by_idx on public.featured_placements(approved_by);

alter table public.featured_placements enable row level security;
revoke all on public.featured_placements
  from public, anon, authenticated, service_role, edge_command, edge_verification;

create function authz._p1_featured_placements()
returns table (
  id uuid,
  brand_id uuid,
  slot_key text,
  disclosure_label text,
  starts_at timestamptz,
  ends_at timestamptz
)
language sql stable security definer set search_path = '' as $$
  select fp.id, fp.brand_id, fp.slot_key, fp.disclosure_label, fp.starts_at, fp.ends_at
  from public.featured_placements fp
  where command._flag_enabled('featured_placement')
    and fp.placement_status = 'APPROVED'
    and fp.starts_at <= clock_timestamp()
    and fp.ends_at > clock_timestamp();
$$;

revoke all on function authz._p1_featured_placements()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._p1_featured_placements() to anon, authenticated;

create or replace view public.v_p1_featured_placements
with (security_invoker = true, security_barrier = true) as
  select * from authz._p1_featured_placements();

revoke all on public.v_p1_featured_placements
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant select on public.v_p1_featured_placements to anon, authenticated;

create function command.admin_approve_featured_placement(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.approveFeaturedPlacement';
  actor uuid := command._require_admin(scope, 'CMS_PUBLISH', true);
  placement_id uuid := (req->>'aggregate_id')::uuid;
  req_id uuid := (req->>'request_id')::uuid;
  audit_id uuid;
begin
  if not command._flag_enabled('featured_placement') then
    perform public.raise_command_error('FEATURE_DISABLED', 'FEATURED_PLACEMENT_DISABLED');
  end if;
  update public.featured_placements
  set placement_status = 'APPROVED', approved_by = actor
  where id = placement_id and placement_status = 'PENDING_APPROVAL';
  if not found then
    perform public.raise_command_error('NOT_FOUND', 'FEATURED_PLACEMENT_NOT_FOUND');
  end if;

  audit_id := command._audit(
    req_id, actor, 'ADMIN', scope, 'featured_placement', placement_id,
    null, null, null, jsonb_build_object('placement_status', 'APPROVED')
  );
  return jsonb_build_object(
    'request_id', req_id, 'entity_id', placement_id, 'state', 'APPROVED',
    'version', 1, 'next_action', null, 'audit_event_id', audit_id
  );
end;
$$;

-- ============================================================================
-- P1-07: Promoted casting (FR-M05, AT-48)
-- Only trusted brands with reviewed published castings. No guarantee copy.
-- ============================================================================
create table public.promoted_castings (
  id uuid primary key default gen_random_uuid(),
  casting_id uuid not null unique references public.castings(id),
  brand_id uuid not null references public.brands(id),
  disclosure_label text not null default 'مُروَّج' check (disclosure_label in ('مُروَّج', 'إعلان')),
  promotion_status text not null default 'ACTIVE' check (promotion_status in ('ACTIVE', 'PAUSED', 'ENDED')),
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at > starts_at),
  created_at timestamptz not null default clock_timestamp()
);

create index promoted_castings_brand_idx on public.promoted_castings(brand_id);

alter table public.promoted_castings enable row level security;
revoke all on public.promoted_castings
  from public, anon, authenticated, service_role, edge_command, edge_verification;

create function command.p1_promote_casting(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'casting.promote';
  actor uuid := command._require_authenticated_actor(scope);
  p jsonb := req->'payload';
  req_id uuid := (req->>'request_id')::uuid;
  target_casting uuid := (req->>'aggregate_id')::uuid;
  c public.castings;
  brand_trust public.brand_trust_status;
  promo_id uuid;
  audit_id uuid;
begin
  if not command._flag_enabled('promoted_casting') then
    perform public.raise_command_error('FEATURE_DISABLED', 'PROMOTED_CASTING_DISABLED');
  end if;
  select * into c from public.castings where id = target_casting;
  if not found then
    perform public.raise_command_error('NOT_FOUND', 'CASTING_NOT_FOUND');
  end if;
  if authz.auth_brand_role(c.brand_id) <> 'OWNER' then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'BRAND_OWNER_REQUIRED');
  end if;

  select trust_status into brand_trust from public.brands where id = c.brand_id;
  if brand_trust <> 'ACTIVE' or c.casting_status <> 'PUBLISHED' then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'TRUSTED_PUBLISHED_CASTING_REQUIRED');
  end if;
  if c.review_required and not exists (
    select 1 from private.casting_revision_reviews r
    where r.casting_id = c.id and r.revision = c.revision and r.decision = 'APPROVE'
  ) then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'CASTING_REVIEW_APPROVAL_REQUIRED');
  end if;

  insert into public.promoted_castings(casting_id, brand_id, starts_at, ends_at)
  values (
    c.id, c.brand_id,
    coalesce((p->>'starts_at')::timestamptz, clock_timestamp()),
    coalesce((p->>'ends_at')::timestamptz, clock_timestamp() + interval '7 days')
  )
  on conflict (casting_id) do update
    set promotion_status = 'ACTIVE', ends_at = excluded.ends_at
  returning id into promo_id;

  audit_id := command._audit(
    req_id, actor, 'USER', scope, 'promoted_casting', promo_id,
    null, null, null, jsonb_build_object('casting_id', c.id, 'disclosure_label', 'مُروَّج')
  );
  return jsonb_build_object(
    'request_id', req_id, 'entity_id', promo_id, 'state', 'ACTIVE',
    'version', 1, 'next_action', 'no_completion_guarantee', 'audit_event_id', audit_id
  );
end;
$$;

revoke all on function command.p1_record_commission_entry(jsonb),
  command.p1_open_commission_dispute(jsonb),
  command.p1_verify_subscription_receipt(jsonb),
  command.admin_approve_featured_placement(jsonb),
  command.p1_promote_casting(jsonb)
  from public, anon, authenticated, service_role, edge_command, edge_verification;

grant execute on function command.p1_record_commission_entry(jsonb),
  command.p1_open_commission_dispute(jsonb),
  command.p1_verify_subscription_receipt(jsonb),
  command.admin_approve_featured_placement(jsonb),
  command.p1_promote_casting(jsonb)
  to edge_command;
