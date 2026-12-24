create index booking_schedule_reminder_idx on public.service_bookings(scheduled_start_at,id)
where booking_status='CONFIRMED';
create index collaboration_schedule_reminder_idx on public.collaboration_sessions(starts_at,id)
where session_status='SCHEDULED';
create index collaboration_deliverable_reminder_idx on public.collaboration_deliverables(due_at,id)
where deliverable_status in ('AWAITING_DELIVERY','REVISION_REQUESTED');
create index collaboration_review_reminder_idx on private.collaboration_review_gates(eligible_at,agreement_id);

create table private.notification_reminders (
  event_type text not null,
  aggregate_type text not null,
  aggregate_id uuid not null,
  due_at timestamptz not null,
  event_id uuid unique,
  primary key (event_type,aggregate_id,due_at)
);
create index notification_reminder_due_idx on private.notification_reminders(due_at);
alter table private.notification_reminders enable row level security;
revoke all on private.notification_reminders from public,anon,authenticated,service_role,edge_command;

create function command.queue_due_notifications()
returns integer language plpgsql security definer set search_path='' as $$
declare
  checked_at timestamptz := statement_timestamp();
  booking_lead interval;
  deposit_lead interval;
  session_lead interval;
  delivery_lead interval;
  item record;
  queued uuid;
  added integer := 0;
begin
  perform command._require_dispatch_job();
  booking_lead := make_interval(mins=>command._booking_config_nonnegative('booking_reminder_lead_minutes',1440)::integer);
  deposit_lead := make_interval(mins=>command._booking_config_nonnegative('deposit_reminder_lead_minutes',15)::integer);
  session_lead := make_interval(mins=>command._booking_config_nonnegative('collaboration_session_reminder_lead_minutes',1440)::integer);
  delivery_lead := make_interval(mins=>command._booking_config_nonnegative('collaboration_deliverable_reminder_lead_minutes',1440)::integer);
  delete from private.notification_reminders where due_at<checked_at-interval '7 days';

  for item in
    select candidate.* from (
      select 'booking.reminder' as kind,'booking' as aggregate,b.id,b.scheduled_start_at as due_at
      from public.service_bookings b where b.booking_status='CONFIRMED'
        and b.scheduled_start_at>checked_at and b.scheduled_start_at<=checked_at+booking_lead
      union all
      select 'booking.deposit_hold_expiring','booking',b.id,b.deposit_hold_expires_at
      from public.service_bookings b where b.booking_status='AWAITING_DEPOSIT'
        and b.deposit_hold_expires_at>checked_at and b.deposit_hold_expires_at<=checked_at+deposit_lead
      union all
      select 'collaboration.session_reminder','collaboration_session',s.id,s.starts_at
      from public.collaboration_sessions s
      where s.session_status='SCHEDULED' and s.starts_at>checked_at and s.starts_at<=checked_at+session_lead
        and exists (select 1 from public.collaboration_agreements a where a.session_id=s.id
          and a.agreement_status='CONFIRMED' and a.confirmed_version_id is not null)
      union all
      select 'collaboration.deliverable_due','collaboration_deliverable',d.id,d.due_at
      from public.collaboration_deliverables d
      join public.collaboration_agreements a on a.id=d.agreement_id and a.agreement_status='CONFIRMED'
      where d.due_at>checked_at and d.due_at<=checked_at+delivery_lead
        and d.deliverable_status in ('AWAITING_DELIVERY','REVISION_REQUESTED')
      union all
      select 'collaboration.review_available','collaboration_agreement',g.agreement_id,g.eligible_at
      from private.collaboration_review_gates g
      cross join lateral command._collaboration_review_window(g.agreement_id,checked_at) review
      where g.eligible_at>checked_at-interval '1 day' and g.eligible_at<=checked_at and review.gate_status='ELIGIBLE'
        and (select count(*) from public.collaboration_reviews r where r.agreement_id=g.agreement_id)<2
    ) candidate where not exists (
      select 1 from private.notification_reminders q
      where q.event_type=candidate.kind and q.aggregate_id=candidate.id and q.due_at=candidate.due_at
    )
    order by candidate.due_at,candidate.id,candidate.kind limit 150
  loop
    insert into private.notification_reminders(event_type,aggregate_type,aggregate_id,due_at)
    values(item.kind,item.aggregate,item.id,item.due_at) on conflict do nothing;
    if found then
      queued := command._outbox(item.kind,item.aggregate,item.id,'{}');
      update private.notification_reminders q set event_id=queued
      where q.event_type=item.kind and q.aggregate_id=item.id and q.due_at=item.due_at;
      added := added+1;
    end if;
  end loop;
  return added;
end;
$$;

-- Deadlines and recipients are checked again at delivery, after reschedules,
-- cancellations, new reviews or payment/fulfillment changes.
create function private.materialize_notification_reminder(p_event uuid)
returns void language plpgsql set search_path='' as $$
declare
  reminder private.notification_reminders%rowtype;
  brand uuid;
  branch uuid;
  subject uuid;
  route_type text;
  route_target uuid;
  category text;
  model_reviewed boolean := false;
  brand_reviewed boolean := false;
begin
  select * into reminder from private.notification_reminders where event_id=p_event;
  if not found then return; end if;
  route_type := reminder.aggregate_type;
  route_target := reminder.aggregate_id;

  if reminder.event_type in ('booking.reminder','booking.deposit_hold_expiring') then
    category := 'BOOKING_TRANSACTIONAL';
    select b.brand_id,b.branch_id,b.client_user_id into brand,branch,subject
    from public.service_bookings b where b.id=reminder.aggregate_id and reminder.due_at>clock_timestamp()
      and ((reminder.event_type='booking.reminder' and b.booking_status='CONFIRMED' and b.scheduled_start_at=reminder.due_at)
        or (reminder.event_type='booking.deposit_hold_expiring' and b.booking_status='AWAITING_DEPOSIT'
          and b.deposit_hold_expires_at=reminder.due_at));
  elsif reminder.event_type='collaboration.session_reminder' then
    category := 'COLLABORATION_OPERATIONAL';
    select s.brand_id,s.branch_id into brand,branch
    from public.collaboration_sessions s where s.id=reminder.aggregate_id
      and s.session_status='SCHEDULED' and s.starts_at=reminder.due_at and s.starts_at>clock_timestamp()
      and exists(select 1 from public.collaboration_agreements a
        where a.session_id=s.id and a.agreement_status='CONFIRMED' and a.confirmed_version_id is not null);
  elsif reminder.event_type='collaboration.deliverable_due' then
    category := 'COLLABORATION_OPERATIONAL';
    route_type := 'collaboration_agreement';
    select a.brand_id,s.branch_id,a.model_user_id,a.id into brand,branch,subject,route_target
    from public.collaboration_deliverables d join public.collaboration_agreements a on a.id=d.agreement_id
    join public.collaboration_sessions s on s.id=a.session_id
    where d.id=reminder.aggregate_id and a.agreement_status='CONFIRMED'
      and d.due_at=reminder.due_at and d.due_at>clock_timestamp()
      and d.deliverable_status in ('AWAITING_DELIVERY','REVISION_REQUESTED');
  elsif reminder.event_type='collaboration.review_available' then
    category := 'COLLABORATION_OPERATIONAL';
    select a.brand_id,s.branch_id,a.model_user_id into brand,branch,subject
    from public.collaboration_agreements a join public.collaboration_sessions s on s.id=a.session_id
    cross join lateral command._collaboration_review_window(a.id,statement_timestamp()) review
    where a.id=reminder.aggregate_id and review.gate_status='ELIGIBLE'
      and review.eligible_at=reminder.due_at and review.eligible_at>clock_timestamp()-interval '1 day';
    select coalesce(bool_or(r.from_party='MODEL'),false),coalesce(bool_or(r.from_party='BRAND'),false)
    into model_reviewed,brand_reviewed from public.collaboration_reviews r where r.agreement_id=reminder.aggregate_id;
  end if;
  if brand is null then return; end if;

  insert into public.notifications(user_id,event_id,category,template_key,target_type,target_id)
  select profile.user_id,p_event,category,replace(reminder.event_type,'.','_'),route_type,route_target
  from (
    select subject as user_id where subject is not null and not model_reviewed
    union
    select a.model_user_id from public.collaboration_agreements a
    where reminder.event_type='collaboration.session_reminder' and a.session_id=reminder.aggregate_id
      and a.agreement_status='CONFIRMED' and a.confirmed_version_id is not null
    union
    select m.user_id from public.brand_memberships m where m.brand_id=brand and m.status='ACTIVE' and not brand_reviewed
      and (m.member_role='OWNER' or exists(
        select 1 from public.branch_permissions bp where bp.membership_id=m.id
          and (bp.branch_id is null or bp.branch_id=branch)
          and bp.permission::text=case category when 'BOOKING_TRANSACTIONAL' then 'BOOKINGS_VIEW' else 'COLLAB_CASTING_WRITE' end
      ))
  ) recipient
  join public.profiles profile on profile.user_id=recipient.user_id and profile.account_status='ACTIVE'
  join auth.users u on u.id=profile.user_id and u.deleted_at is null
  left join public.engagement_preferences p on p.user_id=profile.user_id
  where category='BOOKING_TRANSACTIONAL' or coalesce(p.collaboration_operational,true)
  on conflict (user_id,event_id) do nothing;
end;
$$;

create function private.notify_moderation_outcome()
returns trigger language plpgsql security definer set search_path='' as $$
declare decision_event uuid;
begin
  decision_event := command._outbox('safety.case_decided','moderation_case',new.id,'{}');
  update public.content_reports r set report_status='CLOSED'
  where r.moderation_case_id=new.id and r.report_status<>'CLOSED';
  insert into public.notifications(user_id,event_id,category,template_key,target_type,target_id)
  select distinct on (recipient.user_id) recipient.user_id,decision_event,'SAFETY_ALERT','safety_case_decided',
    recipient.target_type,recipient.target_id
  from (
    select r.reporter_user_id as user_id,'content_report' as target_type,r.id as target_id
    from public.content_reports r where r.moderation_case_id=new.id
    union all
    select new.subject_user_id,'moderation_decision',new.id
  ) recipient
  join public.profiles profile on profile.user_id=recipient.user_id and profile.account_status in ('ACTIVE','RESTRICTED','SUSPENDED')
  join auth.users u on u.id=profile.user_id and u.deleted_at is null
  order by recipient.user_id,recipient.target_type,recipient.target_id
  on conflict (user_id,event_id) do nothing;
  return new;
end;
$$;
create trigger notification_moderation_decision after update of case_status on public.moderation_cases
for each row when (new.case_status='DECIDED' and old.case_status<>'DECIDED' and new.decision_code is not null
  and new.category in ('REPORT','RIGHTS','IMPERSONATION','PRIVACY','HOME_VISIT_SAFETY','APPEAL'))
execute function private.notify_moderation_outcome();

-- A restricted account can still read its own safety outcome and appeal.
create function authz.can_read_safety_inbox()
returns boolean language sql stable security definer set search_path='' as $$
  select exists (
    select 1 from public.profiles p join auth.users u on u.id=p.user_id and u.deleted_at is null
    where p.user_id=(select auth.uid()) and p.account_status in ('ACTIVE','RESTRICTED','SUSPENDED')
  );
$$;
revoke all on function authz.can_read_safety_inbox() from public,anon,authenticated,service_role,edge_command;
grant execute on function authz.can_read_safety_inbox() to authenticated;
alter policy notification_own_read on public.notifications using (
  user_id=(select auth.uid()) and ((select authz.auth_is_active())
    or (category='SAFETY_ALERT' and (select authz.can_read_safety_inbox())))
);
alter policy notification_own_mark_read on public.notifications
using (
  user_id=(select auth.uid()) and ((select authz.auth_is_active())
    or (category='SAFETY_ALERT' and (select authz.can_read_safety_inbox())))
)
with check (
  user_id=(select auth.uid()) and ((select authz.auth_is_active())
    or (category='SAFETY_ALERT' and (select authz.can_read_safety_inbox())))
);

create function private.specialize_collaboration_notification(e private.outbox_events)
returns void language plpgsql set search_path='' as $$
declare model_id uuid;
begin
  if e.aggregate_type='collaboration_agreement' and e.event_type='collaboration.terms_changed'
    and e.payload->>'state' in ('READY_TO_CONFIRM','AWAITING_VERIFICATION') then
    select a.model_user_id into model_id from public.collaboration_agreements a where a.id=e.aggregate_id;
    update public.notifications n set template_key=case
      when n.user_id=model_id and e.payload->>'state'='AWAITING_VERIFICATION' then 'collaboration_verification_required'
      else 'collaboration_approvals_complete' end
    where n.event_id=e.id;
  elsif e.aggregate_type='casting_application' and e.event_type='casting.application_changed'
    and exists (
      select 1 from public.audit_events a
      where a.id=case when pg_input_is_valid(e.payload->>'audit_event_id','uuid')
        then (e.payload->>'audit_event_id')::uuid end
        and a.action_code='casting.inviteModel' and a.target_id=e.aggregate_id
    ) then
    select a.model_user_id into model_id from public.casting_applications a where a.id=e.aggregate_id;
    update public.notifications n set template_key='casting_invitation_received'
    where n.event_id=e.id and n.user_id=model_id;
  end if;
end;
$$;
revoke all on function private.specialize_collaboration_notification(private.outbox_events)
  from public,anon,authenticated,service_role,edge_command;

create or replace function command.deliver_outbox_event(p_event uuid,p_claim uuid,p_push boolean)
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
  perform private.specialize_collaboration_notification(e);
  perform private.materialize_notification_reminder(p_event);
  perform command.process_retention_fact(p_event,p_claim);
  if p_push then perform command.enqueue_notification_push(p_event,p_claim); end if;
  if not command.complete_outbox(p_event,p_claim) then raise sqlstate 'P8027'; end if;
  return true;
exception when sqlstate 'P8027' then return false;
end;
$$;

revoke all on function command.queue_due_notifications(),private.materialize_notification_reminder(uuid),
  private.notify_moderation_outcome() from public,anon,authenticated,service_role,edge_command;
grant execute on function command.queue_due_notifications() to edge_command;
