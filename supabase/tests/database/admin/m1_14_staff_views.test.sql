begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select plan(11);

create function pg_temp.staff_read(statement text) returns text language plpgsql as $$
declare result text;
begin
  set local role authenticated;
  execute statement into result;
  reset role;
  return result;
end;
$$;

insert into auth.users(id, email, email_confirmed_at, last_sign_in_at) values
  ('11400000-0000-4000-8000-000000000071', 'owner@example.invalid', now(), now()),
  ('11400000-0000-4000-8000-000000000072', 'safety@example.invalid', null, null),
  ('11400000-0000-4000-8000-000000000073', 'visitor@example.invalid', now(), null);
insert into public.admin_staff_memberships (user_id, staff_role) values
  ('11400000-0000-4000-8000-000000000071', 'OWNER_SUPERADMIN'),
  ('11400000-0000-4000-8000-000000000072', 'TRUST_SAFETY');
insert into auth.mfa_factors(id, user_id, factor_type, status) values
  ('11400000-0000-4000-8000-000000000074', '11400000-0000-4000-8000-000000000071', 'totp', 'verified');
insert into private.staff_auth_operations (actor_id,idempotency_key,fingerprint,action,reason_code,target_user_id,response)
values ('11400000-0000-4000-8000-000000000071', '11400000-0000-4000-8000-000000000075', 'fixture', 'invite', 'STAFF_APPROVED', '11400000-0000-4000-8000-000000000072', '{}');

select ok(not has_table_privilege('anon', 'public.v_admin_staff', 'select'), 'anonymous users cannot read the staff directory');
select ok(not has_table_privilege('anon', 'public.v_my_staff_invitation', 'select'), 'a verified session is required to check an invitation');
select set_config('request.jwt.claim.sub', '11400000-0000-4000-8000-000000000071', true);
select set_config('request.jwt.claims', '{"sub":"11400000-0000-4000-8000-000000000071","role":"authenticated","aal":"aal1"}', true);
select is(pg_temp.staff_read('select count(*) from public.v_admin_staff'), '0', 'AT-57 owner without MFA cannot view the directory');
select is(pg_temp.staff_read('select count(*) from public.v_my_staff_invitation'), '0', 'a staff member without a completed invite cannot use the invite form');
select set_config('request.jwt.claims', '{"sub":"11400000-0000-4000-8000-000000000071","role":"authenticated","aal":"aal2"}', true);
select is(pg_temp.staff_read('select count(*) from public.v_admin_staff'), '2', 'AT-57 the owner can list staff only');
select is(pg_temp.staff_read($$select has_verified_totp and email_confirmed and last_sign_in_at is not null from public.v_admin_staff where staff_role = 'OWNER_SUPERADMIN'$$), 'true', 'directory identifies verified TOTP and activity');
select is(pg_temp.staff_read($$select not email_confirmed and not has_verified_totp from public.v_admin_staff where staff_role = 'TRUST_SAFETY'$$), 'true', 'directory shows the pending invited account');
select set_config('request.jwt.claim.sub', '11400000-0000-4000-8000-000000000072', true);
select set_config('request.jwt.claims', '{"sub":"11400000-0000-4000-8000-000000000072","role":"authenticated","aal":"aal2"}', true);
select is(pg_temp.staff_read('select count(*) from public.v_admin_staff'), '0', 'AT-57 Trust & Safety cannot read the staff directory');
select set_config('request.jwt.claims', '{"sub":"11400000-0000-4000-8000-000000000072","role":"authenticated","aal":"aal1"}', true);
select is(pg_temp.staff_read('select user_id from public.v_my_staff_invitation'), '11400000-0000-4000-8000-000000000072', 'invite check returns only the current verified invitee');
update public.admin_staff_memberships set status = 'SUSPENDED' where user_id = '11400000-0000-4000-8000-000000000072';
select is(pg_temp.staff_read('select count(*) from public.v_my_staff_invitation'), '0', 'a suspended invitation cannot be accepted');
select set_config('request.jwt.claim.sub', '11400000-0000-4000-8000-000000000073', true);
select set_config('request.jwt.claims', '{"sub":"11400000-0000-4000-8000-000000000073","role":"authenticated","aal":"aal1"}', true);
select is(pg_temp.staff_read('select count(*) from public.v_my_staff_invitation'), '0', 'an ordinary Auth user cannot look up another invitation');

select * from finish();
rollback;
