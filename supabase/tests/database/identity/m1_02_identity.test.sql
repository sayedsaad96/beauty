begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

-- Keep pgTAP under the suite owner while exercising real client privileges/RLS.
create function pg_temp.identity_probe(client_role name, statement text,
  out result_state text, out result_value text)
language plpgsql as $$
declare original_role name := current_user;
begin
  execute format('set local role %I', client_role);
  begin
    execute statement into result_value;
    result_state := '00000';
  exception when others then
    get stacked diagnostics result_state = returned_sqlstate;
  end;
  execute format('set local role %I', original_role);
end;
$$;

insert into auth.users (id, phone, raw_user_meta_data) values
 ('10000000-0000-4000-8000-000000000001', '201012345678', '{"is_admin":true,"is_model":true,"role":"admin","display_name":"Untrusted"}'),
 ('10000000-0000-4000-8000-000000000002', null, '{}');

select is((select phone_e164 from public.profiles where user_id = '10000000-0000-4000-8000-000000000001'), '+201012345678', 'signup normalizes bare phone digits to E.164');
select is((select account_status from public.profiles where user_id = '10000000-0000-4000-8000-000000000001'), 'ACTIVE', 'signup creates an active profile');
select ok((select display_name is null from public.profiles where user_id = '10000000-0000-4000-8000-000000000001'), 'signup does not copy a display name from auth metadata');
select ok(exists(select 1 from public.profiles where user_id = '10000000-0000-4000-8000-000000000002' and phone_e164 is null), 'signup supports a null phone');
select ok((select booking_transactional and safety_alerts and not marketing_opt_in and not rebook_reminders_opt_in from public.engagement_preferences where user_id = '10000000-0000-4000-8000-000000000001'), 'signup creates safe preference defaults');
select ok(exists(select 1 from public.engagement_preferences where user_id = '10000000-0000-4000-8000-000000000002'), 'signup creates preferences for both users');
update auth.users set phone = '201098765432' where id = '10000000-0000-4000-8000-000000000001';
select is((select phone_e164 from public.profiles where user_id = '10000000-0000-4000-8000-000000000001'), '+201098765432', 'phone changes sync to the profile');
update auth.users set phone = null where id = '10000000-0000-4000-8000-000000000001';
select ok((select phone_e164 is null from public.profiles where user_id = '10000000-0000-4000-8000-000000000001'), 'phone removal syncs to the profile');

insert into public.user_roles (user_id, role, source) values
 ('10000000-0000-4000-8000-000000000001', 'MODEL', 'test'),
 ('10000000-0000-4000-8000-000000000002', 'MODEL', 'test');
insert into public.legal_documents (doc_type, version, locale, body_md, status) values ('TERMS', 99102, 'ar', 'test', 'DRAFT');
insert into public.user_consents (user_id, consent_type, legal_document_id, granted, source)
 select u.id, 'TERMS', d.id, true, 'test' from auth.users u cross join public.legal_documents d
 where u.id in ('10000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000002') and d.doc_type = 'TERMS' and d.version = 99102;
insert into public.account_restrictions (subject_type, subject_id, scope, reason_code, starts_at, ends_at) values
 ('USER', '10000000-0000-4000-8000-000000000001', 'BOOKING_CREATE', 'test', now() - interval '1 hour', null),
 ('USER', '10000000-0000-4000-8000-000000000001', 'ACCOUNT', 'test', now() - interval '2 hours', now() - interval '1 hour'),
 ('USER', '10000000-0000-4000-8000-000000000001', 'ACCOUNT', 'test', now() + interval '1 hour', null),
 ('BRAND', '10000000-0000-4000-8000-000000000001', 'ACCOUNT', 'test', now() - interval '1 hour', null),
 ('USER', '10000000-0000-4000-8000-000000000002', 'BOOKING_CREATE', 'test', now() - interval '1 hour', null);
insert into public.user_blocks (blocker_user_id, blocked_user_id) values
 ('10000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000002'),
 ('10000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000001');
insert into private.push_devices (user_id, token_ciphertext, token_fingerprint, platform) values
 ('10000000-0000-4000-8000-000000000001', decode('0102','hex'), 'm102-test-a', 'android');

set local request.jwt.claim.sub = '10000000-0000-4000-8000-000000000001';
set local request.jwt.claims = '{"sub":"10000000-0000-4000-8000-000000000001","role":"authenticated"}';
select is((select result_value from pg_temp.identity_probe('authenticated', $$select authz.auth_uid()::text$$)), '10000000-0000-4000-8000-000000000001', 'helper derives the authenticated user');
select is((select result_value from pg_temp.identity_probe('authenticated', $$select authz.auth_is_active()$$)), 'true', 'active helper recognizes an active profile');
select is((select result_value from pg_temp.identity_probe('authenticated', $$select count(*) from public.profiles$$)), '1', 'AT-49 user A reads only their profile');
select is((select result_value from pg_temp.identity_probe('authenticated', $$select count(*) from public.user_roles$$)), '1', 'user A reads only their roles');
select is((select result_value from pg_temp.identity_probe('authenticated', $$select count(*) from public.user_consents$$)), '1', 'user A reads only their consents');
select is((select result_value from pg_temp.identity_probe('authenticated', $$select count(*) from public.engagement_preferences$$)), '1', 'user A reads only their preferences');
select is((select result_value from pg_temp.identity_probe('authenticated', $$select count(*) from public.account_restrictions$$)), '1', 'only current own USER restrictions are visible');
select is((select result_value from pg_temp.identity_probe('authenticated', $$select count(*) from public.user_blocks where blocker_user_id = '10000000-0000-4000-8000-000000000001'$$)), '1', 'outbound block is visible');
select is((select result_value from pg_temp.identity_probe('authenticated', $$select count(*) from public.user_blocks where blocker_user_id = '10000000-0000-4000-8000-000000000002'$$)), '0', 'inbound block is hidden');
select is((select result_state from pg_temp.identity_probe('authenticated', $$select * from private.push_devices$$)), '42501', 'authenticated cannot read private devices');
select is((select result_state from pg_temp.identity_probe('anon', $$select * from private.push_devices$$)), '42501', 'anon cannot read private devices');
select is((select result_state from pg_temp.identity_probe('anon', $$select authz.auth_uid()$$)), '42501', 'anon cannot execute identity helper');
select is((select result_state from pg_temp.identity_probe('anon', $$select * from public.profiles$$)), '42501', 'anon cannot read profiles');
create temporary table initial_profile_version as select version from public.profiles where user_id = '10000000-0000-4000-8000-000000000001';
select is((select result_state from pg_temp.identity_probe('authenticated', $$update public.profiles set display_name = 'A' where user_id = '10000000-0000-4000-8000-000000000001'$$)), '23514', 'display name rejects values shorter than two characters');
select is((select result_value from pg_temp.identity_probe('authenticated', $$update public.profiles set display_name = 'Client A' where user_id = '10000000-0000-4000-8000-000000000001' returning display_name$$)), 'Client A', 'user updates own display name');
select ok((select p.version > i.version from public.profiles p cross join initial_profile_version i where p.user_id = '10000000-0000-4000-8000-000000000001'), 'changing profile advances its version');
do $$
begin
  if to_regclass('public.media_assets') is not null then
    insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status)
    values ('10000000-0000-4000-8000-000000000101','USER','10000000-0000-4000-8000-000000000001',
      'private-media','test/identity/avatar-full','test/identity/avatar-thumb','image/webp',100,100,100,'READY');
  end if;
end;
$$;
select is((select result_value from pg_temp.identity_probe('authenticated', $$update public.profiles set avatar_media_id = '10000000-0000-4000-8000-000000000101' where user_id = '10000000-0000-4000-8000-000000000001' returning avatar_media_id$$)), '10000000-0000-4000-8000-000000000101', 'user updates own avatar');
select is((select result_value from pg_temp.identity_probe('authenticated', $$update public.profiles set display_name = 'intrusion' where user_id = '10000000-0000-4000-8000-000000000002' returning display_name$$)), null, 'user cannot update another profile');
select is((select display_name from public.profiles where user_id = '10000000-0000-4000-8000-000000000002'), null, 'other profile remains unchanged');
select is((select result_state from pg_temp.identity_probe('authenticated', $$update public.profiles set account_status = 'ACTIVE' where user_id = '10000000-0000-4000-8000-000000000001'$$)), '42501', 'account status is not client editable');
select is((select result_state from pg_temp.identity_probe('authenticated', $$update public.profiles set phone_e164 = '+201000000000' where user_id = '10000000-0000-4000-8000-000000000001'$$)), '42501', 'phone is not client editable');
select is((select result_value from pg_temp.identity_probe('authenticated', $$
  select is_client and brand_memberships = '[]'::jsonb and not is_model and not is_admin
  from public.v_my_capabilities
$$)), 'true', 'capabilities ignore auth metadata and informational roles');
select ok((select reloptions @> array['security_invoker=true'] from pg_class where oid = 'public.v_my_capabilities'::regclass), 'capabilities view uses invoker security');
select ok(not exists(select 1 from pg_policies where schemaname in ('public','private') and (coalesce(qual,'') || coalesce(with_check,'')) ilike '%raw_user_meta_data%'), 'policies do not trust user metadata');

insert into public.account_restrictions (subject_type, subject_id, scope, reason_code, starts_at)
values ('USER', '10000000-0000-4000-8000-000000000001', 'ACCOUNT', 'test-account', now() - interval '1 hour');
select is((select result_value from pg_temp.identity_probe('authenticated', $$select authz.auth_is_active()$$)), 'false', 'current account restriction disables an active profile');
select is((select result_value from pg_temp.identity_probe('authenticated', $$update public.profiles set display_name = 'Restricted update' where user_id = '10000000-0000-4000-8000-000000000001' returning display_name$$)), null, 'current restriction prevents self update');
update public.account_restrictions set ends_at = now() where reason_code = 'test-account';
select is((select result_value from pg_temp.identity_probe('authenticated', $$select authz.auth_is_active()$$)), 'true', 'restriction end restores access at the end boundary');
select throws_ok($$update public.engagement_preferences set safety_alerts = false$$,
  '23514', null, 'mandatory safety notifications remain on');

set local request.jwt.claim.sub = '10000000-0000-4000-8000-000000000002';
set local request.jwt.claims = '{"sub":"10000000-0000-4000-8000-000000000002","role":"authenticated"}';
select is((select result_value from pg_temp.identity_probe('authenticated', $$select count(*) from public.profiles where user_id = '10000000-0000-4000-8000-000000000001'$$)), '0', 'user B cannot see user A');
select is((select result_value from pg_temp.identity_probe('authenticated', $$select count(*) from public.user_blocks where blocker_user_id = '10000000-0000-4000-8000-000000000002'$$)), '1', 'user B sees their outbound block');
update public.profiles set account_status = 'SUSPENDED' where user_id = '10000000-0000-4000-8000-000000000002';
select is((select result_value from pg_temp.identity_probe('authenticated', $$select authz.auth_is_active()$$)), 'false', 'inactive profile fails active helper');
select is((select result_value from pg_temp.identity_probe('authenticated', $$
  select not is_client and brand_memberships = '[]'::jsonb and not is_model and not is_admin
  from public.v_my_capabilities
$$)), 'true', 'inactive profile retains its capability row with access disabled');
select is((select result_value from pg_temp.identity_probe('authenticated', $$update public.profiles set display_name = 'inactive' where user_id = '10000000-0000-4000-8000-000000000002' returning display_name$$)), null, 'inactive user cannot update profile');
update public.profiles set account_status = 'ACTIVE' where user_id = '10000000-0000-4000-8000-000000000002';
update auth.users set phone = '201076543210' where id = '10000000-0000-4000-8000-000000000002';
update auth.users set deleted_at = now() where id = '10000000-0000-4000-8000-000000000002';
select is((select result_value from pg_temp.identity_probe('authenticated', $$select authz.auth_is_active()$$)), 'false', 'a soft-deleted Auth user is inactive even with an existing profile');
select ok((select phone_e164 is null from public.profiles where user_id = '10000000-0000-4000-8000-000000000002'), 'soft deletion clears the copied phone');
set local request.jwt.claim.sub = '';
set local request.jwt.claims = '{}';
select is((select result_value from pg_temp.identity_probe('authenticated', $$select authz.auth_is_active()$$)), 'false', 'active helper fails closed without a subject');
select is((select result_value from pg_temp.identity_probe('authenticated', $$select count(*) from public.v_my_capabilities$$)), '0', 'capabilities are absent without a subject');
select * from finish();
rollback;
