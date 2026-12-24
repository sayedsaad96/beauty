create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  event_id uuid not null,
  category text not null check (category in ('BOOKING_TRANSACTIONAL','COLLABORATION_OPERATIONAL','SAFETY_ALERT')),
  template_key text not null,
  target_type text not null,
  target_id uuid not null,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  unique (user_id,event_id)
);

create index notifications_inbox_idx on public.notifications(user_id,created_at desc,id);
create index notifications_unread_idx on public.notifications(user_id) where read_at is null;
alter table public.notifications enable row level security;
revoke all on public.notifications from public,anon,authenticated,service_role,edge_command;
grant select,update(read_at) on public.notifications to authenticated;
create policy notification_own_read on public.notifications for select to authenticated
  using (user_id=(select auth.uid()) and (select authz.auth_is_active()));
create policy notification_own_mark_read on public.notifications for update to authenticated
  using (user_id=(select auth.uid()) and (select authz.auth_is_active()))
  with check (user_id=(select auth.uid()) and (select authz.auth_is_active()));

do $$
begin
  if exists (select 1 from pg_publication where pubname='supabase_realtime' and not puballtables) then
    alter publication supabase_realtime add table public.notifications;
  end if;
end;
$$;

-- Route using the authoritative aggregates and a fixed event vocabulary. Never
-- copy the outbox payload: it can include private notes and agreement terms.
create function command.materialize_notifications(p_event uuid,p_claim uuid)
returns void language plpgsql security definer set search_path='' as $$
declare
  e private.outbox_events%rowtype;
  recipients uuid[] := '{}';
  model_recipients uuid[] := '{}';
  brand uuid;
  branch uuid;
  related_session uuid;
  notification_category text;
begin
  perform command._require_dispatch_job();
  select * into e from private.outbox_events
  where id=p_event and status='PROCESSING' and claim_token=p_claim
    and lease_expires_at>clock_timestamp()
  for update;
  if not found then return; end if;

  if e.aggregate_type='booking' and e.event_type in (
    'booking.requested','booking.confirmed','booking.rejected','booking.awaiting_deposit',
    'booking.deposit_marked_sent','booking.deposit_verified_manually','booking.deposit_failed_or_disputed',
    'booking.refund_pending','booking.refund_marked_sent','booking.refund_acknowledged',
    'booking.refund_closed_by_moderation','booking.expired','booking.rescheduled','booking.cancelled',
    'booking.completed','booking.no_show','booking.client_ack_completion','booking.dispute_opened',
    'booking.dispute_resolved','booking.review_available'
  ) then
    notification_category := 'BOOKING_TRANSACTIONAL';
    select b.brand_id,b.branch_id,array[b.client_user_id] into brand,branch,recipients
    from public.service_bookings b where b.id=e.aggregate_id;
  elsif e.aggregate_type='casting_application' and e.event_type='casting.application_changed' then
    notification_category := 'COLLABORATION_OPERATIONAL';
    select c.brand_id,c.branch_id,array[a.model_user_id] into brand,branch,model_recipients
    from public.casting_applications a join public.castings c on c.id=a.casting_id
    where a.id=e.aggregate_id;
  elsif e.aggregate_type='collaboration_agreement' and e.event_type in (
    'collaboration.terms_changed','collaboration.agreement_confirmed','collaboration.agreement_cancelled',
    'collaboration.agreement_amendment_applied','collaboration.agreement_amendment_proposed',
    'collaboration.dispute_opened','collaboration.dispute_resolved','collaboration.reviews_published',
    'collaboration.payment_changed','collaboration.deliverable_changed','collaboration.review_available'
  ) then
    notification_category := 'COLLABORATION_OPERATIONAL';
    select a.brand_id,s.branch_id,array[a.model_user_id] into brand,branch,model_recipients
    from public.collaboration_agreements a join public.collaboration_sessions s on s.id=a.session_id
    where a.id=e.aggregate_id;
  elsif e.aggregate_type='collaboration_session' and e.event_type in (
    'collaboration.session_cancelled','collaboration.session_completed',
    'collaboration.session_amendment_applied','collaboration.session_amendment_proposed'
  ) then
    notification_category := 'COLLABORATION_OPERATIONAL';
    select s.brand_id,s.branch_id,s.id into brand,branch,related_session
    from public.collaboration_sessions s where s.id=e.aggregate_id;
    select coalesce(array_agg(a.model_user_id),'{}') into model_recipients
    from public.collaboration_agreements a
    where a.session_id=related_session and a.confirmed_version_id is not null;
  elsif e.aggregate_type='verification_check' and e.event_type in (
    'verification.succeeded','verification.failed'
  ) then
    notification_category := 'SAFETY_ALERT';
    select array[v.subject_user_id] into recipients
    from public.verification_checks v where v.id=e.aggregate_id;
  else
    return;
  end if;

  insert into public.notifications(user_id,event_id,category,template_key,target_type,target_id)
  select p.user_id,e.id,notification_category,replace(e.event_type,'.','_'),e.aggregate_type,e.aggregate_id
  from (
    select unnest(recipients || model_recipients) as user_id
    union
    select m.user_id from public.brand_memberships m
    where m.brand_id=brand and m.status='ACTIVE'
      and (m.member_role='OWNER' or exists (
        select 1 from public.branch_permissions bp
        where bp.membership_id=m.id and (bp.branch_id is null or bp.branch_id=branch)
          and bp.permission::text=case notification_category
            when 'BOOKING_TRANSACTIONAL' then 'BOOKINGS_VIEW' else 'COLLAB_CASTING_WRITE' end
      ))
  ) recipient
  join public.profiles p on p.user_id=recipient.user_id and p.account_status='ACTIVE'
  join auth.users u on u.id=p.user_id and u.deleted_at is null
  left join public.engagement_preferences preferences on preferences.user_id=p.user_id
  where notification_category<>'COLLABORATION_OPERATIONAL'
    or coalesce(preferences.collaboration_operational,true)
  on conflict (user_id,event_id) do nothing;
end;
$$;
revoke all on function command.materialize_notifications(uuid,uuid) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.materialize_notifications(uuid,uuid) to edge_command;

create function private.queue_fulfillment_notification()
returns trigger language plpgsql set search_path='' as $$
begin
  perform command._outbox(TG_ARGV[0],'collaboration_agreement',new.agreement_id,'{}');
  return new;
end;
$$;
revoke all on function private.queue_fulfillment_notification() from public,anon,authenticated,service_role,edge_command;

create trigger notification_payment_changed after update on public.agreement_payment_summaries
for each row when (new.payment_status is distinct from old.payment_status)
execute function private.queue_fulfillment_notification('collaboration.payment_changed');
create trigger notification_deliverable_changed after update on public.collaboration_deliverables
for each row when (new.deliverable_status is distinct from old.deliverable_status)
execute function private.queue_fulfillment_notification('collaboration.deliverable_changed');

create function private.queue_booking_review_notification()
returns trigger language plpgsql set search_path='' as $$
begin
  perform command._outbox('booking.review_available','booking',new.id,'{}');
  return new;
end;
$$;
revoke all on function private.queue_booking_review_notification() from public,anon,authenticated,service_role,edge_command;

create trigger notification_booking_review_available after update on public.service_bookings
for each row when (new.review_eligible_at is not null and old.review_eligible_at is null and new.client_user_id is not null)
execute function private.queue_booking_review_notification();
