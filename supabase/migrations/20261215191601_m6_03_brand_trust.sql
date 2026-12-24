insert into public.app_config (key, value, value_type, description, client_visible)
values
  ('trust_min_portfolio_items', '3', 'number', 'Minimum published portfolio items for automatic professional trust', false),
  ('trust_min_account_age_days', '0', 'number', 'Minimum owner account age in days for automatic professional trust', false)
on conflict (key) do nothing;

alter table public.brand_trust_checks drop constraint brand_trust_checks_check_type_check;
alter table public.brand_trust_checks add constraint brand_trust_checks_check_type_check check (
  check_type in ('PHONE_VERIFIED','PROFILE_COMPLETE','SERVICE_PUBLISHED','LOCATION_SET','PORTFOLIO_MIN',
    'RESTRICTIONS_CLEAR','ACCOUNT_AGE','RISK_SIGNALS','ADMIN_REVIEW')
);

create index moderation_brand_trust_open_idx on public.moderation_cases (target_id)
where category = 'BRAND_TRUST_REVIEW' and target_type = 'BRAND'
  and case_status not in ('DECIDED','CLOSED');
create index moderation_open_elevated_risk_idx on public.moderation_cases (target_type, target_id)
where severity in ('HIGH','CRITICAL') and case_status not in ('DECIDED','CLOSED');

create policy trust_checks_staff_read on public.brand_trust_checks for select to authenticated
using ((select authz.auth_admin_can('MODERATION_DECIDE')));

create or replace function authz.auth_brand_trusted(p_brand_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.brands b where b.id = p_brand_id and b.trust_status = 'ACTIVE'
      and b.brand_status <> 'RESTRICTED'
      and not exists (
        select 1 from public.account_restrictions r
        where r.subject_type = 'BRAND' and r.subject_id = b.id
          and r.scope in ('ACCOUNT','MODEL_DIRECTORY')
          and r.starts_at <= statement_timestamp() and (r.ends_at is null or r.ends_at > statement_timestamp())
      )
  );
$$;

create function authz._admin_brand_trust_status()
returns table (brand_id uuid, brand_status public.brand_status, trust_status public.brand_trust_status, version integer)
language sql stable security definer set search_path = ''
as $$
  select b.id, b.brand_status, b.trust_status, b.version
  from public.brands b where b.trust_status <> 'NOT_REQUESTED'
    and (select authz.auth_admin_can('MODERATION_DECIDE'));
$$;
revoke all on function authz._admin_brand_trust_status() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._admin_brand_trust_status() to authenticated;
create view public.v_admin_brand_trust_status with (security_invoker = true) as
select * from authz._admin_brand_trust_status();
revoke all on public.v_admin_brand_trust_status from public, anon, authenticated, service_role, edge_command;
grant select on public.v_admin_brand_trust_status to authenticated;

create function command._brand_trust_config(p_key text, p_default integer, p_minimum integer)
returns integer language sql stable set search_path = ''
as $$
  select coalesce((
    select case when c.value_type = 'number' and (c.value #>> '{}') ~ '^[0-9]{1,9}$'
      then greatest(p_minimum, (c.value #>> '{}')::integer) end
    from public.app_config c where c.key = p_key
  ), p_default);
$$;

create function command._brand_trust_restrictions_clear(p_brand uuid, p_owner uuid)
returns boolean language sql stable set search_path = ''
as $$
  select not exists (
    select 1 from public.account_restrictions r
    where ((r.subject_type = 'BRAND' and r.subject_id = p_brand)
      or (r.subject_type = 'USER' and r.subject_id = p_owner))
      and r.starts_at <= statement_timestamp() and (r.ends_at is null or r.ends_at > statement_timestamp())
  );
$$;

-- Directory and invite commands can consume the new-brand limit once enabled.
create function command._brand_professional_invite_limit(p_brand uuid)
returns integer language sql stable set search_path = ''
as $$
  select case when authz.auth_brand_trusted(p_brand)
    then command._brand_trust_config('invites_per_brand_per_day_new', 10, 0) else 0 end;
$$;

create function command._run_brand_trust_checks(p_brand uuid, p_owner uuid)
returns boolean language plpgsql set search_path = ''
as $$
declare
  b public.brands%rowtype;
  min_portfolio integer := command._brand_trust_config('trust_min_portfolio_items', 3, 1);
  min_age integer := command._brand_trust_config('trust_min_account_age_days', 0, 0);
  phone_verified boolean;
  old_enough boolean;
  complete_profile boolean;
  service_published boolean;
  location_set boolean;
  portfolio_count bigint;
  restrictions_clear boolean;
  no_risk boolean;
  all_passed boolean;
begin
  select * into strict b from public.brands where id = p_brand;
  select (nullif(u.phone, '') is not null and u.phone_confirmed_at is not null),
    extract(epoch from (statement_timestamp() - u.created_at)) >= min_age::bigint * 86400
  into phone_verified, old_enough from auth.users u where u.id = p_owner and u.deleted_at is null;

  complete_profile := char_length(btrim(b.name)) >= 2 and btrim(b.slug) <> ''
    and nullif(btrim(b.description), '') is not null and b.whatsapp_e164 is not null
    and exists (select 1 from public.media_assets a where a.id = b.logo_media_id
      and a.owner_type = 'BRAND' and a.owner_id = p_brand and a.status = 'READY');
  select exists (select 1 from public.v_public_services s where s.brand_id = p_brand) into service_published;
  select exists (select 1 from public.branches v join public.public_areas a on a.id = v.area_id
    where v.brand_id = p_brand and v.status = 'ACTIVE') into location_set;
  select count(*) into portfolio_count from public.v_public_portfolio v where v.brand_id = p_brand;
  restrictions_clear := command._brand_trust_restrictions_clear(p_brand, p_owner);
  select not exists (
    select 1 from public.moderation_cases c
    where ((c.target_type = 'BRAND' and c.target_id = p_brand) or (c.target_type = 'USER' and c.target_id = p_owner))
      and c.severity in ('HIGH','CRITICAL') and c.case_status not in ('DECIDED','CLOSED')
  ) into no_risk;

  with checks as (
    insert into public.brand_trust_checks (brand_id, check_type, result, evidence)
    select p_brand, v.kind, case when v.passed then 'PASS' else 'FAIL' end, v.evidence
    from (values
      ('PHONE_VERIFIED',phone_verified,'{}'::jsonb),
      ('PROFILE_COMPLETE',complete_profile,'{}'::jsonb),
      ('SERVICE_PUBLISHED',service_published,'{}'::jsonb),
      ('LOCATION_SET',location_set,'{}'::jsonb),
      ('PORTFOLIO_MIN',portfolio_count >= min_portfolio,jsonb_build_object('count',portfolio_count,'minimum',min_portfolio)),
      ('RESTRICTIONS_CLEAR',restrictions_clear,'{}'::jsonb),
      ('ACCOUNT_AGE',old_enough,jsonb_build_object('minimum_days',min_age)),
      ('RISK_SIGNALS',no_risk,'{}'::jsonb)
    ) v(kind,passed,evidence)
    returning result
  )
  select bool_and(result = 'PASS') into all_passed from checks;
  return all_passed;
end;
$$;

create function command._execute_brand_trust(p_request jsonb, p_scope text)
returns jsonb language plpgsql set search_path = ''
as $$
declare
  admin_review boolean := p_scope = 'admin.reviewBrandTrust';
  actor uuid;
  fields constant text[] := array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'];
  reason_fields constant text[] := array['decision','reason_code','reason_text'];
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  p jsonb := p_request->'payload';
  target uuid;
  rid uuid;
  idem uuid;
  expected numeric;
  owner_id uuid;
  b public.brands%rowtype;
  next_status public.brand_trust_status;
  decision text := p->>'decision';
  review_code text := btrim(p->>'reason_code');
  review_text text := btrim(p->>'reason_text');
  review_case uuid;
  audit_id uuid;
  response jsonb;
begin
  if admin_review then
    actor := command._require_admin(p_scope, 'MODERATION_DECIDE', true);
  else
    actor := command._require_authenticated_actor(p_scope);
  end if;
  if jsonb_typeof(p_request) is distinct from 'object' or not (p_request ?& fields) or p_request - fields <> '{}'::jsonb
    or p_request->>'command' is distinct from p_scope
    or coalesce(p_request->>'request_id', '') !~* uuid_pattern
    or coalesce(p_request->>'idempotency_key', '') !~* uuid_pattern
    or coalesce(p_request->>'aggregate_id', '') !~* uuid_pattern
    or jsonb_typeof(p_request->'expected_version') is distinct from 'number'
    or jsonb_typeof(p) is distinct from 'object' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_COMMAND_ENVELOPE');
  end if;
  rid := (p_request->>'request_id')::uuid;
  idem := (p_request->>'idempotency_key')::uuid;
  target := (p_request->>'aggregate_id')::uuid;
  expected := (p_request->>'expected_version')::numeric;
  if expected not between 1 and 2147483647 or expected <> trunc(expected) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_EXPECTED_VERSION');
  end if;
  if admin_review then
    if not (p ?& reason_fields) or p - reason_fields <> '{}'::jsonb or coalesce(decision, '') not in ('APPROVE','RESTRICT','REVOKE')
      or jsonb_typeof(p->'reason_code') <> 'string' or p->>'reason_code' !~ '^[A-Z][A-Z0-9_]{0,63}$'
      or jsonb_typeof(p->'reason_text') <> 'string' or review_text !~ '[^[:space:]]'
      or length(p->>'reason_text') > 1000 then
      perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_BRAND_TRUST_REVIEW');
    end if;
  elsif p <> '{}'::jsonb then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_BRAND_TRUST_REQUEST');
  end if;

  response := command._idempotency_begin(actor,p_scope,idem,encode(sha256(convert_to(
    jsonb_build_array(target,expected::integer,p)::text,'UTF8')),'hex'));
  if not admin_review then
    perform 1 from public.profiles where user_id = actor for no key update;
    perform command._assert_active_actor(actor);
  end if;
  -- Match the brand/catalog lock order while evaluating published snapshots.
  perform pg_catalog.pg_advisory_xact_lock(73024002);
  select m.user_id into owner_id from public.brand_memberships m
  where m.brand_id = target and m.member_role = 'OWNER' and m.status = 'ACTIVE' for share;
  if not admin_review and owner_id is distinct from actor then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'BRAND_OWNER_REQUIRED');
  end if;
  if admin_review then
    perform 1 from public.brand_memberships m
    where m.brand_id = target and m.user_id = actor and m.status = 'ACTIVE' for share;
    if found then
      perform public.raise_command_error('FORBIDDEN_SCOPE', 'BRAND_TRUST_SELF_REVIEW');
    end if;
  end if;
  if response is not null then return response; end if;
  select * into b from public.brands where id = target for update;
  if not found then
    perform public.raise_command_error('NOT_FOUND', 'BRAND_NOT_FOUND');
  end if;
  if b.version <> expected then
    perform public.raise_command_error('VERSION_CONFLICT', 'VERSION_CONFLICT');
  end if;
  perform command._rate_limit(p_scope || ':' || actor::text, 60, 30);

  if not admin_review then
    if b.brand_status = 'RESTRICTED' then
      perform public.raise_command_error('ILLEGAL_TRANSITION', 'BRAND_TRUST_RESTRICTION_ACTIVE');
    elsif b.trust_status <> 'NOT_REQUESTED' then
      perform public.raise_command_error('ILLEGAL_TRANSITION', 'BRAND_TRUST_ALREADY_REQUESTED');
    end if;
    next_status := case when command._run_brand_trust_checks(target, owner_id)
      then 'ACTIVE'::public.brand_trust_status else 'PENDING_REVIEW'::public.brand_trust_status end;
    if next_status = 'PENDING_REVIEW' then
      insert into public.moderation_cases (case_code, category, severity, target_type, target_id, subject_user_id)
      values ('BT-' || gen_random_uuid(), 'BRAND_TRUST_REVIEW', 'NORMAL', 'BRAND', target, owner_id)
      returning id into review_case;
    end if;
  else
    case
      when decision = 'APPROVE' and b.trust_status = 'PENDING_REVIEW' then
        if b.brand_status = 'RESTRICTED' or not exists (
          select 1 from public.profiles p join auth.users u on u.id = p.user_id
          where p.user_id = owner_id and p.account_status = 'ACTIVE' and u.deleted_at is null
        ) or not command._brand_trust_restrictions_clear(target, owner_id) then
          perform public.raise_command_error('ILLEGAL_TRANSITION', 'BRAND_TRUST_RESTRICTION_ACTIVE');
        end if;
        next_status := 'ACTIVE';
      when decision = 'RESTRICT' and b.trust_status in ('PENDING_REVIEW','ACTIVE') then next_status := 'RESTRICTED';
      when decision = 'REVOKE' and b.trust_status = 'ACTIVE' then next_status := 'REVOKED';
      else perform public.raise_command_error('ILLEGAL_TRANSITION', 'INVALID_BRAND_TRUST_TRANSITION');
    end case;
    select c.id into review_case from public.moderation_cases c
    where c.target_type = 'BRAND' and c.target_id = target and c.category = 'BRAND_TRUST_REVIEW'
      and c.case_status not in ('DECIDED','CLOSED')
    order by c.created_at desc,c.id desc limit 1 for update;
    if review_case is null then
      insert into public.moderation_cases (case_code, category, severity, target_type, target_id, subject_user_id)
      values ('BT-' || gen_random_uuid(), 'BRAND_TRUST_REVIEW', 'NORMAL', 'BRAND', target, owner_id)
      returning id into review_case;
    end if;
    update public.moderation_cases set case_status = 'DECIDED', decision_code = 'BRAND_TRUST_' || decision,
      decision_reason = review_text, decided_by = actor, decided_at = statement_timestamp(), version = version + 1
    where id = review_case;
    insert into public.brand_trust_checks (brand_id,check_type,result,evidence,checked_by)
    values (target,'ADMIN_REVIEW',case when next_status = 'ACTIVE' then 'PASS' else 'FAIL' end,
      jsonb_build_object('decision',decision),actor);
  end if;

  update public.brands set trust_status = next_status, version = version + 1 where id = target;
  audit_id := command._audit(rid,actor,case when admin_review then 'ADMIN' else 'USER' end,p_scope,
    'brand',target,review_code,review_text,jsonb_build_object('trust_status',b.trust_status,'version',b.version),
    jsonb_build_object('trust_status',next_status,'version',b.version + 1,'case_id',review_case));
  perform command._outbox('brand.trust_changed','brand',target,
    jsonb_build_object('user_id',owner_id,'trust_status',next_status,'audit_event_id',audit_id));
  response := jsonb_build_object('request_id',rid,'entity_id',target,'state',next_status,'version',b.version + 1,
    'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,p_scope,idem,response);
  return response;
end;
$$;

create function command.brand_request_professional_access(jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_brand_trust($1,'brand.requestProfessionalAccess'); $$;
create function command.admin_review_brand_trust(jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_brand_trust($1,'admin.reviewBrandTrust'); $$;

revoke all on function command._brand_trust_config(text,integer,integer), command._brand_trust_restrictions_clear(uuid,uuid),
  command._brand_professional_invite_limit(uuid), command._run_brand_trust_checks(uuid,uuid),
  command._execute_brand_trust(jsonb,text), command.brand_request_professional_access(jsonb), command.admin_review_brand_trust(jsonb)
from public,anon,authenticated,service_role,edge_command;
grant execute on function command.brand_request_professional_access(jsonb), command.admin_review_brand_trust(jsonb)
to edge_command;
