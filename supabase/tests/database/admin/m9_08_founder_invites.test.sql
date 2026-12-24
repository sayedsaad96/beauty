begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant usage on schema extensions to authenticated;
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment='local';
\ir ../../fixtures/m9_08_founder_http.sql
create function pg_temp.ctx(actor uuid,scope text) returns text language sql as $$ select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated','actor_id',actor,'scope',scope,'aal','aal2','verified_mfa_time',to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),'transaction_id',pg_current_xact_id()::text)::text,true); $$;
create function pg_temp.req(cmd text,target uuid,ver integer,p jsonb) returns jsonb language sql as $$ select jsonb_build_object('command',cmd,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),'aggregate_id',target,'expected_version',ver,'payload',p); $$;
select pg_temp.ctx('90800000-0000-4000-8000-000000000002','admin.issueFounderInvite');
select throws_ok($$select command.admin_issue_founder_invite(pg_temp.req('admin.issueFounderInvite',null,null,'{"seat_limit":1,"expires_at":"2100-01-01T00:00:00Z","target_role":"MODEL"}'::jsonb))$$,'P0001','ADMIN_PERMISSION_REQUIRED','trust and safety cannot issue founder invitations');
select pg_temp.ctx('90800000-0000-4000-8000-000000000001','admin.issueFounderInvite');
create temp table invite as select x.req,command.admin_issue_founder_invite(x.req) result from (select pg_temp.req('admin.issueFounderInvite',null,null,
  '{"seat_limit":1,"expires_at":"2100-01-01T00:00:00Z","target_role":"MODEL","invitation_batch_id":"90800000-0000-4000-8000-000000000010"}') req) x;
select is((select result->>'state' from invite),'ACTIVE','owner issues an active founder invite');
select ok((select ((result->>'next_action')::jsonb ? 'code') from invite),'issue returns code only as one-time next action');
select is((select command.admin_issue_founder_invite(jsonb_set(req,'{request_id}',to_jsonb(gen_random_uuid()))) from invite)->>'next_action',null::text,'idempotent issue receipt does not persist code');
create function pg_temp.claim_req(p_role text default 'MODEL') returns jsonb language sql as $$
  select pg_temp.req('founder.claimInvite',null,null,jsonb_build_object('code',(result->>'next_action')::jsonb->>'code',
    'target_role',p_role)) from invite;
$$;
select ok(exists(select 1 from public.campaign_invites i cross join invite t
  where i.id=(t.result->>'entity_id')::uuid and i.code_hash=encode(sha256(convert_to((t.result->>'next_action')::jsonb->>'code','UTF8')),'hex')
    and i.code_hint=right((t.result->>'next_action')::jsonb->>'code',4)),'only the code hash and hint are stored on issue');
select pg_temp.ctx('90800000-0000-4000-8000-000000000005','founder.claimInvite');
select throws_ok($$select command.founder_claim_invite(pg_temp.claim_req())$$,'P0001','FOUNDER_PHONE_VERIFICATION_REQUIRED',
  'account without verified phone cannot claim');
select pg_temp.ctx('90800000-0000-4000-8000-000000000003','founder.claimInvite');
select is(command.founder_claim_invite(pg_temp.claim_req('MAKEUP_ARTIST'))#>>'{error,message_key}',
  'FOUNDER_INVITE_ROLE_MISMATCH','wrong onboarding role cannot reserve a seat');
create temp table claim as select command.founder_claim_invite(pg_temp.req('founder.claimInvite',null,null,jsonb_build_object('code',(select (result->>'next_action')::jsonb->>'code' from invite),'target_role','MODEL'))) result;
select is((select result->>'state' from claim),'CLAIMED','phone-confirmed active user claims founder invite');
select ok(exists(select 1 from public.audit_events a where a.action_code='founder.claimInvite'
  and a.target_type='campaign_invite_claim' and to_jsonb(a)::text not like '%"code"%'),
  'claim audit identifies the claim without retaining the invite code');
select is(command.founder_claim_invite(pg_temp.claim_req())->>'entity_id',(select result->>'entity_id' from claim),
  'another key from the original claimant reuses the seat');
select pg_temp.ctx('90800000-0000-4000-8000-000000000004','founder.claimInvite');
select is(command.founder_claim_invite(pg_temp.claim_req())#>>'{error,code}','SLOT_UNAVAILABLE','another user cannot take an exhausted seat');
select is((select seats_claimed from public.campaign_invites where id=(select (result->>'entity_id')::uuid from invite)),
  1,'only one seat was consumed');

insert into public.model_profiles(user_id,display_name) values ('90800000-0000-4000-8000-000000000003','Onboarded model');
select ok(exists(select 1 from public.campaign_invite_claims c where c.id=(select (result->>'entity_id')::uuid from claim)
  and c.activated_at>=c.claimed_at),'matching onboarding activates the founder claim');
select is((select count(*) from public.campaign_attributions a where a.claim_id=(select (result->>'entity_id')::uuid from claim)),
  2::bigint,'claim and activation each emit one attribution event');
select is((select count(*) from public.promotion_grants where invite_claim_id=(select (result->>'entity_id')::uuid from claim)),
  0::bigint,'claiming and activation create no promotional grant');

set local role authenticated;
set local request.jwt.claim.sub='90800000-0000-4000-8000-000000000001';
set local request.jwt.claims='{"sub":"90800000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal2"}';
select is((select jsonb_build_array(issued,claimed,activated,granted,expired) from public.v_admin_founder_batches
  where invitation_batch_id='90800000-0000-4000-8000-000000000010'),'[1,1,1,0,0]'::jsonb,'owner reads batch totals');
set local request.jwt.claim.sub='90800000-0000-4000-8000-000000000002';
set local request.jwt.claims='{"sub":"90800000-0000-4000-8000-000000000002","role":"authenticated","aal":"aal2"}';
select is((select count(*) from public.v_admin_founder_invites),0::bigint,'other staff cannot read invite records');
reset role;
select ok(not has_table_privilege('authenticated','public.campaign_invites','SELECT'),'the invite hash is not accessible to clients');
select pg_temp.ctx('90800000-0000-4000-8000-000000000001','admin.revokeFounderInvite');
select is(command.admin_revoke_founder_invite(pg_temp.req('admin.revokeFounderInvite',
  (select (result->>'entity_id')::uuid from invite),2,'{"reason_text":"Pilot closed"}'))->>'state','REVOKED','owner can revoke the invite');
select pg_temp.ctx('90800000-0000-4000-8000-000000000004','founder.claimInvite');
select is(command.founder_claim_invite(pg_temp.claim_req())#>>'{error,message_key}','FOUNDER_INVITE_REVOKED','revoked code rejects new users');
select pg_temp.ctx('90800000-0000-4000-8000-000000000003','founder.claimInvite');
select is(command.founder_claim_invite(pg_temp.claim_req())->>'entity_id',(select result->>'entity_id' from claim),
  'revocation preserves a claim already made');

insert into public.campaign_invites(code_hash,code_hint,target_role,seat_limit,expires_at)
values (encode(sha256(convert_to(repeat('F',32),'UTF8')),'hex'),'FFFF','MODEL',1,clock_timestamp()-interval '1 second');
select is(command.founder_claim_invite(pg_temp.req('founder.claimInvite',null,null,
  jsonb_build_object('code',repeat('F',32),'target_role','MODEL')))#>>'{error,message_key}',
  'FOUNDER_INVITE_EXPIRED','elapsed expiry is enforced without waiting for a background job');

select pg_temp.ctx('90800000-0000-4000-8000-000000000001','admin.issueFounderInvite');
create temp table brand_invite as select command.admin_issue_founder_invite(pg_temp.req('admin.issueFounderInvite',null,null,
  '{"seat_limit":2,"expires_at":"2100-01-01T00:00:00Z","campaign_id":"90800000-0000-4000-8000-000000000011","target_role":"MAKEUP_ARTIST"}')) result;
select pg_temp.ctx('90800000-0000-4000-8000-000000000004','founder.claimInvite');
create temp table brand_claim as select command.founder_claim_invite(pg_temp.req('founder.claimInvite',null,null,
  jsonb_build_object('code',(result->>'next_action')::jsonb->>'code','target_role','MAKEUP_ARTIST'))) result from brand_invite;
insert into public.brands(id,brand_type,name,slug) values
 ('90800000-0000-4000-8000-000000000012','MAKEUP_ARTIST','Synthetic founder brand','founder-invite-test');
insert into public.brand_memberships(brand_id,user_id,member_role,status)
values ('90800000-0000-4000-8000-000000000012','90800000-0000-4000-8000-000000000004','OWNER','ACTIVE');
select ok(exists(select 1 from public.campaign_invite_claims c
  where c.id=(select (result->>'entity_id')::uuid from brand_claim) and c.activated_at is null),
  'draft brand leaves its founder claim pending activation');
update public.brands set brand_status='PUBLISHED',published_at=now() where id='90800000-0000-4000-8000-000000000012';
select ok(exists(select 1 from public.campaign_invite_claims c where c.id=(select (result->>'entity_id')::uuid from brand_claim)
  and c.activated_at is not null and c.brand_id='90800000-0000-4000-8000-000000000012'),
  'publishing the matching owned brand activates and links its claim');

select is((select count(*) from generate_series(1,10) n
  where command.founder_claim_invite(pg_temp.req('founder.claimInvite',null,null,
    jsonb_build_object('code',lpad(n::text,32,'0'),'target_role','MODEL')))#>>'{error,code}'='NOT_FOUND'),
  10::bigint,'unknown codes consume a bounded per-user quota');
select throws_ok($$select command.founder_claim_invite(pg_temp.req('founder.claimInvite',null,null,
  jsonb_build_object('code',repeat('E',32),'target_role','MODEL')))$$,
  'P0001','RATE_LIMIT_EXCEEDED','invalid code quota is enforced');
select * from finish();
rollback;
