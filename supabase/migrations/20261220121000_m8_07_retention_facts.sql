alter table public.app_config add constraint retention_actor_salt_private
  check (key<>'retention_actor_salt' or not client_visible);
insert into public.app_config(key,value,value_type,description,client_visible)
values ('retention_actor_salt',to_jsonb(encode(extensions.gen_random_bytes(32),'hex')),'string',
  'Key for first-party retention actor and entity references',false)
on conflict (key) do nothing;

create table private.retention_event_facts (
  event_name text not null,
  actor_ref bytea not null check (octet_length(actor_ref)=32),
  actor_role text not null check (actor_role in ('CLIENT','MODEL','PROFESSIONAL')),
  entity_ref bytea not null check (octet_length(entity_ref)=32),
  occurred_at timestamptz not null,
  is_test boolean not null,
  primary key (event_name,actor_ref,actor_role,entity_ref)
);
create index retention_fact_actor_time_idx on private.retention_event_facts(actor_role,actor_ref,occurred_at) where not is_test;
alter table private.retention_event_facts enable row level security;
revoke all on private.retention_event_facts from public,anon,authenticated,service_role,edge_command;

create function private.write_retention_fact(p_name text,p_actor uuid,p_role text,p_entity uuid,p_at timestamptz)
returns void language sql set search_path='' as $$
  insert into private.retention_event_facts(event_name,actor_ref,actor_role,entity_ref,occurred_at,is_test)
  select p_name,extensions.hmac(convert_to('actor:' || p_role || ':' || p_actor::text,'UTF8'),key.bytes,'sha256'),
    p_role,extensions.hmac(convert_to('entity:' || p_entity::text,'UTF8'),key.bytes,'sha256'),p_at,
    profile.is_test or exists (select 1 from private.local_verification_subjects fixture where fixture.user_id=p_actor)
  from public.profiles profile
  cross join lateral (
    select decode(config.value #>> '{}','hex') bytes from public.app_config config
    where config.key='retention_actor_salt' and not config.client_visible
      and length(config.value #>> '{}')=64 and config.value #>> '{}' !~ '[^0-9a-f]'
  ) key
  where profile.user_id=p_actor and p_entity is not null
  on conflict (event_name,actor_ref,actor_role,entity_ref) do nothing;
$$;

create function command.process_retention_fact(p_event uuid,p_claim uuid)
returns void language plpgsql security definer set search_path='' as $$
declare
  e private.outbox_events%rowtype;
  member record;
  actor uuid;
  actor_role text;
  owner_id uuid;
  booking public.service_bookings%rowtype;
  agreement public.collaboration_agreements%rowtype;
  event_name text;
  audit_actor uuid;
begin
  perform command._require_dispatch_job();
  select * into e from private.outbox_events
  where id=p_event and status='PROCESSING' and claim_token=p_claim and lease_expires_at>clock_timestamp()
  for update;
  if not found then return; end if;

  if e.aggregate_type='booking' and e.event_type in (
    'booking.requested','booking.confirmed','booking.cancelled','rebook_service_confirmed'
  ) then
    select * into booking from public.service_bookings where id=e.aggregate_id;
    if not found then return; end if;
    event_name := case e.event_type
      when 'booking.requested' then 'booking_started'
      when 'booking.confirmed' then 'booking_confirmed'
      when 'booking.cancelled' then 'booking_cancelled' else e.event_type end;
    if booking.client_user_id is not null then
      perform private.write_retention_fact(event_name,booking.client_user_id,'CLIENT',booking.id,e.occurred_at);
      if e.event_type='booking.confirmed' then
        perform private.write_retention_fact('booking_started',booking.client_user_id,'CLIENT',booking.id,booking.created_at);
      end if;
    elsif booking.created_via='BUSINESS_APP' and e.event_type in ('booking.requested','booking.confirmed') then
      perform private.write_retention_fact('manual_booking_created',booking.created_by_user_id,
        'PROFESSIONAL',booking.id,booking.created_at);
    end if;
    return;
  end if;

  if e.aggregate_type='rebook_service_draft' and e.event_type='rebook_service_started' then
    select a.actor_user_id into actor from public.audit_events a
    where a.id=e.aggregate_id and a.action_code='retention.rebookService';
    actor_role := 'CLIENT';
    event_name := e.event_type;
  elsif e.aggregate_type='casting' and e.event_type='casting.published' then
    select c.created_by into actor from public.castings c where c.id=e.aggregate_id;
    actor_role := 'PROFESSIONAL';
    event_name := 'casting_published';
  elsif e.aggregate_type='casting_application' and e.event_type='casting.application_changed'
    and e.payload->>'state'='SUBMITTED' then
    select a.model_user_id into actor from public.casting_applications a where a.id=e.aggregate_id and a.origin='APPLIED';
    actor_role := 'MODEL';
    event_name := 'casting_applied';
  elsif e.aggregate_type='collaboration_agreement' and e.event_type in (
    'collaboration.terms_changed','collaboration.agreement_confirmed','rebook_collab_started','rebook_collab_confirmed'
  ) then
    select * into agreement from public.collaboration_agreements where id=e.aggregate_id;
    if not found then return; end if;
    if e.event_type='collaboration.terms_changed' then
      select a.actor_user_id into audit_actor from public.audit_events a
      where a.id::text=e.payload->>'audit_event_id' and a.target_id=agreement.id and a.action_code='collaboration.offerOrCounter';
      actor := audit_actor;
      actor_role := case when actor=agreement.model_user_id then 'MODEL' else 'PROFESSIONAL' end;
      event_name := 'offer_created';
    elsif e.event_type='collaboration.agreement_confirmed' then
      select s.actor_user_id into owner_id from public.agreement_signatures s
      where s.agreement_version_id=agreement.confirmed_version_id and s.party='BRAND';
      perform private.write_retention_fact('agreement_confirmed',owner_id,'PROFESSIONAL',agreement.id,e.occurred_at);
      actor := agreement.model_user_id;
      actor_role := 'MODEL';
      event_name := 'agreement_confirmed';
    else
      select version.created_by into actor from public.agreement_versions version
      where version.agreement_id=agreement.id and version.version_no=1;
      actor_role := case when actor=agreement.model_user_id then 'MODEL' else 'PROFESSIONAL' end;
      event_name := e.event_type;
    end if;
  elsif e.aggregate_type='collaboration_session' and e.event_type='collaboration.session_completed' then
    for member in
      select a.model_user_id,s.actor_user_id as brand_actor,a.id
      from public.collaboration_agreements a
      join public.agreement_signatures s on s.agreement_version_id=a.confirmed_version_id and s.party='BRAND'
      where a.session_id=e.aggregate_id and a.confirmed_version_id is not null and a.agreement_status in ('CONFIRMED','DISPUTED')
    loop
      perform private.write_retention_fact('collaboration_completed',member.model_user_id,'MODEL',member.id,e.occurred_at);
      perform private.write_retention_fact('collaboration_completed',member.brand_actor,'PROFESSIONAL',member.id,e.occurred_at);
    end loop;
    return;
  elsif e.aggregate_type='verification_check' and e.event_type in ('verification.started','verification.succeeded','verification.failed') then
    select v.subject_user_id into actor from public.verification_checks v where v.id=e.aggregate_id;
    actor_role := 'MODEL';
    event_name := replace(e.event_type,'verification.','photo_verification_');
  elsif e.aggregate_type='collaboration_deliverable' and e.event_type='deliverable.received' then
    select case when d.owed_by='BRAND' then a.model_user_id else s.actor_user_id end,
      case when d.owed_by='BRAND' then 'MODEL' else 'PROFESSIONAL' end
    into actor,actor_role
    from public.collaboration_deliverables d
    join public.collaboration_agreements a on a.id=d.agreement_id
    left join public.agreement_signatures s on s.agreement_version_id=a.confirmed_version_id and s.party='BRAND'
    where d.id=e.aggregate_id;
    event_name := 'deliverable_received';
  elsif e.aggregate_type='campaign_invite_claim' and e.event_type in ('invite.claimed','invite.activated') then
    select c.user_id,case when c.brand_id is not null then 'PROFESSIONAL'
      when exists (select 1 from public.model_profiles m where m.user_id=c.user_id) then 'MODEL'
      else 'CLIENT' end into actor,actor_role
    from public.campaign_invite_claims c where c.id=e.aggregate_id;
    event_name := case when e.event_type='invite.claimed' then 'invite_claimed' else 'onboarding_activated' end;
  elsif e.aggregate_type='promotion_grant' and e.event_type in ('grant.issued','grant.expired') then
    select case when g.target_type='USER' then g.target_id else m.user_id end,
      case when g.target_type='BRAND' then 'PROFESSIONAL'
        when exists(select 1 from public.model_profiles mp where mp.user_id=g.target_id) then 'MODEL'
        else 'PROFESSIONAL' end
    into actor,actor_role
    from public.promotion_grants g
    left join public.brand_memberships m on g.target_type='BRAND' and m.brand_id=g.target_id
      and m.member_role='OWNER' and m.status='ACTIVE'
    where g.id=e.aggregate_id and (e.event_type='grant.issued' or (
      g.grant_status='ACTIVE' and g.expires_at<=clock_timestamp() and g.expires_at=(e.payload->>'expires_at')::timestamptz
    ));
    event_name := replace(e.event_type,'grant.','promo_grant_');
  elsif e.aggregate_type='content_report' and e.event_type='report.submitted' then
    select r.reporter_user_id into actor from public.content_reports r where r.id=e.aggregate_id;
    actor_role := case
      when exists(select 1 from public.model_profiles m where m.user_id=actor) then 'MODEL'
      when exists(select 1 from public.brand_memberships m where m.user_id=actor and m.status='ACTIVE') then 'PROFESSIONAL'
      else 'CLIENT' end;
    event_name := 'report_submitted';
  else
    return;
  end if;
  perform private.write_retention_fact(event_name,actor,actor_role,e.aggregate_id,
    case when e.event_type='grant.expired' then (e.payload->>'expires_at')::timestamptz else e.occurred_at end);
end;
$$;

create function private.queue_retention_trigger()
returns trigger language plpgsql set search_path='' as $$
begin
  perform command._outbox(TG_ARGV[0],TG_ARGV[1],new.id,'{}');
  return new;
end;
$$;

create trigger retention_verification_started after insert on public.verification_checks
for each row execute function private.queue_retention_trigger('verification.started','verification_check');
create trigger retention_report_submitted after insert on public.content_reports
for each row execute function private.queue_retention_trigger('report.submitted','content_report');

create trigger retention_deliverable_received after update of deliverable_status on public.collaboration_deliverables
for each row when (new.deliverable_status='RECEIVED' and old.deliverable_status<>'RECEIVED')
execute function private.queue_retention_trigger('deliverable.received','collaboration_deliverable');
create trigger retention_invite_claimed after insert on public.campaign_invite_claims
for each row execute function private.queue_retention_trigger('invite.claimed','campaign_invite_claim');
create trigger retention_invite_activated after update of activated_at on public.campaign_invite_claims
for each row when (new.activated_at is not null and old.activated_at is null)
execute function private.queue_retention_trigger('invite.activated','campaign_invite_claim');

create function private.queue_retention_grant()
returns trigger language plpgsql set search_path='' as $$
begin
  if TG_OP='INSERT' then
    perform command._outbox('grant.issued','promotion_grant',new.id,'{}');
  end if;
  perform command._outbox('grant.expired','promotion_grant',new.id,jsonb_build_object('expires_at',new.expires_at),new.expires_at);
  return new;
end;
$$;
create trigger retention_grant_lifecycle after insert or update of expires_at on public.promotion_grants
for each row execute function private.queue_retention_grant();

create function authz._admin_role_retention_weekly()
returns table(activity_week date,actor_role text,weekly_active bigint,cohort_size bigint,
  matured_7d bigint,returned_7d bigint,matured_30d bigint,returned_30d bigint,
  clients_repeat_eligible bigint,clients_repeat_60d bigint)
language sql stable security definer set search_path='' as $$
  with meaningful as not materialized (
    select f.actor_role,f.actor_ref,f.event_name,f.occurred_at
    from private.retention_event_facts f
    where not f.is_test and (select authz.auth_admin_can('AUDIT_READ'))
      and f.event_name in ('booking_confirmed','manual_booking_created','casting_published','casting_applied',
        'offer_created','agreement_confirmed','collaboration_completed','deliverable_received','rebook_service_confirmed','rebook_collab_confirmed')
  ), weekly as (
    select date_trunc('week',f.occurred_at at time zone 'Africa/Cairo')::date as week,f.actor_role,
      count(distinct f.actor_ref) as active
    from meaningful f group by 1,2
  ), first_actions as (
    select f.actor_role,f.actor_ref,min(f.occurred_at) as first_at
    from meaningful f group by f.actor_role,f.actor_ref
  ), cohorts as (
    select date_trunc('week',fa.first_at at time zone 'Africa/Cairo')::date as week,fa.actor_role,
      count(*) as cohort_size,
      count(*) filter (where fa.first_at<=now()-interval '7 days') as matured_7d,
      count(*) filter (where fa.first_at<=now()-interval '7 days' and exists (
        select 1 from meaningful f where f.actor_ref=fa.actor_ref and f.actor_role=fa.actor_role
          and (f.occurred_at at time zone 'Africa/Cairo')::date>(fa.first_at at time zone 'Africa/Cairo')::date
          and f.occurred_at<=fa.first_at+interval '7 days'
      )) as returned_7d,
      count(*) filter (where fa.first_at<=now()-interval '30 days') as matured_30d,
      count(*) filter (where fa.first_at<=now()-interval '30 days' and exists (
        select 1 from meaningful f where f.actor_ref=fa.actor_ref and f.actor_role=fa.actor_role
          and (f.occurred_at at time zone 'Africa/Cairo')::date>(fa.first_at at time zone 'Africa/Cairo')::date
          and f.occurred_at<=fa.first_at+interval '30 days'
      )) as returned_30d,
      count(*) filter (where fa.actor_role='CLIENT' and fa.first_at<=now()-interval '60 days') as clients_repeat_eligible,
      count(*) filter (where fa.actor_role='CLIENT' and fa.first_at<=now()-interval '60 days' and (
        select count(*) from meaningful f where f.actor_ref=fa.actor_ref and f.actor_role='CLIENT'
          and f.event_name='booking_confirmed' and f.occurred_at between fa.first_at and fa.first_at+interval '60 days'
      )>=2) as clients_repeat_60d
    from first_actions fa group by 1,2
  )
  select w.week,w.actor_role,w.active,coalesce(c.cohort_size,0),
    coalesce(c.matured_7d,0),coalesce(c.returned_7d,0),coalesce(c.matured_30d,0),coalesce(c.returned_30d,0),
    coalesce(c.clients_repeat_eligible,0),coalesce(c.clients_repeat_60d,0)
  from weekly w left join cohorts c on c.week=w.week and c.actor_role=w.actor_role;
$$;

create view public.v_admin_role_retention_weekly with (security_invoker=true) as
select * from authz._admin_role_retention_weekly();

revoke all on function private.write_retention_fact(text,uuid,text,uuid,timestamptz),private.queue_retention_trigger(),private.queue_retention_grant(),
  command.process_retention_fact(uuid,uuid),authz._admin_role_retention_weekly()
  from public,anon,authenticated,service_role,edge_command;
grant execute on function command.process_retention_fact(uuid,uuid) to edge_command;
grant execute on function authz._admin_role_retention_weekly() to authenticated;
revoke all on public.v_admin_role_retention_weekly from public,anon,authenticated,service_role,edge_command;
grant select on public.v_admin_role_retention_weekly to authenticated;
-- A claim can expire while a worker is waiting on the row lock. In that case
-- leave the event and its inbox, push and analytics side effects untouched.
create function command.deliver_outbox_event(p_event uuid,p_claim uuid,p_push boolean)
returns boolean language plpgsql security definer set search_path='' as $$
declare
  e private.outbox_events%rowtype;
begin
  perform command._require_dispatch_job();
  select * into e from private.outbox_events where id=p_event and claim_token=p_claim for update;
  if not found then return false; end if;
  if e.status='DONE' then return true; end if;
  if e.status<>'PROCESSING' or e.lease_expires_at<=clock_timestamp() then return false; end if;
  perform command.materialize_notifications(p_event,p_claim);
  perform command.process_retention_fact(p_event,p_claim);
  if p_push then perform command.enqueue_notification_push(p_event,p_claim); end if;
  if not command.complete_outbox(p_event,p_claim) then raise sqlstate 'P8027'; end if;
  return true;
exception when sqlstate 'P8027' then return false;
end;
$$;
revoke all on function command.deliver_outbox_event(uuid,uuid,boolean) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.deliver_outbox_event(uuid,uuid,boolean) to edge_command;
