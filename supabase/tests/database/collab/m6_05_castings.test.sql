begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment = 'local';
\ir ../../fixtures/m6_05_castings_http.sql

create function pg_temp.casting_context(actor uuid, scope text, aal text default 'aal1')
returns text language sql as $$
  select set_config('beauty.command_context',jsonb_build_object('principal_kind',
    case when actor is null then 'anonymous' else 'authenticated' end,'actor_id',actor,
    'aal',case when actor is not null then aal end,'scope',scope,
    'verified_mfa_time',case when aal='aal2' then now() end,
    'transaction_id',pg_current_xact_id()::text)::text,true);
$$;
create function pg_temp.request(scope text, p jsonb default '{}'::jsonb, target uuid default null,
  version integer default null, replay_key uuid default gen_random_uuid()) returns jsonb language sql as $$
  select jsonb_build_object('command',scope,'request_id',gen_random_uuid(),'idempotency_key',replay_key,
    'aggregate_id',target,'expected_version',version,'payload',p);
$$;
create function pg_temp.casting_fixture(overrides jsonb default '{}'::jsonb)
returns jsonb language sql stable as $$
  select jsonb_build_object('brand_id','60300000-0000-4000-8000-000000000011',
    'branch_id','60300000-0000-4000-8000-000000000021','area_id','60300000-0000-4000-8000-000000000005',
    'title','Synthetic casting','description','Editorial shoot','work_type','EDITORIAL','venue_type','STUDIO',
    'venue_name','Business studio','venue_address_text','Synthetic studio address',
    'starts_at',now()+interval '3 days','ends_at',now()+interval '3 days 3 hours',
    'model_slots',2,'compensation_type','PAID','compensation_summary','Fixed fee','visibility','INVITE_ONLY',
    'resources',jsonb_build_array(jsonb_build_object('resource_id','60500000-0000-4000-8000-000000000020','units',1))) || overrides;
$$;
create function pg_temp.review(id uuid, version integer, decision text)
returns jsonb language sql as $$
  select command.admin_review_casting(pg_temp.request('admin.reviewCasting',
    jsonb_build_object('decision',decision,'reason_code','LOCAL_TEST','reason_text','Synthetic decision'),id,version));
$$;
create function pg_temp.casting_link(token text)
returns jsonb language sql as $$
  select command.share_resolve(pg_temp.request('share.resolve',jsonb_build_object('token',token)));
$$;
create temp table casts (label text primary key, result jsonb);
create function pg_temp.casting_id(label text) returns uuid language sql stable as $$
  select (result->>'entity_id')::uuid from casts where casts.label = casting_id.label;
$$;

select ok(not has_table_privilege('anon','public.v_model_castings','select')
  and not has_table_privilege('authenticated','public.castings','select'),'AT-23 castings require gated views');
select pg_temp.casting_context('60300000-0000-4000-8000-000000000004','casting.publish');
select throws_ok($$select command.casting_publish(pg_temp.request('casting.publish',pg_temp.casting_fixture()))$$,
  'P0001','CASTING_PERMISSION_REQUIRED','manager without casting permission cannot create drafts');
select pg_temp.casting_context('60300000-0000-4000-8000-000000000001','casting.publish');
select throws_ok($$select command.casting_publish(pg_temp.request('casting.publish',pg_temp.casting_fixture('{"venue_type":"PRIVATE_HOME"}')))$$,
  'P0001','INVALID_CASTING_DRAFT','AT-23 private homes cannot be casting venues');
select throws_ok($$select command.casting_publish(pg_temp.request('casting.publish',pg_temp.casting_fixture(
  '{"resources":[{"resource_id":"60500000-0000-4000-8000-000000000021","units":1}]}')))$$,
  'P0001','INVALID_CASTING_RESOURCES','foreign branch resource cannot be scheduled');
update public.brands set trust_status='PENDING_REVIEW' where id='60300000-0000-4000-8000-000000000011';
select throws_ok($$select command.casting_publish(pg_temp.request('casting.publish',pg_temp.casting_fixture()))$$,
  'P0001','CASTING_TRUST_REQUIRED','AT-23 casting requires active professional trust');
update public.brands set trust_status='ACTIVE' where id='60300000-0000-4000-8000-000000000011';
insert into casts values ('first',command.casting_publish(pg_temp.request('casting.publish',pg_temp.casting_fixture(),
  null,null,'60500000-0000-4000-8000-000000000051')));
select is(command.casting_publish(pg_temp.request('casting.publish',pg_temp.casting_fixture(),null,null,
  '60500000-0000-4000-8000-000000000051')),(select result from casts where label='first'),
  'first submission replays one casting and review');
insert into casts values ('second',command.casting_publish(pg_temp.request('casting.publish',pg_temp.casting_fixture())));
select is((select count(*) from public.castings where casting_status='DRAFT'),2::bigint,
  'AT-23 all castings before first approval stay draft');
select is((select count(*) from private.casting_revision_reviews where decision='PENDING'),2::bigint,'each draft has one review');
select is((select count(*) from public.collaboration_sessions),0::bigint,'pending drafts do not create sessions');

insert into public.casting_applications(casting_id,model_user_id,origin,application_status)
values (pg_temp.casting_id('first'),'60500000-0000-4000-8000-000000000001','INVITED','OFFERED');
select pg_temp.casting_context('60300000-0000-4000-8000-000000000001','share.createLink');
create temp table casting_token as select
  command.share_create_link(pg_temp.request('share.createLink',jsonb_build_object('target_type','CASTING',
    'target_id',pg_temp.casting_id('first'))))->>'next_action' as path;
select matches((select path from casting_token),'^/c/[0-9a-f]{48}$','owning brand can create an unlisted casting link');
select pg_temp.casting_context('60500000-0000-4000-8000-000000000001','share.resolve');
select ok((select r->>'state'='NOT_ALLOWED' and r->>'entity_id'='' from
  (select pg_temp.casting_link(right(path,48)) r from casting_token) v),'AT-23 invitation cannot bypass pending review');
set local role authenticated;
set local request.jwt.claim.sub = '60500000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_model_castings),0::bigint,'AT-23 first casting is absent from model feed before approval');
reset role;

select pg_temp.casting_context('60300000-0000-4000-8000-000000000003','admin.reviewCasting');
select throws_ok($$select pg_temp.review(pg_temp.casting_id('first'),2,'APPROVE')$$,'P0001','MFA_REQUIRED','review requires AAL2');
select pg_temp.casting_context('60300000-0000-4000-8000-000000000003','admin.reviewCasting','aal2');
select is(pg_temp.review(pg_temp.casting_id('first'),2,'APPROVE')->>'state','PUBLISHED','staff approval publishes current revision');
select is((select count(*) from public.collaboration_sessions where session_status='SCHEDULED'),1::bigint,'publication schedules one session');
select is((select count(*) from public.session_resource_requirements),1::bigint,'publication stores branch resource requirements');
select is((select count(*) from public.resource_reservations),0::bigint,'publishing creates no capacity reservation');
select pg_temp.casting_context('60500000-0000-4000-8000-000000000001','share.resolve');
select is((select pg_temp.casting_link(right(path,48))->>'state' from casting_token),'AUTHORIZED','invited model resolves link after approval');
select pg_temp.casting_context('60500000-0000-4000-8000-000000000002','share.resolve');
select ok((select r->>'state'='NOT_ALLOWED' and r->>'entity_id'='' from
  (select pg_temp.casting_link(right(path,48)) r from casting_token) v),'uninvited model receives no identifier');
set local role authenticated;
set local request.jwt.claim.sub = '60500000-0000-4000-8000-000000000001';
select ok((select occupied_seats=0 and not is_filled and casting_review_state='APPROVED' from public.v_model_castings),
  'invited model sees approved casting with derived occupancy');
set local request.jwt.claim.sub = '60500000-0000-4000-8000-000000000002';
select is((select count(*) from public.v_model_castings),0::bigint,'uninvited model sees no invite-only casting');
reset role;
insert into public.user_blocks(blocker_user_id,blocked_user_id)
values ('60500000-0000-4000-8000-000000000001','60300000-0000-4000-8000-000000000001');
select ok(not command._casting_model_visible('60500000-0000-4000-8000-000000000001',pg_temp.casting_id('first')),
  'mutual block prevents casting access');
delete from public.user_blocks where blocker_user_id='60500000-0000-4000-8000-000000000001';

select pg_temp.casting_context('60300000-0000-4000-8000-000000000003','admin.reviewCasting','aal2');
select is((pg_temp.review(pg_temp.casting_id('second'),2,'REQUEST_CHANGES')->>'next_action')::jsonb->>'casting_review_state',
  'CHANGES_REQUESTED','staff can request changes without publishing');
select pg_temp.casting_context('60300000-0000-4000-8000-000000000001','casting.publish');
select throws_ok($$select command.casting_publish(pg_temp.request('casting.publish','{}',pg_temp.casting_id('second'),3))$$,
  'P0001','CASTING_EDIT_REQUIRED','changes requested cannot be bypassed without edit');
select is((command.casting_publish(pg_temp.request('casting.publish',pg_temp.casting_fixture('{"title":"Revised casting"}'),
  pg_temp.casting_id('second'),3))->>'next_action')::jsonb->>'casting_review_state','PENDING','revised casting gets a new review');
select is((select count(*) from private.casting_revision_reviews where casting_id=pg_temp.casting_id('second')),2::bigint,
  'review decisions are bound to revisions');

insert into public.moderation_cases(case_code,category,severity,target_type,target_id)
values ('CAST-SYNTHETIC-RISK','REPORT','HIGH','BRAND','60300000-0000-4000-8000-000000000011');
insert into casts values ('risky',command.casting_publish(pg_temp.request('casting.publish',pg_temp.casting_fixture())));
select is((select result->>'state' from casts where label='risky'),'DRAFT','AT-23 high risk still requires review after first approval');
select pg_temp.casting_context('60300000-0000-4000-8000-000000000003','admin.reviewCasting','aal2');
select is((pg_temp.review(pg_temp.casting_id('risky'),2,'REJECT')->>'next_action')::jsonb->>'casting_review_state',
  'REJECTED','staff can reject ineligible content without publishing it');
select pg_temp.casting_context('60300000-0000-4000-8000-000000000001','casting.publish');
select throws_ok($$select command.casting_publish(pg_temp.request('casting.publish','{}',pg_temp.casting_id('risky'),3))$$,
  'P0001','CASTING_EDIT_REQUIRED','a rejected revision cannot be published as is');
update public.moderation_cases set case_status='CLOSED' where case_code='CAST-SYNTHETIC-RISK';
insert into casts values ('saved-draft',command.casting_publish(pg_temp.request('casting.publish',pg_temp.casting_fixture('{"draft_only":true}'))));
select is((select count(*) from private.casting_revision_reviews where casting_id=pg_temp.casting_id('saved-draft')),0::bigint,
  'saving a draft does not request review');
select pg_temp.casting_context('60300000-0000-4000-8000-000000000001','casting.submitForReview');
select is((command.casting_submit_for_review(pg_temp.request('casting.submitForReview','{}',pg_temp.casting_id('saved-draft'),1))
  ->>'next_action')::jsonb->>'casting_review_state','PENDING','owner can explicitly submit an existing draft');
select pg_temp.casting_context('60300000-0000-4000-8000-000000000001','casting.publish');
insert into casts values ('later',command.casting_publish(pg_temp.request('casting.publish',pg_temp.casting_fixture('{"visibility":"PUBLIC_PROFESSIONAL"}'))));
select is((select result->>'state' from casts where label='later'),'PUBLISHED','AT-23 later ordinary casting publishes automatically');
select throws_ok($$select command.casting_publish(pg_temp.request('casting.publish',pg_temp.casting_fixture()))$$,
  'P0001','QUOTA_EXCEEDED','monthly entitlement caps actual publications');

select pg_temp.casting_context('60300000-0000-4000-8000-000000000001','casting.close');
select is(command.casting_close(pg_temp.request('casting.close','{}',pg_temp.casting_id('first'),3))->>'state','CLOSED','owner closes casting');
select is((select application_status::text from public.casting_applications where casting_id=pg_temp.casting_id('first')),'EXPIRED',
  'closing expires open applications');
select is((select session_status::text from public.collaboration_sessions where casting_id=pg_temp.casting_id('first')),'SCHEDULED',
  'closing keeps the scheduled session');
select pg_temp.casting_context('60300000-0000-4000-8000-000000000001','casting.cancel');
select is(command.casting_cancel(pg_temp.request('casting.cancel','{}',pg_temp.casting_id('later'),2))->>'state','CANCELLED','owner cancels a casting');
select is((select session_status::text from public.collaboration_sessions where casting_id=pg_temp.casting_id('later')),'CANCELLED',
  'cancelling also cancels the unconfirmed session');
update public.moderation_cases set case_status='IN_REVIEW' where target_id=pg_temp.casting_id('saved-draft');
select is(command.casting_cancel(pg_temp.request('casting.cancel','{}',pg_temp.casting_id('saved-draft'),2))->>'state',
  'CANCELLED','pending draft is cancellable during active review');
select is((select case_status::text from public.moderation_cases where target_id=pg_temp.casting_id('saved-draft')),
  'CLOSED','draft cancellation closes the in-progress moderation case');
select * from finish();
rollback;
