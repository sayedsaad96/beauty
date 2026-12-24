begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
select has_table('public','brands','brands exist');
select has_table('public','brand_memberships','memberships exist');
select has_table('public','branch_permissions','branch permissions exist');
select has_table('public','brand_trust_checks','trust checks exist');
select has_table('public','brand_ownership_recovery_requests','recovery requests exist');
select has_view('public','v_public_brands','public brands view exists');
select has_function('authz','auth_brand_role',array['uuid'],'brand role helper exists');
select has_function('authz','auth_brand_can',array['uuid','uuid','text'],'brand permission helper exists');
select has_function('authz','auth_brand_trusted',array['uuid'],'brand trust helper exists');
create function pg_temp.brand_probe(client_role name, statement text, out result_state text, out result_value text)
language plpgsql as $$
declare original_role name := current_user;
begin
  execute format('set local role %I', client_role);
  begin
    execute statement into result_value;
    result_state := '00000';
  exception when others then get stacked diagnostics result_state = returned_sqlstate;
  end;
  execute format('set local role %I', original_role);
end;
$$;
insert into auth.users (id, raw_user_meta_data) values
 ('20100000-0000-4000-8000-000000000001','{}'),
 ('20100000-0000-4000-8000-000000000002','{}'),
 ('20100000-0000-4000-8000-000000000003','{}'),
 ('20100000-0000-4000-8000-000000000004','{}');
insert into public.brands (id, name, slug, brand_type, trust_status) values
 ('20100000-0000-4000-8000-000000000101','Brand A','brand-a','MAKEUP_ARTIST','ACTIVE'),
 ('20100000-0000-4000-8000-000000000102','Brand B','brand-b','BEAUTY_CENTER','NOT_REQUESTED');
insert into public.brand_memberships (id, brand_id, user_id, member_role, status) values
 ('20100000-0000-4000-8000-000000000201','20100000-0000-4000-8000-000000000101','20100000-0000-4000-8000-000000000001','OWNER','ACTIVE'),
 ('20100000-0000-4000-8000-000000000202','20100000-0000-4000-8000-000000000101','20100000-0000-4000-8000-000000000002','MANAGER','ACTIVE'),
 ('20100000-0000-4000-8000-000000000203','20100000-0000-4000-8000-000000000102','20100000-0000-4000-8000-000000000003','OWNER','ACTIVE'),
 ('20100000-0000-4000-8000-000000000204','20100000-0000-4000-8000-000000000102','20100000-0000-4000-8000-000000000004','MANAGER','INVITED');
insert into public.branches (id, brand_id, name) values ('20100000-0000-4000-8000-000000000301','20100000-0000-4000-8000-000000000101','Fixture branch');
insert into public.branches (id, brand_id, name) values ('20100000-0000-4000-8000-000000000302','20100000-0000-4000-8000-000000000101','Second fixture branch');
insert into public.branch_permissions (membership_id,branch_id,permission) values
 ('20100000-0000-4000-8000-000000000202','20100000-0000-4000-8000-000000000301','BOOKINGS_VIEW'),
 ('20100000-0000-4000-8000-000000000202',null,'BOOKINGS_MANAGE');
select throws_ok($$insert into public.brands (name,slug,brand_type) values ('Duplicate','brand-a','MAKEUP_ARTIST')$$, '23505', null, 'slug is unique');
select throws_ok($$insert into public.brands (name,slug,brand_type) values ('Upper','Brand-Upper','MAKEUP_ARTIST')$$, '23514', null, 'slug requires lowercase');
select throws_ok($$insert into public.brand_memberships (brand_id,user_id,member_role,status) values ('20100000-0000-4000-8000-000000000101','20100000-0000-4000-8000-000000000004','OWNER','ACTIVE')$$, '23505', null, 'one active owner per brand');
select throws_ok($$insert into public.brand_memberships (brand_id,user_id,member_role,status) values ('20100000-0000-4000-8000-000000000102','20100000-0000-4000-8000-000000000001','OWNER','ACTIVE')$$, '23505', null, 'one active brand owned per user');
select throws_ok($$insert into public.branches (id, brand_id, name) values ('20100000-0000-4000-8000-000000000301','20100000-0000-4000-8000-000000000101','Fixture branch');
insert into public.branches (id, brand_id, name) values ('20100000-0000-4000-8000-000000000302','20100000-0000-4000-8000-000000000101','Second fixture branch');
insert into public.branch_permissions (membership_id,branch_id,permission) values ('20100000-0000-4000-8000-000000000202',null,'BOOKINGS_MANAGE')$$, '23505', null, 'all-branch grants are unique');
set local request.jwt.claim.sub = '20100000-0000-4000-8000-000000000001';
set local request.jwt.claims = '{"sub":"20100000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal1"}';
select is((select result_value from pg_temp.brand_probe('authenticated',$$select count(*) from public.brands$$)), '1', 'owner sees only own brand');
select is((select result_value from pg_temp.brand_probe('authenticated',$$select count(*) from public.brand_memberships$$)), '2', 'owner sees brand members');
select is((select result_value from pg_temp.brand_probe('authenticated',$$select authz.auth_brand_role('20100000-0000-4000-8000-000000000101')$$)), 'OWNER', 'owner role resolves');
select is((select result_value from pg_temp.brand_probe('postgres',$$select authz.auth_brand_can('20100000-0000-4000-8000-000000000101',null,'CRM_VIEW')$$)), 'true', 'owner has known permission');
select is((select result_value from pg_temp.brand_probe('postgres',$$select authz.auth_brand_can('20100000-0000-4000-8000-000000000101',null,'MADE_UP')$$)), 'false', 'owner does not authorize unknown permission');
select is((select result_value from pg_temp.brand_probe('authenticated',$$select jsonb_array_length(brand_memberships) from public.v_my_capabilities$$)), '1', 'owner capability includes own brand');
set local request.jwt.claim.sub = '20100000-0000-4000-8000-000000000002';
set local request.jwt.claims = '{"sub":"20100000-0000-4000-8000-000000000002","role":"authenticated","aal":"aal1"}';
select is((select result_value from pg_temp.brand_probe('authenticated',$$select count(*) from public.brand_memberships$$)), '1', 'manager sees only own membership');
select is((select result_value from pg_temp.brand_probe('authenticated',$$select count(*) from public.brands$$)), '1', 'manager cannot see another brand');
select is((select result_value from pg_temp.brand_probe('postgres',$$select authz.auth_brand_can('20100000-0000-4000-8000-000000000101','20100000-0000-4000-8000-000000000301','BOOKINGS_VIEW')$$)), 'true', 'manager has assigned branch grant');
select is((select result_value from pg_temp.brand_probe('postgres',$$select authz.auth_brand_can('20100000-0000-4000-8000-000000000101','20100000-0000-4000-8000-000000000302','BOOKINGS_VIEW')$$)), 'false', 'manager cannot use grant at another branch');
select is((select result_value from pg_temp.brand_probe('postgres',$$select authz.auth_brand_can('20100000-0000-4000-8000-000000000101','20100000-0000-4000-8000-000000000302','BOOKINGS_MANAGE')$$)), 'true', 'all-branch grant applies to another branch');
select is((select result_value from pg_temp.brand_probe('postgres',$$select authz.auth_brand_can('20100000-0000-4000-8000-000000000101',null,'CRM_VIEW')$$)), 'false', 'ungranted permission denied');
select is((select result_value from pg_temp.brand_probe('postgres',$$select authz.auth_brand_can('20100000-0000-4000-8000-000000000101',null,'BOOKINGS_MANAGE')$$)), 'true', 'global grant permits global scope');
select is((select result_value from pg_temp.brand_probe('postgres',$$select authz.auth_brand_can('20100000-0000-4000-8000-000000000101',null,'BOOKINGS_VIEW')$$)), 'false', 'branch grant does not permit global scope');
select is((select result_value from pg_temp.brand_probe('postgres',$$select authz.auth_brand_trusted('20100000-0000-4000-8000-000000000101')$$)), 'true', 'active trust grants trusted state');
select is((select result_value from pg_temp.brand_probe('authenticated',$$select brand_memberships->0->'branch_ids'->>0 from public.v_my_capabilities$$)), '20100000-0000-4000-8000-000000000301', 'capabilities expose assigned branch IDs');
select is((select result_state from pg_temp.brand_probe('authenticated',$$update public.brands set name = 'spoofed'$$)), '42501', 'client cannot update brand directly');
insert into public.account_restrictions (subject_type,subject_id,scope,reason_code) values ('BRAND','20100000-0000-4000-8000-000000000101','MODEL_DIRECTORY','TEST');
select is((select result_value from pg_temp.brand_probe('postgres',$$select authz.auth_brand_trusted('20100000-0000-4000-8000-000000000101')$$)), 'false', 'directory restriction overrides trust');
update public.brand_memberships set status='REVOKED' where id='20100000-0000-4000-8000-000000000202';
select is((select result_value from pg_temp.brand_probe('authenticated',$$select count(*) from public.brands$$)), '0', 'revocation immediately removes brand access');
set local request.jwt.claim.sub = '20100000-0000-4000-8000-000000000004';
set local request.jwt.claims = '{"sub":"20100000-0000-4000-8000-000000000004","role":"authenticated","aal":"aal1"}';
select is((select result_value from pg_temp.brand_probe('authenticated',$$select count(*) from public.brands$$)), '0', 'invited member has no brand access');
select is((select result_value from pg_temp.brand_probe('anon',$$select count(*) from public.v_public_brands$$)), '0', 'drafts absent from public projection');
select is((select result_state from pg_temp.brand_probe('anon',$$select count(*) from public.brands$$)), '42501', 'anonymous role cannot read raw brands');
update public.brands set brand_status='PUBLISHED', published_at=now() where id='20100000-0000-4000-8000-000000000101';
select is((select result_value from pg_temp.brand_probe('anon',$$select count(*) from public.v_public_brands$$)), '1', 'publication exposes public projection');
select is((select result_value from pg_temp.brand_probe('anon',$$select count(*) from public.public_brand_projection$$)), '1', 'direct projection contains only publishable data');
update public.brands set name='Updated' where id='20100000-0000-4000-8000-000000000101';
select is((select result_value from pg_temp.brand_probe('anon',$$select name from public.v_public_brands$$)), 'Updated', 'public projection tracks changes');
update public.brands set brand_status='RESTRICTED' where id='20100000-0000-4000-8000-000000000101';
select is((select result_value from pg_temp.brand_probe('anon',$$select count(*) from public.v_public_brands$$)), '0', 'restriction withdraws public projection');
select is((select result_state from pg_temp.brand_probe('authenticated',$$select invite_token_hash from public.brand_memberships$$)), '42501', 'clients cannot read invite token hashes');
select ok(not has_function_privilege('authenticated','authz.auth_brand_can(uuid,uuid,text)','execute'), 'brand permission helper is server-only until needed by a policy');
select ok(not has_function_privilege('authenticated','authz.auth_brand_trusted(uuid)','execute'), 'brand trust helper is server-only until needed by a policy');
select * from finish();
rollback;






