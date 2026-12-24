create table private.notification_push_attempts (
  notification_id uuid not null references public.notifications(id) on delete cascade,
  device_id uuid not null references private.push_devices(id) on delete cascade,
  device_version integer not null,
  created_at timestamptz not null default now(),
  attempted_at timestamptz,
  primary key (notification_id,device_id)
);
create index notification_push_pending_idx on private.notification_push_attempts(created_at)
  where attempted_at is null;
create index notification_push_age_idx on private.notification_push_attempts(created_at);
alter table private.notification_push_attempts enable row level security;
revoke all on private.notification_push_attempts from public,anon,authenticated,service_role,edge_command;

create function command.enqueue_notification_push(p_event uuid,p_claim uuid)
returns void language plpgsql security definer set search_path='' as $$
begin
  perform command._require_dispatch_job();
  insert into private.notification_push_attempts(notification_id,device_id,device_version)
  select n.id,d.id,d.version
  from private.outbox_events e
  join public.notifications n on n.event_id=e.id and n.created_at>now()-interval '1 day'
  join private.push_devices d on d.user_id=n.user_id and d.revoked_at is null
  where e.id=p_event and e.status='PROCESSING' and e.claim_token=p_claim
    and e.lease_expires_at>clock_timestamp()
  on conflict (notification_id,device_id) do nothing;
end;
$$;

create function command.claim_notification_push()
returns table(notification_id uuid, device_id uuid, device_version integer,
  token_ciphertext text, token_fingerprint text)
language plpgsql security definer set search_path='' as $$
begin
  perform command._require_dispatch_job();
  delete from private.notification_push_attempts q where q.created_at<now()-interval '1 day';

  -- Claim once before contacting FCM. A worker crash cannot produce a second
  -- push for the same inbox entry and device.
  return query
  with selected as (
    select q.notification_id,q.device_id
    from private.notification_push_attempts q
    join public.notifications n on n.id=q.notification_id and n.read_at is null
    join private.push_devices d on d.id=q.device_id and d.user_id=n.user_id
      and d.version=q.device_version and d.revoked_at is null
    join public.profiles profile on profile.user_id=n.user_id and profile.account_status='ACTIVE'
    join auth.users u on u.id=profile.user_id and u.deleted_at is null
    left join public.engagement_preferences p on p.user_id=n.user_id
    cross join lateral (select (now() at time zone 'Africa/Cairo')::time as local_time) local_clock
    where q.attempted_at is null
      and (n.category<>'COLLABORATION_OPERATIONAL' or coalesce(p.collaboration_operational,true))
      and (
        n.template_key not in ('casting_application_changed','collaboration_reviews_published')
        or p.quiet_hours_start is null
        or not case when p.quiet_hours_start<p.quiet_hours_end
          then local_clock.local_time>=p.quiet_hours_start and local_clock.local_time<p.quiet_hours_end
          else local_clock.local_time>=p.quiet_hours_start or local_clock.local_time<p.quiet_hours_end end
      )
    order by q.created_at,q.notification_id,q.device_id
    for update of q skip locked limit 30
  ), claimed as (
    update private.notification_push_attempts q set attempted_at=clock_timestamp()
    from selected s where q.notification_id=s.notification_id and q.device_id=s.device_id
    returning q.notification_id,q.device_id,q.device_version
  )
  select c.notification_id,c.device_id,c.device_version,encode(d.token_ciphertext,'hex'),d.token_fingerprint
  from claimed c join private.push_devices d on d.id=c.device_id;
end;
$$;

create function command.revoke_notification_push_device(p_device uuid,p_version integer)
returns void language plpgsql security definer set search_path='' as $$
begin
  perform command._require_dispatch_job();
  update private.push_devices d set revoked_at=clock_timestamp(),version=version+1
  where d.id=p_device and d.version=p_version and d.revoked_at is null
    and exists(select 1 from private.notification_push_attempts q where q.device_id=d.id
      and q.device_version=p_version and q.attempted_at is not null);
end;
$$;

revoke all on function command.enqueue_notification_push(uuid,uuid),command.claim_notification_push(),
  command.revoke_notification_push_device(uuid,integer) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.enqueue_notification_push(uuid,uuid),command.claim_notification_push(),
  command.revoke_notification_push_device(uuid,integer) to edge_command;
