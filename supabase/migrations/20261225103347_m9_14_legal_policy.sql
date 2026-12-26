-- M9-14: Admin legal documents publishing and Owner eligibility policy records.
-- Software default stays UNRESOLVED_18_20_BLOCKED until an Owner records OD-01 with a legal reference.

create function authz._admin_legal_documents()
returns table (
  id uuid,
  doc_type public.legal_doc_type,
  version integer,
  locale text,
  body_md text,
  status text,
  published_at timestamptz,
  created_at timestamptz
)
language sql stable security definer set search_path = '' as $$
  select d.id, d.doc_type, d.version, d.locale, d.body_md, d.status, d.published_at, d.created_at
  from public.legal_documents d
  where (select authz.auth_admin_can('CMS_PUBLISH'))
  order by d.doc_type, d.version desc;
$$;

create function authz._admin_eligibility_policies()
returns table (
  version integer,
  rules jsonb,
  status text,
  approved_by uuid,
  approved_at timestamptz,
  legal_ref text,
  created_at timestamptz
)
language sql stable security definer set search_path = '' as $$
  select p.version, p.rules, p.status, p.approved_by, p.approved_at, p.legal_ref, p.created_at
  from public.eligibility_policies p
  where (select authz.auth_admin_can('CMS_PUBLISH'))
  order by p.version desc;
$$;

revoke all on function authz._admin_legal_documents(), authz._admin_eligibility_policies()
  from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._admin_legal_documents(), authz._admin_eligibility_policies()
  to authenticated;

create view public.v_admin_legal_documents with (security_invoker = true) as
  select * from authz._admin_legal_documents();
create view public.v_admin_eligibility_policies with (security_invoker = true) as
  select * from authz._admin_eligibility_policies();

revoke all on public.v_admin_legal_documents, public.v_admin_eligibility_policies
  from public, anon, authenticated, service_role, edge_command;
grant select on public.v_admin_legal_documents, public.v_admin_eligibility_policies
  to authenticated;

create function command.admin_publish_legal_doc(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.publishLegalDoc';
  actor uuid := command._require_admin(scope, 'CMS_PUBLISH', true);
  p jsonb := req->'payload';
  req_id uuid := (req->>'request_id')::uuid;
  idem uuid := (req->>'idempotency_key')::uuid;
  doc_kind public.legal_doc_type;
  doc_locale text := btrim(coalesce(p->>'locale', 'ar'));
  doc_body text := btrim(coalesce(p->>'body_md', ''));
  reason text := btrim(coalesce(p->>'reason_text', ''));
  next_ver integer;
  new_id uuid;
  audit_id uuid;
  replay jsonb;
begin
  if jsonb_typeof(req) is distinct from 'object'
    or req->>'command' is distinct from scope
    or req->'aggregate_id' is distinct from 'null'::jsonb
    or req->'expected_version' is distinct from 'null'::jsonb
    or jsonb_typeof(p) is distinct from 'object'
    or doc_locale = ''
    or doc_body = ''
    or char_length(doc_body) > 50000
    or reason = ''
    or char_length(reason) > 500 then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_LEGAL_DOC_REQUEST');
  end if;

  begin
    doc_kind := (p->>'doc_type')::public.legal_doc_type;
  exception when invalid_text_representation then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_LEGAL_DOC_TYPE');
  end;

  replay := command._idempotency_begin(actor, scope, idem,
    encode(sha256(convert_to(p::text, 'UTF8')), 'hex'));
  if replay is not null then return replay; end if;

  perform pg_catalog.pg_advisory_xact_lock(73024094);
  select coalesce(max(version), 0) + 1 into next_ver
  from public.legal_documents
  where doc_type = doc_kind and locale = doc_locale;

  update public.legal_documents
  set status = 'RETIRED'
  where doc_type = doc_kind and locale = doc_locale and status = 'PUBLISHED';

  insert into public.legal_documents(doc_type, version, locale, body_md, status, published_at)
  values (doc_kind, next_ver, doc_locale, doc_body, 'PUBLISHED', clock_timestamp())
  returning id into new_id;

  audit_id := command._audit(
    req_id, actor, 'ADMIN', scope, 'legal_document', new_id,
    null, null, null,
    jsonb_build_object(
      'doc_type', doc_kind,
      'locale', doc_locale,
      'version', next_ver,
      'reason_text', reason
    )
  );

  replay := jsonb_build_object(
    'request_id', req_id,
    'entity_id', new_id,
    'state', 'PUBLISHED',
    'version', next_ver,
    'next_action', null,
    'audit_event_id', audit_id
  );
  perform command._idempotency_end(actor, scope, idem, replay);
  return replay;
end;
$$;

create function command.admin_record_eligibility_policy(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.recordEligibilityPolicy';
  actor uuid := command._require_admin(scope, 'CMS_PUBLISH', true);
  p jsonb := req->'payload';
  req_id uuid := (req->>'request_id')::uuid;
  idem uuid := (req->>'idempotency_key')::uuid;
  legal_ref_text text := btrim(coalesce(p->>'legal_ref', ''));
  reason text := btrim(coalesce(p->>'reason_text', ''));
  age_rule text := btrim(coalesce(p->>'contract_age_rule', 'UNRESOLVED_18_20_BLOCKED'));
  min_age integer;
  next_ver integer;
  model_row record;
  recomputed integer := 0;
  audit_id uuid;
  replay jsonb;
begin
  -- Owner-only safeguard: only OWNER_SUPERADMIN may record eligibility policy decisions (OD-01).
  if not exists (
    select 1 from public.admin_staff_memberships s
    where s.user_id = actor and s.staff_role = 'OWNER_SUPERADMIN' and s.status = 'ACTIVE'
  ) then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'OWNER_ROLE_REQUIRED');
  end if;

  if jsonb_typeof(req) is distinct from 'object'
    or req->>'command' is distinct from scope
    or req->'aggregate_id' is distinct from 'null'::jsonb
    or req->'expected_version' is distinct from 'null'::jsonb
    or jsonb_typeof(p) is distinct from 'object'
    or legal_ref_text = ''
    or char_length(legal_ref_text) > 200
    or reason = ''
    or char_length(reason) > 500
    or age_rule not in ('UNRESOLVED_18_20_BLOCKED', 'LEGAL_DECISION_ALLOW_18_20', 'REQUIRE_21_PLUS')
    or jsonb_typeof(p->'min_registration_age') is distinct from 'number' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_ELIGIBILITY_POLICY');
  end if;

  min_age := (p->>'min_registration_age')::integer;
  if min_age < 18 or min_age > 25 then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_MIN_REGISTRATION_AGE');
  end if;

  replay := command._idempotency_begin(actor, scope, idem,
    encode(sha256(convert_to(p::text, 'UTF8')), 'hex'));
  if replay is not null then return replay; end if;

  perform pg_catalog.pg_advisory_xact_lock(73024095);
  select coalesce(max(version), 0) + 1 into next_ver from public.eligibility_policies;

  update public.eligibility_policies set status = 'RETIRED' where status = 'APPROVED';

  insert into public.eligibility_policies(version, rules, status, approved_by, approved_at, legal_ref)
  values (
    next_ver,
    jsonb_build_object(
      'min_registration_age', min_age,
      'contract_age_rule', age_rule
    ),
    'APPROVED',
    actor,
    clock_timestamp(),
    legal_ref_text
  );

  for model_row in select user_id from public.model_profiles where status = 'ACTIVE' loop
    perform command.recompute_model_eligibility(model_row.user_id);
    recomputed := recomputed + 1;
  end loop;

  audit_id := command._audit(
    req_id, actor, 'ADMIN', scope, 'eligibility_policy', gen_random_uuid(),
    null, null, null,
    jsonb_build_object(
      'version', next_ver,
      'min_registration_age', min_age,
      'contract_age_rule', age_rule,
      'legal_ref', legal_ref_text,
      'recomputed_models', recomputed,
      'reason_text', reason
    )
  );

  replay := jsonb_build_object(
    'request_id', req_id,
    'entity_id', req_id,
    'state', 'APPROVED',
    'version', next_ver,
    'next_action', jsonb_build_object('recomputed_models', recomputed)::text,
    'audit_event_id', audit_id
  );
  perform command._idempotency_end(actor, scope, idem, replay);
  return replay;
end;
$$;

revoke all on function command.admin_publish_legal_doc(jsonb),
  command.admin_record_eligibility_policy(jsonb)
  from public, anon, authenticated, service_role, edge_command;
grant execute on function command.admin_publish_legal_doc(jsonb),
  command.admin_record_eligibility_policy(jsonb)
  to edge_command;
