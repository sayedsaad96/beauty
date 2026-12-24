-- The audit store remains append-only and is available only to internal code.
-- Staff read a bounded projection, including for events written before M9-12.
revoke select on public.audit_events from authenticated;
drop policy audit_events_admin_read on public.audit_events;
create index audit_events_time_idx on public.audit_events(created_at desc,id desc);

create function authz._admin_can_read_operations() returns boolean
language sql stable set search_path='' as $$
  select authz.auth_admin_can('AUDIT_READ') and authz.auth_is_active();
$$;

create or replace function authz._admin_health_outbox()
returns table(pending_count bigint,processing_count bigint,dead_count bigint,oldest_due_lag_seconds bigint)
language sql stable security definer set search_path='' as $$
  select count(*) filter(where e.status='PENDING'),count(*) filter(where e.status='PROCESSING'),count(*) filter(where e.status='DEAD'),
    coalesce(greatest(0,floor(extract(epoch from (now()-min(e.available_at)
      filter(where e.status='PENDING' and e.available_at<=now())))))::bigint,0)
  from private.outbox_events e where (select authz._admin_can_read_operations())
  having (select authz._admin_can_read_operations());
$$;

create function private.admin_audit_snapshot(p_action text,p_state jsonb) returns jsonb
language sql stable set search_path='' as $$
  select case when p_state is null then null else jsonb_strip_nulls(
    jsonb_build_object(
      'version',case when jsonb_typeof(p_state->'version')='number' and p_state->>'version' ~ '^[1-9][0-9]{0,8}$'
        then p_state->'version' end,
      'state', case when p_state->>'state' in ('ACTIVE','PENDING','COMPLETED','EXPIRED','REVOKED',
        'OPEN','IN_REVIEW','DECIDED','CLOSED','APPROVED','REJECTED','SUSPENDED','RETIRED','DRAFT')
        then p_state->>'state' end,
      'status',case when p_state->>'status' in ('ACTIVE','PENDING','PROCESSING','DONE','DEAD','COMPLETED',
        'EXPIRED','REVOKED','OPEN','IN_REVIEW','DECIDED','CLOSED','APPROVED','REJECTED','SUSPENDED','RETIRED','DRAFT','PUBLISHED')
        then p_state->>'status' end
    )
    || case
      when p_action='admin.setFlag' and p_state->>'key'='model_registration_enabled' then
        jsonb_build_object('key',p_state->>'key',
          'environment',case when p_state->>'environment' in ('dev','staging','prod') then p_state->>'environment' end,
          'enabled',case when jsonb_typeof(p_state->'enabled')='boolean' then p_state->'enabled' end)
      when p_action='admin.setConfig' and exists (select 1 from private.admin_config_policy() p
        where p.key=p_state->>'key' and p.locked_reason is null) then
        jsonb_build_object('key',p_state->>'key',
          'value',case when jsonb_typeof(p_state->'value')='number' then p_state->'value' end)
      when p_action='admin.retryOutbox' then
        jsonb_build_object('attempts',case when jsonb_typeof(p_state->'attempts')='number' then p_state->'attempts' end)
      else '{}'::jsonb
    end
  ) end;
$$;

create function authz._admin_audit_search(p_actor uuid,p_action text,p_target uuid,p_from timestamptz,p_to timestamptz,
  p_request uuid,p_before_at timestamptz,p_before_id uuid,p_limit integer)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
  if not authz._admin_can_read_operations() then return '[]'::jsonb; end if;
  if (p_before_at is null) <> (p_before_id is null)
    or (p_from is not null and p_to is not null and p_from>=p_to)
    or char_length(p_action)>100 then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_AUDIT_FILTER');
  end if;

  select coalesce(jsonb_agg(to_jsonb(s) order by s.created_at desc,s.id desc),'[]') into result
  from (
    select a.id,a.request_id,a.actor_user_id,a.actor_kind,a.action_code,a.target_type,a.target_id,a.created_at,
      a.reason_code is not null or a.reason_text is not null as has_reason,
      private.admin_audit_snapshot(a.action_code,a.before) as before,
      private.admin_audit_snapshot(a.action_code,a.after) as after
    from public.audit_events a
    where (p_actor is null or a.actor_user_id=p_actor) and (p_action is null or a.action_code=p_action)
      and (p_target is null or a.target_id=p_target) and (p_request is null or a.request_id=p_request)
      and (p_from is null or a.created_at>=p_from) and (p_to is null or a.created_at<p_to)
      and (p_before_at is null or (a.created_at,a.id)<(p_before_at,p_before_id))
    order by a.created_at desc,a.id desc limit least(100,greatest(1,coalesce(p_limit,50)))
  ) s;
  return result;
end;
$$;
create function public.admin_audit_search(p_actor uuid default null,p_action text default null,
  p_target uuid default null,p_from timestamptz default null,p_to timestamptz default null,
  p_request uuid default null,p_before_at timestamptz default null,p_before_id uuid default null,p_limit integer default 50)
returns jsonb language sql stable security invoker set search_path='' as $$
  select authz._admin_audit_search(p_actor,p_action,p_target,p_from,p_to,p_request,p_before_at,p_before_id,p_limit);
$$;

insert into public.app_config(key,value,value_type,description) values
  ('admin_health_thresholds','{"outbox_lag_seconds":180,"dead_letters":1,"cron_stale_seconds":180,"otp_failures_24h":10,"booking_conflicts_24h":10}',
    'object','Warning thresholds for the operations dashboard')
on conflict(key) do nothing;

create function authz._admin_health_overview() returns table(metrics jsonb)
language plpgsql stable security definer set search_path='' as $$
begin
  if not authz._admin_can_read_operations() then return; end if;
  return query with otp as (
    select count(*) filter (where outcome='SENT') as sent,
      count(*) filter (where outcome='FAILED') as failed,
      count(*) filter (where outcome='RATE_LIMITED') as rate_limited
    from private.otp_events where not is_test and occurred_at>=now()-interval '24 hours'
  ), commands as (
    select count(*) as recorded_outcomes_24h,
      count(*) filter (where i.command='booking.confirm' and i.response#>>'{error,code}'='SLOT_UNAVAILABLE') as conflicts
    from private.command_idempotency i
    where i.response is not null and i.created_at>=now()-interval '24 hours'
      and not exists (select 1 from public.profiles p where p.user_id=i.actor_id and p.is_test)
      and not exists (select 1 from private.local_verification_subjects t where t.user_id=i.actor_id)
  ), storage as (
    select count(*) as tracked_assets,coalesce(sum(a.bytes),0)::bigint as estimated_bytes
    from public.media_assets a where a.status in ('UPLOADING','READY')
  ), rates as (
    select
      case when c.value->>'otp_send' ~ '^[0-9]{1,6}(\.[0-9]{1,6})?$'
        and jsonb_typeof(c.value->'otp_send')='number' then (c.value->>'otp_send')::numeric end as otp_send,
      case when c.value->>'storage_gib_month' ~ '^[0-9]{1,6}(\.[0-9]{1,6})?$'
        and jsonb_typeof(c.value->'storage_gib_month')='number' then (c.value->>'storage_gib_month')::numeric end as storage_gib_month
    from public.app_config c where c.key='admin_health_cost_rates_egp'
  ), thresholds as (
    select coalesce((select c.value from public.app_config c where c.key='admin_health_thresholds'),'{}') as value
  )
  select jsonb_build_object(
    'outbox',(select to_jsonb(q) from authz._admin_health_outbox() q),
    'otp_24h',(select to_jsonb(o) from otp o),
    'booking_conflicts_24h',(select conflicts from commands),
    'storage',(select to_jsonb(s) from storage s),
    'recorded_command_outcomes_24h',(select recorded_outcomes_24h from commands),
    'cost_estimates_egp',jsonb_build_object(
      'otp_24h',(select round(r.otp_send*o.sent,2) from rates r cross join otp o),
      'tracked_storage_month',(select round(r.storage_gib_month*s.estimated_bytes/1073741824,2)
        from rates r cross join storage s)),
    'thresholds',(select jsonb_strip_nulls(jsonb_build_object(
      'outbox_lag_seconds',case when jsonb_typeof(t.value->'outbox_lag_seconds')='number' then t.value->'outbox_lag_seconds' end,
      'dead_letters',case when jsonb_typeof(t.value->'dead_letters')='number' then t.value->'dead_letters' end,
      'cron_stale_seconds',case when jsonb_typeof(t.value->'cron_stale_seconds')='number' then t.value->'cron_stale_seconds' end,
      'otp_failures_24h',case when jsonb_typeof(t.value->'otp_failures_24h')='number' then t.value->'otp_failures_24h' end,
      'booking_conflicts_24h',case when jsonb_typeof(t.value->'booking_conflicts_24h')='number' then t.value->'booking_conflicts_24h' end
    )) from thresholds t)
  );
end;
$$;

create function authz._admin_health_cron()
returns table(job_name text,active boolean,last_started_at timestamptz,last_finished_at timestamptz,status text)
language sql stable security definer set search_path='' as $$
  select j.jobname,j.active,r.start_time,r.end_time,
    case when r.status in ('succeeded','failed','running','starting','connecting','sending') then r.status end
  from cron.job j left join lateral (
    select d.start_time,d.end_time,d.status
    from cron.job_run_details d where d.jobid=j.jobid order by d.runid desc limit 1
  ) r on true
  where j.jobname in ('beauty-outbox-dispatch','beauty-expiration-sweep')
    and (select authz._admin_can_read_operations());
$$;

create function authz._admin_health_dead_letters()
returns table(id uuid,event_type text,attempts integer,occurred_at timestamptz)
language sql stable security definer set search_path='' as $$
  select e.id,e.event_type,e.attempts,e.occurred_at from private.outbox_events e
  where e.status='DEAD' and (select authz.auth_is_active() and exists (
    select 1 from authz._current_admin_access() a where a.role='OWNER_SUPERADMIN' and 'AUDIT_READ'=any(a.permissions)
  ))
  order by e.occurred_at,e.id limit 100;
$$;

create view public.v_admin_health_overview with (security_invoker=true) as select * from authz._admin_health_overview();
create view public.v_admin_health_cron with (security_invoker=true) as select * from authz._admin_health_cron();
create view public.v_admin_health_dead_letters with (security_invoker=true) as select * from authz._admin_health_dead_letters();
revoke all on public.v_admin_health_overview,public.v_admin_health_cron,public.v_admin_health_dead_letters
from public,anon,authenticated,service_role,edge_command;
grant select on public.v_admin_health_overview,public.v_admin_health_cron,public.v_admin_health_dead_letters to authenticated;

create function command.admin_retry_outbox(req jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  scope constant text := 'admin.retryOutbox';
  actor uuid := command._require_admin(scope,'AUDIT_READ',true);
  payload jsonb := req->'payload';
  reason text := btrim(payload->>'reason_text');
  event_id uuid;
  rid uuid;
  idem uuid;
  event_row private.outbox_events%rowtype;
  audit_id uuid;
  result jsonb;
begin
  if not exists (select 1 from authz._admin_access(actor) a where a.role='OWNER_SUPERADMIN') then
    perform public.raise_command_error('FORBIDDEN_SCOPE','OWNER_REQUIRED');
  end if;
  if req->>'command' is distinct from scope or jsonb_typeof(payload) is distinct from 'object'
    or payload-'reason_text'<>'{}' or jsonb_typeof(payload->'reason_text') is distinct from 'string'
    or char_length(reason) not between 1 and 500 or reason !~ '[^[:space:]]'
    or req->'expected_version' is distinct from 'null'::jsonb
    or jsonb_typeof(req->'aggregate_id') is distinct from 'string'
    or jsonb_typeof(req->'request_id') is distinct from 'string' or jsonb_typeof(req->'idempotency_key') is distinct from 'string' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_OUTBOX_RETRY');
  end if;

  event_id := (req->>'aggregate_id')::uuid;
  rid := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  result := command._idempotency_begin(actor,scope,idem,encode(sha256(
    convert_to(jsonb_build_array(event_id,reason)::text,'UTF8')),'hex'));
  if result is not null then return result; end if;

  select * into event_row from private.outbox_events e where e.id=event_id for update;
  if not found then perform public.raise_command_error('NOT_FOUND','OUTBOX_EVENT_NOT_FOUND'); end if;
  if event_row.status<>'DEAD' then perform public.raise_command_error('ILLEGAL_TRANSITION','OUTBOX_EVENT_NOT_DEAD'); end if;

  update private.outbox_events e set status='PENDING',attempts=0,available_at=clock_timestamp(),
    claim_token=null,lease_expires_at=null,last_error=null where e.id=event_id;
  audit_id := command._audit(rid,actor,'ADMIN',scope,'outbox_event',event_id,null,reason,
    jsonb_build_object('status','DEAD','attempts',event_row.attempts),
    jsonb_build_object('status','PENDING','attempts',0));
  result := jsonb_build_object('entity_id',event_id,'request_id',rid,'state','PENDING','version',1,
    'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
exception when invalid_text_representation then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_OUTBOX_RETRY');
  return null;
end;
$$;

revoke all on function authz._admin_can_read_operations(),private.admin_audit_snapshot(text,jsonb),
  authz._admin_audit_search(uuid,text,uuid,timestamptz,timestamptz,uuid,timestamptz,uuid,integer),
  public.admin_audit_search(uuid,text,uuid,timestamptz,timestamptz,uuid,timestamptz,uuid,integer),
  authz._admin_health_overview(),authz._admin_health_cron(),authz._admin_health_dead_letters(),command.admin_retry_outbox(jsonb)
from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_audit_search(uuid,text,uuid,timestamptz,timestamptz,uuid,timestamptz,uuid,integer),
  public.admin_audit_search(uuid,text,uuid,timestamptz,timestamptz,uuid,timestamptz,uuid,integer),
  authz._admin_health_overview(),authz._admin_health_cron(),authz._admin_health_dead_letters() to authenticated;
grant execute on function command.admin_retry_outbox(jsonb) to edge_command;

-- Aggregate-only safety reporting.  The source tables and retention facts stay
-- private; neither this function nor its views expose an actor, case, report,
-- booking, brand, or grant identifier.
create function authz._admin_safety_periods(p_grain text)
returns table(period_start date,period_end date,metrics jsonb)
language plpgsql stable security definer set search_path='' as $$
begin
  if not authz._admin_can_read_operations() or p_grain not in ('WEEK','MONTH') then return; end if;
  return query
  with params as (
    select date_trunc(lower(p_grain),statement_timestamp() at time zone 'Africa/Cairo') as start_at,
      case p_grain when 'WEEK' then interval '1 week' else interval '1 month' end as step
  ), bounded_periods as materialized (
    select (p.start_at-n*p.step)::date as period_start,(p.start_at-(n-1)*p.step)::date as period_end
    from params p cross join generate_series(0,7) n
  ), test_users as materialized (
    select p.user_id from public.profiles p where p.is_test
    union
    select f.user_id from private.local_verification_subjects f
  ), test_brands as materialized (
    select distinct m.brand_id from public.brand_memberships m join test_users t on t.user_id=m.user_id
    where m.member_role='OWNER' and m.status='ACTIVE'
  ), report_opened as materialized (
    select period.period_start,coalesce(c.severity::text,'NORMAL') severity,count(*) total
    from bounded_periods period
    join public.content_reports r on r.created_at >= (period.period_start::timestamp at time zone 'Africa/Cairo')
      and r.created_at < (period.period_end::timestamp at time zone 'Africa/Cairo')
    left join public.moderation_cases c on c.id=r.moderation_case_id
    where not exists(select 1 from test_users t where t.user_id in (r.reporter_user_id,c.subject_user_id))
      and not exists(select 1 from test_brands b where r.target_type='BRAND' and b.brand_id=r.target_id)
    group by 1,2
  ), report_closed as materialized (
    select period.period_start,coalesce(c.severity::text,'NORMAL') severity,count(distinct r.id) total
    from bounded_periods period
    join public.moderation_cases c on c.decided_at >= (period.period_start::timestamp at time zone 'Africa/Cairo')
      and c.decided_at < (period.period_end::timestamp at time zone 'Africa/Cairo')
      and c.case_status in ('DECIDED','CLOSED') and c.decided_at is not null
    join public.content_reports r on r.moderation_case_id=c.id
    where not exists(select 1 from test_users t where t.user_id in (r.reporter_user_id,c.subject_user_id))
      and not exists(select 1 from test_brands b where r.target_type='BRAND' and b.brand_id=r.target_id)
    group by 1,2
  ), action_time as materialized (
    select period.period_start,
      avg(extract(epoch from (c.decided_at-c.created_at))/3600.0) filter(where c.decided_at>=c.created_at) mean_hours,
      count(*) filter(where c.decided_at>=c.created_at) decided_count
    from bounded_periods period
    join public.moderation_cases c on c.decided_at >= (period.period_start::timestamp at time zone 'Africa/Cairo')
      and c.decided_at < (period.period_end::timestamp at time zone 'Africa/Cairo') and c.decided_at is not null
    where not exists(select 1 from test_users t where t.user_id=c.subject_user_id)
      and not exists(select 1 from public.content_reports r join test_users t on t.user_id=r.reporter_user_id
        where r.moderation_case_id=c.id)
    group by 1
  ), casting_decisions as materialized (
    select period.period_start,
      count(*) filter(where review.decision='APPROVED') approvals,
      count(*) filter(where review.decision='REJECTED') rejections
    from bounded_periods period
    join public.moderation_cases m on m.category='FIRST_CASTING_REVIEW' and m.decided_at is not null
      and m.decided_at >= (period.period_start::timestamp at time zone 'Africa/Cairo')
      and m.decided_at < (period.period_end::timestamp at time zone 'Africa/Cairo')
    join private.casting_revision_reviews review on review.case_id=m.id
    join public.castings casting on casting.id=review.casting_id
    where not exists(select 1 from test_users t where t.user_id=casting.created_by)
      and not exists(select 1 from test_brands b where b.brand_id=casting.brand_id)
    group by 1
  ), activations as materialized (
    select period.period_start,count(*) total
    from bounded_periods period join public.campaign_invite_claims claim
      on claim.activated_at >= (period.period_start::timestamp at time zone 'Africa/Cairo')
      and claim.activated_at < (period.period_end::timestamp at time zone 'Africa/Cairo')
    join public.campaign_invites invite on invite.id=claim.invite_id
    where not exists(select 1 from test_users t where t.user_id in (claim.user_id,invite.created_by))
      and not exists(select 1 from test_brands b where b.brand_id=claim.brand_id)
    group by 1
  ), completed_bookings as materialized (
    select period.period_start,count(*) total
    from bounded_periods period join public.service_bookings booking
      on booking.completed_at >= (period.period_start::timestamp at time zone 'Africa/Cairo')
      and booking.completed_at < (period.period_end::timestamp at time zone 'Africa/Cairo')
      and booking.booking_status='COMPLETED' and booking.completed_at is not null
    where not exists(select 1 from test_users t where t.user_id in (booking.client_user_id,booking.created_by_user_id))
      and not exists(select 1 from test_brands b where b.brand_id=booking.brand_id)
    group by 1
  ), issued_grants as materialized (
    select period.period_start,count(*) total
    from bounded_periods period join public.promotion_grants g
      on g.created_at >= (period.period_start::timestamp at time zone 'Africa/Cairo')
      and g.created_at < (period.period_end::timestamp at time zone 'Africa/Cairo')
    where g.target_type='BRAND' and not exists ( select 1 from test_brands b where b.brand_id=g.target_id
    ) group by 1
  ), expired_grants as materialized (
    select period.period_start,count(*) total
    from bounded_periods period join public.promotion_grants g
      on g.expires_at >= (period.period_start::timestamp at time zone 'Africa/Cairo')
      and g.expires_at < (period.period_end::timestamp at time zone 'Africa/Cairo')
    where g.target_type='BRAND' and g.grant_status<>'REVOKED' and g.expires_at<=statement_timestamp() and not exists ( select 1 from test_brands b where b.brand_id=g.target_id
    ) group by 1
  ), activity_names as (
    select array['booking_confirmed','manual_booking_created','casting_published','casting_applied','offer_created',
      'agreement_confirmed','collaboration_completed','deliverable_received','rebook_service_confirmed','rebook_collab_confirmed'] as keys
  ), first_actions as materialized (
    select f.actor_role,f.actor_ref,min(f.occurred_at) as first_at
    from private.retention_event_facts f cross join activity_names a
    where not f.is_test and f.event_name=any(a.keys) group by 1,2
  ), action_return as materialized (
    select period.period_start,count(*) cohort_size,
      count(*) filter(where first.first_at<=statement_timestamp()-interval '30 days') matured_30d,
      count(*) filter(where first.first_at<=statement_timestamp()-interval '30 days' and exists(
        select 1 from private.retention_event_facts later cross join activity_names a
        where not later.is_test and later.event_name=any(a.keys)
          and later.actor_role=first.actor_role and later.actor_ref=first.actor_ref
          and later.occurred_at>=(date_trunc('day',first.first_at at time zone 'Africa/Cairo')+interval '1 day') at time zone 'Africa/Cairo'
          and later.occurred_at<=first.first_at+interval '30 days'
      )) returned_30d
    from bounded_periods period join first_actions first
      on first.first_at >= (period.period_start::timestamp at time zone 'Africa/Cairo')
      and first.first_at < (period.period_end::timestamp at time zone 'Africa/Cairo')
    group by 1
  )
  select period.period_start,period.period_end,jsonb_build_object(
    'reports_opened_by_severity',coalesce((select jsonb_object_agg(x.severity,x.total) from report_opened x
      where x.period_start=period.period_start),'{}'::jsonb),
    'reports_closed_by_severity',coalesce((select jsonb_object_agg(x.severity,x.total) from report_closed x
      where x.period_start=period.period_start),'{}'::jsonb),
    'mean_time_to_action_hours',(select round(x.mean_hours::numeric,2) from action_time x where x.period_start=period.period_start),
    'cases_actioned',coalesce((select x.decided_count from action_time x where x.period_start=period.period_start),0),
    'first_casting_approvals',coalesce((select x.approvals from casting_decisions x where x.period_start=period.period_start),0),
    'first_casting_rejections',coalesce((select x.rejections from casting_decisions x where x.period_start=period.period_start),0),
    'founder_activations',coalesce((select x.total from activations x where x.period_start=period.period_start),0),
    'completed_bookings',coalesce((select x.total from completed_bookings x where x.period_start=period.period_start),0),
    'grants_issued',coalesce((select x.total from issued_grants x where x.period_start=period.period_start),0),
    'grants_expired',coalesce((select x.total from expired_grants x where x.period_start=period.period_start),0),
    'action_return_30d',jsonb_build_object('cohort_size',coalesce((select x.cohort_size from action_return x where x.period_start=period.period_start),0),
      'matured_30d',coalesce((select x.matured_30d from action_return x where x.period_start=period.period_start),0),
      'returned_30d',coalesce((select x.returned_30d from action_return x where x.period_start=period.period_start),0))
  ) metrics
  from bounded_periods period
  order by period.period_start;
end;
$$;

create view public.v_admin_safety_weekly with (security_invoker=true) as
  select * from authz._admin_safety_periods('WEEK');
create view public.v_admin_safety_monthly with (security_invoker=true) as
  select * from authz._admin_safety_periods('MONTH');

revoke all on function authz._admin_safety_periods(text) from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_safety_periods(text) to authenticated;
revoke all on public.v_admin_safety_weekly,public.v_admin_safety_monthly from public,anon,authenticated,service_role,edge_command;
grant select on public.v_admin_safety_weekly,public.v_admin_safety_monthly to authenticated;
