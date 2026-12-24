begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
select has_function('command','staff_auth_begin',array['jsonb'],'staff Auth begin exists');
select has_function('command','staff_auth_finish',array['jsonb','uuid','uuid','uuid[]'],'staff Auth finish exists');
create function pg_temp.ctx(actor uuid) returns text language sql as $$
 select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated','actor_id',actor,
 'aal','aal2','scope','admin.manageStaff','transaction_id',pg_current_xact_id()::text,
 'verified_mfa_time',to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS"Z"'))::text,true)
$$;
create function pg_temp.req(target uuid, key uuid, payload jsonb, version integer default null)
returns jsonb language sql as $$ select jsonb_build_object('command','admin.manageStaff','request_id',key,
 'idempotency_key',key,'aggregate_id',target,'expected_version',version,'payload',payload) $$;
insert into auth.users(id,phone,raw_user_meta_data) values
 ('11400000-0000-4000-8000-000000000051',null,'{}'),
 ('11400000-0000-4000-8000-000000000052',null,'{}'),
 ('11400000-0000-4000-8000-000000000053',null,'{}');
insert into public.admin_staff_memberships(user_id,staff_role,status) values
 ('11400000-0000-4000-8000-000000000051','OWNER_SUPERADMIN','ACTIVE'),
 ('11400000-0000-4000-8000-000000000052','OWNER_SUPERADMIN','ACTIVE'),
 ('11400000-0000-4000-8000-000000000053','TRUST_SAFETY','ACTIVE');
insert into auth.mfa_factors(id,user_id,factor_type,status) values
 ('11400000-0000-4000-8000-000000000201','11400000-0000-4000-8000-000000000053','totp','verified');
select pg_temp.ctx('11400000-0000-4000-8000-000000000051');
create temp table reset_req as select pg_temp.req('11400000-0000-4000-8000-000000000053','11400000-0000-4000-8000-000000000101','{"action":"resetMfa","reason_code":"LOST_DEVICE"}',1) as req;
create temp table reset_begin as select command.staff_auth_begin((select req from reset_req)) as value;
select is((select value->>'state' from reset_begin),'IN_PROGRESS','reset begins a durable operation');
select is((select value->'factor_ids'->>0 from reset_begin),'11400000-0000-4000-8000-000000000201','reset snapshots target TOTP factor');
select throws_ok($$select command.staff_auth_begin((select req from reset_req))$$,'P0001','STAFF_AUTH_IN_PROGRESS','active lease blocks concurrent duplicate');
select ok(authz._staff_mfa_reset_pending('11400000-0000-4000-8000-000000000053'),'pending reset blocks admin access');
select throws_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000053','11400000-0000-4000-8000-000000000101','{"action":"suspend","reason_code":"STAFF_REVIEW"}',1))$$,'P0001','IDEMPOTENCY_KEY_REUSED','staff mutations and Auth actions share an idempotency namespace');
select throws_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000053','11400000-0000-4000-8000-000000000106','{"action":"suspend","reason_code":"STAFF_REVIEW"}',1))$$,'P0001','STAFF_AUTH_IN_PROGRESS','another staff mutation cannot strand the reset version');
select throws_ok($$select command.staff_auth_finish((select req from reset_req),(select (value->>'lease_id')::uuid from reset_begin),null,array['11400000-0000-4000-8000-000000000201'::uuid])$$,'P0001','STAFF_MFA_RESET_UNVERIFIED','factor remaining prevents reset finish');
insert into auth.mfa_factors(id,user_id,factor_type,status) values
 ('11400000-0000-4000-8000-000000000202','11400000-0000-4000-8000-000000000053','totp','unverified');
update private.staff_auth_operations set lease_until=clock_timestamp()-interval '1 second' where id=(select (value->>'operation_id')::uuid from reset_begin);
create temp table reset_retry as select command.staff_auth_begin((select req from reset_req)) as value;
select isnt((select value->>'lease_id' from reset_begin),(select value->>'lease_id' from reset_retry),'expired reset retry gets new lease');
select is((select value->'factor_ids'->>1 from reset_retry),'11400000-0000-4000-8000-000000000202','retry includes TOTP enrolled mid-reset');
select throws_ok($$select command.staff_auth_finish((select req from reset_req),(select (value->>'lease_id')::uuid from reset_begin),null,array['11400000-0000-4000-8000-000000000201'::uuid])$$,'P0001','STAFF_AUTH_LEASE_EXPIRED','old lease cannot finish');
delete from auth.mfa_factors where id in ('11400000-0000-4000-8000-000000000201','11400000-0000-4000-8000-000000000202');
create temp table reset_result as select command.staff_auth_finish((select req from reset_req),(select (value->>'lease_id')::uuid from reset_retry),null,array['11400000-0000-4000-8000-000000000201'::uuid,'11400000-0000-4000-8000-000000000202'::uuid]) as value;
select is((select value->>'state' from reset_result),'MFA_RESET','reset completion records MFA_RESET');
select ok(authz._staff_mfa_reset_pending('11400000-0000-4000-8000-000000000053'),'completed reset is ineligible until new factor');
select ok(not authz._staff_mfa_allowed('11400000-0000-4000-8000-000000000053',now()-interval '1 minute'),'old MFA cannot authorize after reset');
select ok(not authz._staff_mfa_allowed('11400000-0000-4000-8000-000000000053',clock_timestamp()+interval '1 second'),'timestamp alone is insufficient without a new verified factor');
insert into auth.mfa_factors(id,user_id,factor_type,status,created_at) values
 ('11400000-0000-4000-8000-000000000203','11400000-0000-4000-8000-000000000053','totp','verified',clock_timestamp());
select ok(authz._staff_mfa_allowed('11400000-0000-4000-8000-000000000053',clock_timestamp()),'fresh verification can restore admin access after new enrollment');
select is(command.staff_auth_finish((select req from reset_req),(select (value->>'lease_id')::uuid from reset_retry),null,array['11400000-0000-4000-8000-000000000201'::uuid]),(select value from reset_result),'finish is idempotent');
create temp table invite_req as select pg_temp.req(null,'11400000-0000-4000-8000-000000000102','{"action":"invite","reason_code":"STAFF_ADD","email":"test-staff@example.invalid","staff_role":"TRUST_SAFETY"}') as req;
create temp table invite_begin as select command.staff_auth_begin((select req from invite_req)) as value;
select is((select value->>'send_invite' from invite_begin),'true','first invite gets provider authorization');
update private.staff_auth_operations set lease_until=clock_timestamp()-interval '1 second' where id=(select (value->>'operation_id')::uuid from invite_begin);
select throws_ok($$select command.staff_auth_begin((select req from invite_req))$$,'P0001','STAFF_INVITE_RECONCILIATION_REQUIRED','ambiguous invite never automatically resent');
insert into auth.users(id,email,invited_at,created_at,raw_user_meta_data) select '11400000-0000-4000-8000-000000000054','test-staff@example.invalid',clock_timestamp(),clock_timestamp(),jsonb_build_object('beauty_staff_invite_operation',value->>'operation_id') from invite_begin;
create temp table invite_retry as select command.staff_auth_begin((select req from invite_req)) as value;
select is((select value->>'send_invite' from invite_retry),'false','correlated invite retry does not resend');
select is((select value->>'invited_user_id' from invite_retry),'11400000-0000-4000-8000-000000000054','retry finds correlated invited user');
create temp table invite_result as select command.staff_auth_finish((select req from invite_req),(select (value->>'lease_id')::uuid from invite_retry),'11400000-0000-4000-8000-000000000054','{}'::uuid[]) as value;
select is((select value->>'state' from invite_result),'INVITED','verified invite finishes');
select is((select staff_role::text from public.admin_staff_memberships where user_id='11400000-0000-4000-8000-000000000054'),'TRUST_SAFETY','invite creates only trust safety staff');
select ok((select email is null from private.staff_auth_operations where id=(select (value->>'operation_id')::uuid from invite_begin)),'completed operation clears the invite address');
select ok(not exists(select 1 from public.audit_events where action_code like 'admin.manageStaff.%' and (coalesce(after::text,'') like '%test-staff@example.invalid%' or coalesce(before::text,'') like '%test-staff@example.invalid%')),'audit contains no invite email');
select ok(has_function_privilege('edge_command','command.staff_auth_begin(jsonb)','execute') and not has_function_privilege('authenticated','command.staff_auth_begin(jsonb)','execute'),'only Edge can begin Auth operation');
select * from finish();
rollback;

