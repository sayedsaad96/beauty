begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;

insert into auth.users (id) values
  ('60100000-0000-4000-8000-000000000001'), ('60100000-0000-4000-8000-000000000002'),
  ('60100000-0000-4000-8000-000000000003'), ('60100000-0000-4000-8000-000000000004'),
  ('60100000-0000-4000-8000-000000000005'), ('60100000-0000-4000-8000-000000000006');
insert into public.model_profiles (user_id, display_name, adult_declared_at)
select id, 'Model fixture', now() from auth.users where id in
  ('60100000-0000-4000-8000-000000000001', '60100000-0000-4000-8000-000000000002',
   '60100000-0000-4000-8000-000000000003', '60100000-0000-4000-8000-000000000006');
insert into public.user_roles (user_id, role, source)
values ('60100000-0000-4000-8000-000000000005', 'BRAND_MEMBER', 'fixture');
insert into public.brands (id, brand_type, name, slug)
values ('60100000-0000-4000-8000-000000000010', 'BEAUTY_CENTER', 'Untrusted brand', 'model-schema-fixture');
insert into public.brand_memberships (brand_id, user_id, member_role, status)
values ('60100000-0000-4000-8000-000000000010', '60100000-0000-4000-8000-000000000005', 'OWNER', 'ACTIVE');

insert into private.model_birthdates (user_id, date_of_birth)
select uid, ((statement_timestamp() at time zone 'Africa/Cairo')::date - make_interval(years => years))::date
from (values ('60100000-0000-4000-8000-000000000001'::uuid, 25),
  ('60100000-0000-4000-8000-000000000002', 19), ('60100000-0000-4000-8000-000000000003', 17)) f(uid, years);
insert into public.eligibility_policies (version, rules, status, legal_ref)
values (60100, '{"min_registration_age":18,"contract_age_rule":"UNRESOLVED_18_20_BLOCKED"}', 'APPROVED', 'Synthetic OD-01 fixture'),
  (60101, '{"min_registration_age":30,"contract_age_rule":"UNRESOLVED_18_20_BLOCKED"}', 'DRAFT', 'Synthetic draft');

select is(command.recompute_model_eligibility('60100000-0000-4000-8000-000000000001')::text,
  'ELIGIBLE', 'AT-31 age 25 is eligible and newer draft is ignored');
select is(command.recompute_model_eligibility('60100000-0000-4000-8000-000000000002')::text,
  'PENDING_REVIEW', 'AT-31 age 19 awaits resolution');
select is(command.recompute_model_eligibility('60100000-0000-4000-8000-000000000003')::text,
  'INELIGIBLE', 'AT-31 age 17 cannot qualify');
select is(command.recompute_model_eligibility('60100000-0000-4000-8000-000000000006')::text,
  'PENDING_REVIEW', 'AT-31 missing birthdate fails closed');
insert into private.model_birthdates (user_id, date_of_birth)
values ('60100000-0000-4000-8000-000000000006',
  ((statement_timestamp() at time zone 'Africa/Cairo')::date - interval '18 years')::date);
select is(command.recompute_model_eligibility('60100000-0000-4000-8000-000000000006')::text,
  'PENDING_REVIEW', 'AT-31 the 18th birthday starts the pending age range');
update private.model_birthdates set date_of_birth =
  ((statement_timestamp() at time zone 'Africa/Cairo')::date - interval '21 years' + interval '1 day')::date
where user_id = '60100000-0000-4000-8000-000000000006';
select is(command.recompute_model_eligibility('60100000-0000-4000-8000-000000000006')::text,
  'PENDING_REVIEW', 'AT-31 the day before the 21st birthday remains pending');
update private.model_birthdates set date_of_birth = date_of_birth - 1
where user_id = '60100000-0000-4000-8000-000000000006';
select is(command.recompute_model_eligibility('60100000-0000-4000-8000-000000000006')::text,
  'ELIGIBLE', 'AT-31 the 21st birthday qualifies under the interim policy');
select is(command.recompute_model_eligibility('60100000-0000-4000-8000-000000000001')::text,
  'ELIGIBLE', 'unchanged eligibility can be recomputed');
select is((select version from public.model_profiles where user_id = '60100000-0000-4000-8000-000000000001'),
  2, 'unchanged eligibility does not increment the profile version');
update public.eligibility_policies set status = 'APPROVED' where version = 60101;
select is(command.recompute_model_eligibility('60100000-0000-4000-8000-000000000001')::text,
  'INELIGIBLE', 'AT-31 latest approved minimum age takes precedence');
update public.eligibility_policies set rules = '{"min_registration_age":18,"contract_age_rule":"UNKNOWN_RULE"}'
where version = 60101;
select is(command.recompute_model_eligibility('60100000-0000-4000-8000-000000000001')::text,
  'PENDING_REVIEW', 'AT-31 unrecognized policy cannot authorize eligibility');
update public.eligibility_policies set status = 'RETIRED' where version = 60101;
update private.model_birthdates set additional_evidence_required = true
where user_id = '60100000-0000-4000-8000-000000000001';
select is(command.recompute_model_eligibility('60100000-0000-4000-8000-000000000001')::text,
  'ADDITIONAL_EVIDENCE_REQUIRED', 'AT-31 trusted evidence request gates eligibility');
update private.model_birthdates set additional_evidence_required = false
where user_id = '60100000-0000-4000-8000-000000000001';
update public.model_profiles set adult_declared_at = null where user_id = '60100000-0000-4000-8000-000000000001';
select is(command.recompute_model_eligibility('60100000-0000-4000-8000-000000000001')::text,
  'PENDING_REVIEW', 'AT-31 an adult declaration is required');

insert into public.media_assets (id, owner_type, owner_id, bucket, path_full, path_thumb, mime, bytes, width, height, status)
values ('60100000-0000-4000-8000-000000000020', 'MODEL', '60100000-0000-4000-8000-000000000002',
  'model-media', 'local/model/full', 'local/model/thumb', 'image/webp', 10, 10, 10, 'READY');
update public.model_profiles set profile_photo_media_id = '60100000-0000-4000-8000-000000000020'
where user_id = '60100000-0000-4000-8000-000000000002';
insert into public.model_portfolio_items (model_user_id, media_asset_id)
values ('60100000-0000-4000-8000-000000000002', '60100000-0000-4000-8000-000000000020');
insert into public.model_open_calls (model_user_id, is_active)
values ('60100000-0000-4000-8000-000000000002', true);
select throws_ok($$update public.model_profiles set profile_photo_media_id = '60100000-0000-4000-8000-000000000020'
  where user_id = '60100000-0000-4000-8000-000000000001'$$, '23514',
  'model media must be a ready asset owned by the model', 'AT-49 cannot reference another model photo');
select throws_ok($$update public.media_assets set owner_id = '60100000-0000-4000-8000-000000000001'
  where id = '60100000-0000-4000-8000-000000000020'$$, '23514', 'asset is in use by a model',
  'AT-49 referenced media cannot be reassigned');
select throws_ok($$insert into public.model_open_calls (model_user_id)
  values ('60100000-0000-4000-8000-000000000002')$$, '23505', null, 'open call is unique per model');

insert into public.verification_checks (subject_user_id, purpose, method, provider, result, reference_media_version,
  provider_session_id, checked_at, expires_at)
values ('60100000-0000-4000-8000-000000000002', 'OPTIONAL_EARLY', 'LIVENESS_FACE_MATCH', 'test',
  'PASSED', 1, 'm6-01-local-check', now() - interval '1 day', now() + interval '1 day');
select is(command.recompute_model_eligibility('60100000-0000-4000-8000-000000000002')::text,
  'PENDING_REVIEW', 'AT-31 successful photo check leaves contract eligibility unchanged');
select ok(not has_table_privilege('anon', 'public.model_profiles', 'select')
  and not has_table_privilege('anon', 'public.model_open_calls', 'select')
  and not has_table_privilege('anon', 'public.model_portfolio_items', 'select'), 'AT-22 guests cannot access model tables');
select ok(not exists (select 1 from unnest(array['anon','authenticated','service_role','edge_command']) as roles(role_name)
  where has_table_privilege(role_name, 'private.model_birthdates', 'select')
     or has_table_privilege(role_name, 'private.webhook_inbox', 'select')
     or has_table_privilege(role_name, 'public.verification_checks', 'select')
     or has_function_privilege(role_name, 'command.recompute_model_eligibility(uuid)', 'execute')),
  'AT-49 raw DOB, inbox, verification records and recomputation are unavailable to API roles');
select ok(not has_table_privilege('authenticated','public.model_profiles','update')
  and not has_table_privilege('authenticated','public.model_portfolio_items','insert')
  and not has_table_privilege('authenticated','public.model_open_calls','delete'),
  'AT-49 authenticated users cannot write model records directly');
select hasnt_column('public', 'v_my_capabilities', 'date_of_birth', 'AT-49 capabilities does not expose DOB');
select hasnt_column('public', 'model_profiles', 'date_of_birth', 'AT-49 public model schema does not carry DOB');

set local role authenticated;
set local request.jwt.claim.sub = '60100000-0000-4000-8000-000000000004';
select is((select count(*) from public.model_profiles), 0::bigint, 'AT-22 client sees no models');
select ok((select is_client and not is_model and eligibility_state is null and verification_status is null from public.v_my_capabilities),
  'client capabilities remain intact without model details');
set local request.jwt.claim.sub = '60100000-0000-4000-8000-000000000005';
select ok((select count(*) = 0 from public.model_profiles)
  and (select count(*) = 0 from public.model_open_calls)
  and (select count(*) = 0 from public.model_portfolio_items), 'AT-22 untrusted brand sees no model details');
set local request.jwt.claim.sub = '60100000-0000-4000-8000-000000000001';
select is((select count(*) from public.model_profiles), 1::bigint, 'AT-49 a model can only see her profile');
select is((select count(*) from public.model_portfolio_items), 0::bigint, 'AT-49 another model cannot read the portfolio');
select is(authz._my_model_verification_status()::text, null::text, 'AT-49 status helper is restricted to the caller');
set local request.jwt.claim.sub = '60100000-0000-4000-8000-000000000002';
select ok((select is_model and eligibility_state = 'PENDING_REVIEW' and verification_status = 'PASSED' from public.v_my_capabilities),
  'AT-31 own capabilities return separate eligibility and photo status');
select is((select count(*) from public.model_portfolio_items), 1::bigint, 'owner can read her own portfolio');
select is((select count(*) from public.model_open_calls), 1::bigint, 'owner can read her own open call');
reset role;
update public.verification_checks set expires_at = now() - interval '1 hour'
where provider_session_id = 'm6-01-local-check';
set local role authenticated;
select is((select verification_status::text from public.v_my_capabilities), 'EXPIRED', 'expired photo pass is reported as expired');
reset role;
update public.model_profiles set status = 'RESTRICTED' where user_id = '60100000-0000-4000-8000-000000000002';
set local role authenticated;
select is((select is_model from public.v_my_capabilities), false, 'restricted profile has no active model capability');
reset role;
update public.model_profiles set status = 'SUSPENDED' where user_id = '60100000-0000-4000-8000-000000000002';
set local role authenticated;
select is((select is_model from public.v_my_capabilities), false, 'suspended profile has no active model capability');
reset role;
update public.profiles set account_status = 'SUSPENDED' where user_id = '60100000-0000-4000-8000-000000000002';
set local role authenticated;
select is((select count(*) from public.model_profiles), 0::bigint, 'AT-49 suspended account cannot read model profile');
select is(authz._my_model_verification_status()::text, null::text, 'AT-49 suspended account cannot read photo status');
reset role;

select * from finish();
rollback;
