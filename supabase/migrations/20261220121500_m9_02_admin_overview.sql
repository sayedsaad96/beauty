create table private.otp_events (
  event_ref text primary key check (length(event_ref)=64 and event_ref !~ '[^0-9a-f]'),
  outcome text not null check (outcome in ('SENT','FAILED','RATE_LIMITED')),
  is_test boolean not null,
  occurred_at timestamptz not null default clock_timestamp()
);
create index otp_events_occurred_idx on private.otp_events(occurred_at,event_ref);
alter table private.otp_events enable row level security;
revoke all on private.otp_events from public,anon,authenticated,service_role,edge_command;

create function command.record_sms_otp_outcome(p_event_ref text,p_outcome text,p_test boolean)
returns void language plpgsql security definer set search_path='' as $$
declare ctx jsonb := nullif(current_setting('beauty.command_context',true),'')::jsonb;
begin
  if jsonb_typeof(ctx) is distinct from 'object'
    or ctx->>'principal_kind' is distinct from 'provider'
    or ctx->>'provider' is distinct from 'supabase_auth'
    or ctx->>'scope' is distinct from 'auth.send_sms'
    or ctx->>'transaction_id' is distinct from pg_current_xact_id_if_assigned()::text
    or ctx-array['principal_kind','provider','scope','transaction_id']<>'{}'::jsonb then
    perform public.raise_command_error('UNAUTHENTICATED','SMS_HOOK_CONTEXT_REQUIRED');
  end if;
  if p_event_ref is null or length(p_event_ref)<>64 or p_event_ref ~ '[^0-9a-f]'
    or coalesce(p_outcome,'') not in ('SENT','FAILED','RATE_LIMITED') or p_test is null then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_SMS_METRIC');
  end if;
  insert into private.otp_events(event_ref,outcome,is_test)
  values (p_event_ref,p_outcome,p_test) on conflict (event_ref) do nothing;
  delete from private.otp_events o where o.event_ref in (
    select prior.event_ref from private.otp_events prior where prior.occurred_at<now()-interval '30 days'
    order by prior.occurred_at,prior.event_ref for update skip locked limit 200
  );
exception when invalid_text_representation then
  perform public.raise_command_error('UNAUTHENTICATED','SMS_HOOK_CONTEXT_REQUIRED');
end;
$$;
revoke all on function command.record_sms_otp_outcome(text,text,boolean) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.record_sms_otp_outcome(text,text,boolean) to edge_command;

create function authz._admin_owner_overview()
returns table(refreshed_at timestamptz,metrics jsonb)
language plpgsql stable security definer set search_path='' as $$
begin
  if not exists (select 1 from authz._current_admin_access() a where a.role='OWNER_SUPERADMIN') then return; end if;
  return query
  with human_accounts as materialized (
    select p.user_id,p.account_status,u.phone_confirmed_at is not null as phone_verified
    from public.profiles p join auth.users u on u.id=p.user_id and u.deleted_at is null
    where not p.is_test and not exists(select 1 from private.local_verification_subjects f where f.user_id=p.user_id)
  ), test_users as materialized (
    select p.user_id from public.profiles p where p.is_test
    union select f.user_id from private.local_verification_subjects f
  ), visible_brands as materialized (
    select b.id,b.brand_status from public.brands b where not exists (
      select 1 from public.brand_memberships m join test_users t on t.user_id=m.user_id
      where m.brand_id=b.id and m.member_role='OWNER' and m.status='ACTIVE'
    )
  ), role_totals as (
    select r.role,count(*) as registered,
      count(*) filter (where p.phone_verified and p.account_status='ACTIVE') as activated
    from public.user_roles r join human_accounts p on p.user_id=r.user_id group by r.role
  ), recent_bookings as (
    select b.booking_status,count(*) as last_30d,count(*) filter (where b.created_at>=now()-interval '7 days') as last_7d
    from public.service_bookings b join visible_brands brand on brand.id=b.brand_id
    where b.created_at>=now()-interval '30 days'
      and not exists (select 1 from test_users t where t.user_id in (b.client_user_id,b.created_by_user_id))
    group by b.booking_status
  ), open_case_reports as (
    select coalesce(c.severity::text,'NORMAL') as severity,count(*) as total
    from public.content_reports r join human_accounts p on p.user_id=r.reporter_user_id
    left join public.moderation_cases c on c.id=r.moderation_case_id
    where r.report_status<>'CLOSED' and (c.id is null or c.case_status not in ('DECIDED','CLOSED'))
    group by 1
  ), grants as (
    select count(*) as active,count(*) filter (where g.expires_at<=now()+interval '14 days') as expiring
    from public.promotion_grants g where g.grant_status='ACTIVE' and g.starts_at<=now() and g.expires_at>now()
      and ((g.target_type='BRAND' and exists(select 1 from visible_brands b where b.id=g.target_id))
        or (g.target_type='USER' and exists(select 1 from human_accounts p where p.user_id=g.target_id)))
  ), invites as materialized (
    select i.id,i.invite_status,i.expires_at from public.campaign_invites i
    where not exists(select 1 from test_users t where t.user_id=i.created_by)
  ), claims as materialized (
    select c.id,c.activated_at from public.campaign_invite_claims c join invites i on i.id=c.invite_id
    join human_accounts p on p.user_id=c.user_id
    where c.brand_id is null or exists(select 1 from visible_brands b where b.id=c.brand_id)
  ), otp as (
    select count(*) filter (where o.outcome='SENT') as sent,count(*) filter (where o.outcome='FAILED') as failed,
      count(*) filter (where o.outcome='RATE_LIMITED') as rate_limited
    from private.otp_events o where not o.is_test and o.occurred_at>=now()-interval '24 hours'
  ), queue as (
    select count(*) filter (where e.status='PENDING' and e.available_at<=now()) as ready,
      count(*) filter (where e.status='DEAD') as dead,
      coalesce(extract(epoch from now()-min(e.available_at) filter (where e.status='PENDING' and e.available_at<=now()))::bigint,0) as lag_seconds
    from private.outbox_events e
  )
  select statement_timestamp(),jsonb_build_object(
    'accounts',coalesce((select jsonb_object_agg(r.role,jsonb_build_object('registered',r.registered,'activated',r.activated)) from role_totals r),'{}'),
    'brands',coalesce((select jsonb_object_agg(v.status,v.total) from (
      select b.brand_status as status,count(*) total from visible_brands b group by b.brand_status) v),'{}'),
    'branches',coalesce((select jsonb_object_agg(v.status,v.total) from (
      select b.status,count(*) total from public.branches b join visible_brands brand on brand.id=b.brand_id group by b.status) v),'{}'),
    'models',coalesce((select jsonb_object_agg(v.status,v.total) from (
      select m.eligibility_state as status,count(*) total from public.model_profiles m
      join human_accounts p on p.user_id=m.user_id group by m.eligibility_state) v),'{}'),
    'bookings_7d',coalesce((select jsonb_object_agg(b.booking_status,b.last_7d) from recent_bookings b),'{}'),
    'bookings_30d',coalesce((select jsonb_object_agg(b.booking_status,b.last_30d) from recent_bookings b),'{}'),
    'castings',jsonb_build_object(
      'open',(select count(*) from public.castings c join visible_brands b on b.id=c.brand_id
        where c.casting_status='PUBLISHED' and c.starts_at>now() and not exists(select 1 from test_users t where t.user_id=c.created_by)),
      'first_review_pending',(select count(*) from private.casting_revision_reviews r join public.castings c on c.id=r.casting_id
        join visible_brands b on b.id=c.brand_id where r.decision='PENDING' and r.revision=c.revision
        and not exists(select 1 from test_users t where t.user_id=c.created_by))),
    'open_reports',coalesce((select jsonb_object_agg(r.severity,r.total) from open_case_reports r),'{}'),
    'otp_24h',(select to_jsonb(o) from otp o),
    'outbox',(select to_jsonb(q) from queue q),
    'grants',(select to_jsonb(g) from grants g),
    'founder_invites',jsonb_build_object(
      'issued',(select count(*) from invites),
      'claimed',(select count(*) from claims),
      'activated',(select count(*) from claims c where c.activated_at is not null),
      'granted',(select count(*) from claims c where exists(select 1 from public.promotion_grants g where g.invite_claim_id=c.id)),
      'expired',(select count(*) from invites i where i.invite_status<>'REVOKED' and i.expires_at<=now()))
  );
end;
$$;
revoke all on function authz._admin_owner_overview() from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_owner_overview() to authenticated;
create view public.v_admin_overview with (security_invoker=true) as select * from authz._admin_owner_overview();
revoke all on public.v_admin_overview from public,anon,authenticated,service_role,edge_command;
grant select on public.v_admin_overview to authenticated;
