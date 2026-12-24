begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
set local beauty.seed_environment = 'local';
select no_plan();
grant execute on all functions in schema extensions to authenticated;
\ir ../../fixtures/m6_05_castings_http.sql
\ir ../../fixtures/m6_14_reviews_http.sql

-- Review commands and time-driven jobs are trusted server entry points.
select ok(has_function_privilege('edge_command', 'command.review_submit_collaboration(jsonb)', 'execute')
  and not has_function_privilege('authenticated', 'command.review_submit_collaboration(jsonb)', 'execute')
  and not has_function_privilege('anon', 'command.review_submit_collaboration(jsonb)', 'execute'),
  'only trusted command callers can submit collaboration reviews');
select ok(not has_function_privilege('authenticated', 'command._recompute_collab_review_gate(uuid,timestamp with time zone)', 'execute')
  and not has_function_privilege('anon', 'command._recompute_collab_review_gate(uuid,timestamp with time zone)', 'execute')
  and not has_function_privilege('authenticated', 'command._sweep_collab_reviews(timestamp with time zone)', 'execute')
  and not has_function_privilege('anon', 'command._sweep_collab_reviews(timestamp with time zone)', 'execute'),
  'clients cannot choose the review gate or sweep time');
select ok(not has_table_privilege('authenticated', 'public.collaboration_reviews', 'insert')
  and not has_table_privilege('authenticated', 'public.collaboration_reviews', 'update')
  and not has_table_privilege('anon', 'public.collaboration_reviews', 'insert'),
  'clients cannot bypass blind review commands with direct writes');
select ok(not has_table_privilege('anon','public.v_collaboration_profile_reviews','select')
  and not has_table_privilege('authenticated','public.collaboration_reviews','select'),
  'anonymous and authenticated consumers cannot bypass the review projections');

create function pg_temp.id(n integer) returns uuid language sql immutable as $$
  select ('61400000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid;
$$;
create function pg_temp.actor(who text) returns uuid language sql immutable as $$
  select case who
    when 'brand' then '60300000-0000-4000-8000-000000000001'::uuid
    when 'outside' then '60300000-0000-4000-8000-000000000002'::uuid
    when 'staff' then '60300000-0000-4000-8000-000000000003'::uuid
    when 'model' then '60500000-0000-4000-8000-000000000001'::uuid
    when 'other_model' then '60500000-0000-4000-8000-000000000002'::uuid end;
$$;
grant execute on function pg_temp.id(integer),pg_temp.actor(text) to authenticated;
create function pg_temp.call(who text, scope text, n integer, payload jsonb, saved jsonb default null)
returns jsonb language plpgsql as $$
declare
  fn text;
  current_version integer;
  error_code text;
  result jsonb;
begin
  case scope
    when 'review.submitCollaboration' then fn := 'review_submit_collaboration';
    when 'collaboration.completeSession' then fn := 'collaboration_complete_session';
    when 'collaboration.openDispute' then fn := 'collaboration_open_dispute';
    when 'admin.resolveDispute' then fn := 'admin_resolve_dispute';
  end case;
  if scope = 'collaboration.completeSession' then
    select version into strict current_version from public.collaboration_sessions where id=pg_temp.id(n);
  else
    select version into strict current_version from public.collaboration_agreements where id=pg_temp.id(n);
  end if;
  perform set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated',
    'actor_id',pg_temp.actor(who),'aal',case when who='staff' then 'aal2' else 'aal1' end,
    'verified_mfa_time',case when who='staff' then to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') end,
    'scope',scope,'transaction_id',pg_current_xact_id()::text)::text,true);
  execute format('select command.%I($1)',fn) into result using coalesce(saved,
    jsonb_build_object('command',scope,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
      'aggregate_id',pg_temp.id(n),'expected_version',current_version,'payload',payload));
  return result;
exception when sqlstate 'P0001' then
  get stacked diagnostics error_code=pg_exception_detail;
  return jsonb_build_object('error',jsonb_build_object('code',error_code,'message',sqlerrm));
end;
$$;
create function pg_temp.submit(who text,n integer,stars integer) returns jsonb language sql as $$
  select pg_temp.call(who,'review.submitCollaboration',n,jsonb_build_object('rating',stars,'comment','Synthetic review'));
$$;
create function pg_temp.resolve(n integer, dispute_id uuid, action text) returns jsonb language sql as $$
  select pg_temp.call('staff','admin.resolveDispute',n,jsonb_strip_nulls(jsonb_build_object(
    'dispute_id',dispute_id,'action',action,'resolution_code',case when action='RESOLVE' then 'MUTUAL' end,
    'reason_text',case when action='RESOLVE' then 'Synthetic resolution' end)));
$$;

select is(pg_temp.submit('model',31,5)#>>'{error,message}','COLLABORATION_REVIEW_NOT_ELIGIBLE',
  'a confirmed agreement in a scheduled session cannot be reviewed');
select is(pg_temp.submit('model',35,5)#>>'{error,message}','COLLABORATION_REVIEW_NOT_ELIGIBLE',
  'the max wait never grants eligibility to an uncompleted session');
select is(pg_temp.call('brand','collaboration.completeSession',11,'{}')->>'state','SESSION_COMPLETED',
  'M6-11 completes the actual reviewed session');
select is((select fulfillment_status::text from public.agreement_fulfillments where agreement_id=pg_temp.id(31)),
  'FULFILLED','M6-13 derives completion for TFP with no outstanding obligations');
select is((select g.eligible_at from private.collaboration_review_gates g where agreement_id=pg_temp.id(31)),
  (select completed_at from public.collaboration_sessions where id=pg_temp.id(11)),
  'terminal fulfillment opens the persisted shared window at completion');
select is(pg_temp.submit('other_model',37,4)#>>'{error,message}','COLLABORATION_REVIEW_NOT_ELIGIBLE',
  'cancelled participation does not inherit session completion');
select is(pg_temp.submit('other_model',31,4)#>>'{error,code}','FORBIDDEN_SCOPE',
  'another participant in the same session cannot review this agreement');
select is(pg_temp.submit('outside',31,4)#>>'{error,code}','FORBIDDEN_SCOPE','outside brand cannot review this agreement');
select is(pg_temp.submit('brand',31,6)#>>'{error,code}','VALIDATION_ERROR','review rating is checked in PostgreSQL');

create temp table first_review_request as
select jsonb_build_object('command','review.submitCollaboration','request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
  'aggregate_id',pg_temp.id(31),'expected_version',1,'payload',jsonb_build_object('rating',4,'comment','Brand only before reveal')) body;
create temp table first_review_receipt as
select pg_temp.call('brand','review.submitCollaboration',31,'{}',body) result from first_review_request;
select is((select result->>'state' from first_review_receipt),'SUBMITTED_HIDDEN','the first review is hidden');
select is((select version from public.collaboration_agreements where id=pg_temp.id(31)),1,
  'a blind review does not expose its existence through the agreement version');
select is((select pg_temp.call('brand','review.submitCollaboration',31,'{}',body) from first_review_request),
  (select result from first_review_receipt),'an identical retry reuses the same blind receipt');
select is(pg_temp.submit('brand',31,4)#>>'{error,message}','COLLABORATION_REVIEW_ALREADY_SUBMITTED',
  'each party has one immutable submission per agreement');
set local role authenticated;
set local request.jwt.claim.sub='60300000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_collaboration_reviews where agreement_id=pg_temp.id(31)),1::bigint,
  'author can read their hidden submission');
set local request.jwt.claim.sub='60500000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_collaboration_reviews where agreement_id=pg_temp.id(31)),0::bigint,
  'counterparty has no projection of the hidden review');
select is((select count(*) from public.v_collaboration_profile_reviews),0::bigint,
  'a hidden review never appears on a profile');
reset role;
select is(command._directory_collaboration_rating(pg_temp.actor('model'))->>'sample_size','0',
  'hidden submissions do not change directory averages or sample sizes');
select is(pg_temp.submit('model',31,5)->>'state','PUBLISHED','the second submission publishes both in one transaction');
select is((select count(*) from public.collaboration_reviews where agreement_id=pg_temp.id(31) and status='PUBLISHED'),
  2::bigint,'both directions become visible together');
select is(command._directory_collaboration_rating(pg_temp.actor('model'))->>'sample_size','1',
  'only the review directed at the model contributes to the model sample');
select ok(command._directory_collaboration_rating(pg_temp.actor('model'))->'average'='null'::jsonb,
  'a sample below the configured threshold has no average');

insert into public.app_config(key,value,value_type,description)
values ('collab_review_blind_days','9','number','Synthetic window override')
on conflict (key) do update set value=excluded.value;
select is((select blind_until-eligible_at from command._collaboration_review_window(pg_temp.id(36),clock_timestamp())),
  interval '9 days','unopened blind windows use the configured number of days');
select is((select blind_until-eligible_at from private.collaboration_review_gates where agreement_id=pg_temp.id(31)),
  interval '7 days','an already opened blind window keeps its original deadline');
update public.app_config set value='7' where key='collab_review_blind_days';

select is(pg_temp.call('model','collaboration.openDispute',31,
  '{"reason_code":"REVIEW_CONTEST","reason_text":"Synthetic","affects_reviews":true,"affects_capacity":false}')->>'state',
  'OPEN','M6-13 opens an affecting dispute');
select is((select count(*) from public.collaboration_reviews where agreement_id=pg_temp.id(31) and status='FROZEN_BY_DISPUTE'),
  2::bigint,'opening an affecting dispute freezes both entries immediately');
select is(command._directory_collaboration_rating(pg_temp.actor('model'))->>'sample_size','0',
  'frozen reviews are removed from the directory aggregate');
set local role authenticated;
set local request.jwt.claim.sub='60500000-0000-4000-8000-000000000001';
select is((select gate_status from public.v_collaboration_review_gates where agreement_id=pg_temp.id(31)),
  'FROZEN_BY_DISPUTE','participant sees the dispute freeze on the review gate');
select is((select count(*) from public.v_collaboration_reviews where agreement_id=pg_temp.id(31)),1::bigint,
  'while frozen a participant sees only their own submission');
reset role;
select is(pg_temp.resolve(31,(select id from public.agreement_disputes where agreement_id=pg_temp.id(31)),'START_REVIEW')->>'state',
  'UNDER_REVIEW','moderator begins reviewing the dispute');
select is(pg_temp.resolve(31,(select id from public.agreement_disputes where agreement_id=pg_temp.id(31)),'RESOLVE')->>'state',
  'RESOLVED','M6-13 moderator resolves the affecting dispute');
select is((select count(*) from public.collaboration_reviews where agreement_id=pg_temp.id(31) and status='PUBLISHED'),
  2::bigint,'resolving a dispute restores the currently eligible pair');
select is((select count(*) from private.outbox_events where aggregate_id=pg_temp.id(31)
  and event_type='collaboration.reviews_published'),1::bigint,'restoring the pair does not duplicate its publication event');

select is(pg_temp.submit('model',33,5)#>>'{error,message}','COLLABORATION_REVIEW_FROZEN',
  'an affecting dispute spanning the max-wait date prevents the initial opening');
select is((command._sweep_collab_reviews(clock_timestamp())->>'collab_disputes_escalated')::integer,1,
  'sweep escalates only the overdue affecting dispute');
select is((command._sweep_collab_reviews(clock_timestamp())->>'collab_disputes_escalated')::integer,0,
  'repeat sweeps do not duplicate the moderation case');
select is((select count(*) from public.moderation_cases where case_code='COLLAB-REVIEW-' || pg_temp.id(73)),1::bigint,
  'the overdue review dispute has one moderation case');
select is(pg_temp.resolve(33,pg_temp.id(73),'START_REVIEW')->>'state','UNDER_REVIEW','moderator starts reviewing the overdue dispute');
select is(pg_temp.resolve(33,pg_temp.id(73),'RESOLVE')->>'state','RESOLVED','M6-13 settlement clears the blocker');
select ok((select g.eligible_at >= d.resolved_at from private.collaboration_review_gates g join public.agreement_disputes d
  on d.agreement_id=g.agreement_id where d.id=pg_temp.id(73)),
  'opening is never backdated through an affecting dispute');
select is(pg_temp.submit('model',33,4)->>'state','SUBMITTED_HIDDEN',
  'a newly unfrozen gate gives both parties the full shared blind window');
select is(pg_temp.submit('model',34,4)->>'state','PUBLISHED',
  'a non-affecting dispute does not prevent max-wait eligibility or an elapsed blind deadline');

select is(pg_temp.submit('model',32,3)->>'state','SUBMITTED_HIDDEN','max-wait opens an unsettled completed agreement');
select is((select g.eligible_at from private.collaboration_review_gates g where agreement_id=pg_temp.id(32)),
  (select s.ends_at + interval '14 days' from public.collaboration_sessions s where s.id=pg_temp.id(12)),
  'max-wait uses the actual session end rather than the sweep time');
select is((select g.blind_until-g.eligible_at from private.collaboration_review_gates g where agreement_id=pg_temp.id(32)),
  interval '7 days','both parties share the blind deadline anchored to eligibility');
select is((command._sweep_collab_reviews((select blind_until-interval '1 millisecond'
  from private.collaboration_review_gates where agreement_id=pg_temp.id(32)))->>'collab_reviews_published')::integer,
  0,'unpaired review stays hidden before the exact deadline');
select is((command._sweep_collab_reviews((select blind_until from private.collaboration_review_gates
  where agreement_id=pg_temp.id(32)))->>'collab_reviews_published')::integer,
  1,'unpaired review publishes at the exact deadline');
select is((select status::text from public.collaboration_reviews where agreement_id=pg_temp.id(32)),
  'PUBLISHED','the published lone review remains published');

set local role authenticated;
set local request.jwt.claim.sub='60500000-0000-4000-8000-000000000002';
select is((select count(*) from public.v_collaboration_reviews where agreement_id=pg_temp.id(31)),0::bigint,
  'another model sees neither review through the private agreement projection');
select is((select count(*) from public.v_collaboration_profile_reviews where subject_id=pg_temp.actor('model')),1::bigint,
  'eligible models see published professional profile reviews');
select ok((select average is not null and sample_size=3
  from public.v_collaboration_ratings where subject_id='60300000-0000-4000-8000-000000000011' and to_party='BRAND'),
  'published brand reviews have their own sample and average');
reset role;

select is(pg_temp.call('model','collaboration.openDispute',33,
  '{"reason_code":"SECOND_REVIEW_DISPUTE","reason_text":"Synthetic","affects_reviews":true,"affects_capacity":false}')->>'state',
  'OPEN','an affecting dispute can freeze an earned but still blind window');
select is(pg_temp.submit('brand',33,5)->>'state','SUBMITTED_HIDDEN',
  'an already eligible counterparty can submit while publication is frozen');
select is((select count(*) from public.collaboration_reviews where agreement_id=pg_temp.id(33) and status='PUBLISHED'),
  0::bigint,'two submissions cannot force reveal while a dispute is active');
select pg_temp.resolve(33,(select id from public.agreement_disputes
  where agreement_id=pg_temp.id(33) and reason_code='SECOND_REVIEW_DISPUTE'),'START_REVIEW');
select is(pg_temp.resolve(33,(select id from public.agreement_disputes
  where agreement_id=pg_temp.id(33) and reason_code='SECOND_REVIEW_DISPUTE'),'RESOLVE')->>'state',
  'RESOLVED','closing the last affecting dispute releases the previously submitted pair');
select is((select count(*) from public.collaboration_reviews where agreement_id=pg_temp.id(33) and status='PUBLISHED'),
  2::bigint,'both eligible reviews publish after the freeze is lifted');

select set_config('beauty.command_context',jsonb_build_object('principal_kind','system_job',
  'job','jobs.dispatch','scope','jobs.dispatch','transaction_id',pg_current_xact_id()::text)::text,true);
select ok(command.sweep_expirations() ?& array['collab_reviews_published','collab_disputes_escalated'],
  'the existing M3-11 dispatch worker invokes and reports the collaboration sweep');

select * from finish();
rollback;
