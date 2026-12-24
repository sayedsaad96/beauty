begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
insert into auth.users(id,phone,phone_confirmed_at) values
 ('90200000-0000-4000-8000-000000000001',null,null),
 ('90200000-0000-4000-8000-000000000002',null,null),
 ('90200000-0000-4000-8000-000000000003','+12025550191',now()),
 ('90200000-0000-4000-8000-000000000004','+12025550192',now());
insert into public.admin_staff_memberships(user_id,staff_role) values
 ('90200000-0000-4000-8000-000000000001','OWNER_SUPERADMIN'),
 ('90200000-0000-4000-8000-000000000002','TRUST_SAFETY');
update public.profiles set is_test=true where user_id='90200000-0000-4000-8000-000000000004';
insert into public.user_roles(user_id,role,source) values
 ('90200000-0000-4000-8000-000000000003','MODEL','FIXTURE'),
 ('90200000-0000-4000-8000-000000000004','MODEL','FIXTURE');
insert into public.model_profiles(user_id,display_name) values
 ('90200000-0000-4000-8000-000000000003','Live fixture'),
 ('90200000-0000-4000-8000-000000000004','Excluded fixture');
insert into public.brands(id,brand_type,name,slug) values
 ('90200000-0000-4000-8000-000000000011','BEAUTY_CENTER','Live fixture','live-overview-fixture'),
 ('90200000-0000-4000-8000-000000000012','BEAUTY_CENTER','Synthetic fixture','test-overview-fixture');
insert into public.brand_memberships(brand_id,user_id,member_role,status) values
 ('90200000-0000-4000-8000-000000000011','90200000-0000-4000-8000-000000000003','OWNER','ACTIVE'),
 ('90200000-0000-4000-8000-000000000012','90200000-0000-4000-8000-000000000004','OWNER','ACTIVE');
insert into public.branches(id,brand_id,name) values
 ('90200000-0000-4000-8000-000000000021','90200000-0000-4000-8000-000000000011','Live fixture branch'),
 ('90200000-0000-4000-8000-000000000022','90200000-0000-4000-8000-000000000012','Synthetic fixture branch');
insert into public.content_reports(reporter_user_id,target_type,target_id,reason_code) values
 ('90200000-0000-4000-8000-000000000003','BRAND','90200000-0000-4000-8000-000000000011','SPAM'),
 ('90200000-0000-4000-8000-000000000004','BRAND','90200000-0000-4000-8000-000000000012','SPAM');

select throws_ok($$select command.record_sms_otp_outcome(repeat('a',64),'SENT',false)$$,
  'P0001','SMS_HOOK_CONTEXT_REQUIRED','SMS metrics require a verified provider transaction');
select set_config('beauty.command_context',jsonb_build_object('principal_kind','provider','provider','supabase_auth',
  'scope','auth.send_sms','transaction_id',pg_current_xact_id()::text)::text,true);
select command.record_sms_otp_outcome(repeat('a',64),'SENT',false);
select command.record_sms_otp_outcome(repeat('a',64),'SENT',false);
select command.record_sms_otp_outcome(repeat('b',64),'FAILED',true);
select command.record_sms_otp_outcome(repeat('c',64),'FAILED',false);
select is((select count(*) from private.otp_events),3::bigint,'hook receipt is counted once');
select ok(not has_table_privilege('authenticated','private.otp_events','SELECT'),'OTP logs are private');

set local role authenticated;
set local request.jwt.claim.sub='90200000-0000-4000-8000-000000000001';
set local request.jwt.claims='{"sub":"90200000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal1"}';
select is((select count(*) from public.v_admin_overview),0::bigint,'owner overview requires AAL2');
set local request.jwt.claim.sub='90200000-0000-4000-8000-000000000002';
set local request.jwt.claims='{"sub":"90200000-0000-4000-8000-000000000002","role":"authenticated","aal":"aal2"}';
select is((select count(*) from public.v_admin_overview),0::bigint,'AAL2 Trust and Safety staff cannot read the owner overview');
set local request.jwt.claim.sub='90200000-0000-4000-8000-000000000001';
set local request.jwt.claims='{"sub":"90200000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal2"}';
select is((select metrics->'accounts'->'MODEL'->>'registered' from public.v_admin_overview),'1','registered role count excludes test accounts');
select is((select metrics->'accounts'->'MODEL'->>'activated' from public.v_admin_overview),'1','verified active accounts contribute activation');
select is((select metrics->'brands'->>'DRAFT' from public.v_admin_overview),'1','synthetic brand owner is excluded');
select is((select metrics->'branches'->>'ACTIVE' from public.v_admin_overview),'1','branches under synthetic brands are excluded');
select is((select metrics->'models'->>'PENDING_REVIEW' from public.v_admin_overview),'1','synthetic models are excluded');
select is((select metrics->'open_reports'->>'NORMAL' from public.v_admin_overview),'1','synthetic reports are excluded');
select is((select metrics->'otp_24h'->>'sent' from public.v_admin_overview),'1','SMS counts deduplicate provider receipts');
select is((select metrics->'otp_24h'->>'failed' from public.v_admin_overview),'1','the SMS metric excludes synthetic failures');
select ok((select not (metrics ? 'revenue') and not (metrics ? 'mrr') from public.v_admin_overview),
  'promotions do not appear as revenue');
reset role;
select * from finish();
rollback;
