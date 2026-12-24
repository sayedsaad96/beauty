-- Job claims are fenced: a worker whose lease expires cannot complete a newer
-- worker's claim. Delivery handlers must also be idempotent by event ID.
alter table private.outbox_events add column claim_token uuid, add column lease_expires_at timestamptz;
update private.outbox_events set status=case when attempts>=8 then 'DEAD' else 'PENDING' end,available_at=least(available_at,clock_timestamp()) where status='PROCESSING';
update private.outbox_events set status='DEAD' where status='PENDING' and attempts>=8;
alter table private.outbox_events add constraint outbox_claim_lease_check check (
 (status='PROCESSING' and claim_token is not null and lease_expires_at is not null)
 or (status<>'PROCESSING' and lease_expires_at is null)
);
create index outbox_expired_lease_idx on private.outbox_events(lease_expires_at,id) where status='PROCESSING';

-- Legacy rows do not record their window length. Preserve them conservatively
-- for the longest window in the deployed command set (one day).
alter table private.rate_limit_buckets add column window_end timestamptz;
update private.rate_limit_buckets set window_end=window_start+interval '1 day';
alter table private.rate_limit_buckets alter column window_end set not null;
create index rate_limit_window_end_idx on private.rate_limit_buckets(window_end);
create or replace function command._rate_limit(p_bucket_key text,p_window_seconds integer,p_max integer)
returns integer language plpgsql security definer set search_path='' as $$
declare consumed integer; started timestamptz;
begin
 if p_bucket_key is null or btrim(p_bucket_key)='' or p_window_seconds is null or p_window_seconds<1 or p_max is null or p_max<1 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_RATE_LIMIT'); end if;
 started:=date_bin(make_interval(secs=>p_window_seconds),clock_timestamp(),'epoch'::timestamptz);
 insert into private.rate_limit_buckets as bucket(bucket_key,window_start,window_end,count)
 values(p_bucket_key,started,started+make_interval(secs=>p_window_seconds),1)
 on conflict(bucket_key,window_start) do update set count=bucket.count+1,window_end=greatest(bucket.window_end,excluded.window_end)
 where bucket.count<p_max returning count into consumed;
 if not found then perform public.raise_command_error('RATE_LIMITED','RATE_LIMIT_EXCEEDED'); end if;
 return consumed;
end $$;

insert into public.app_config(key,value,value_type,description,client_visible)
values ('command_idempotency_retention_days','30'::jsonb,'number','Days to retain completed command idempotency outcomes',false)
on conflict(key) do nothing;

create table private.grant_expiry_reminders (
 grant_id uuid not null references public.promotion_grants(id), expires_at timestamptz not null,
 lead_days integer not null check(lead_days in (14,3)), created_at timestamptz not null default now(),
 primary key(grant_id,expires_at,lead_days)
);
alter table private.grant_expiry_reminders enable row level security;
revoke all on private.grant_expiry_reminders from public,anon,authenticated,service_role,edge_command;

create function command._require_dispatch_job() returns void language plpgsql set search_path='' as $$
declare ctx jsonb;
begin
 ctx:=nullif(current_setting('beauty.command_context',true),'')::jsonb;
 if jsonb_typeof(ctx) is distinct from 'object' or ctx->>'principal_kind' is distinct from 'system_job'
  or ctx->>'job' is distinct from 'jobs.dispatch' or ctx->>'scope' is distinct from 'jobs.dispatch'
  or ctx-array['principal_kind','job','scope','transaction_id']<>'{}'::jsonb
  or jsonb_typeof(ctx->'transaction_id') is distinct from 'string'
  or ctx->>'transaction_id' is distinct from pg_current_xact_id_if_assigned()::text then
  perform public.raise_command_error('FORBIDDEN_SCOPE','JOBS_DISPATCH_REQUIRED');
 end if;
exception when data_exception then perform public.raise_command_error('FORBIDDEN_SCOPE','JOBS_DISPATCH_REQUIRED');
end $$;

create function command.claim_outbox_batch() returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb; checked_at timestamptz:=clock_timestamp();
begin
 perform command._require_dispatch_job();
 -- Crashes count as attempts too. A final expired lease becomes DEAD without
 -- handing it to another worker; lock skipping allows multiple dispatchers.
 with terminal as (
  select id from private.outbox_events where status='PROCESSING' and lease_expires_at<=checked_at and attempts>=8
  order by lease_expires_at,id for update skip locked limit 50
 ) update private.outbox_events e set status='DEAD',lease_expires_at=null,claim_token=null,last_error='LEASE_EXPIRED'
 from terminal t where e.id=t.id;
 with candidates as (
  select id from private.outbox_events where (status='PENDING' and available_at<=checked_at and attempts<8)
   or (status='PROCESSING' and lease_expires_at<=checked_at and attempts<8)
  order by available_at,id for update skip locked limit 50
 ), claimed as (
  update private.outbox_events e set status='PROCESSING',attempts=e.attempts+1,
   claim_token=gen_random_uuid(),lease_expires_at=checked_at+interval '2 minutes'
  from candidates c where e.id=c.id
  returning e.id,e.event_type,e.aggregate_type,e.aggregate_id,e.payload,e.occurred_at,e.attempts,e.claim_token,e.lease_expires_at
 ) select coalesce(jsonb_agg(to_jsonb(c) order by c.occurred_at,c.id),'[]'::jsonb) into result from claimed c;
 return result;
end $$;

create function command.complete_outbox(p_id uuid,p_token uuid) returns boolean language plpgsql security definer set search_path='' as $$
begin
 perform command._require_dispatch_job();
 if p_id is null or p_token is null then perform public.raise_command_error('VALIDATION_ERROR','INVALID_OUTBOX_CLAIM'); end if;
 -- Evaluate the lease against the clock after any wait on this row.
 perform 1 from private.outbox_events where id = p_id for update;
 update private.outbox_events set status='DONE',lease_expires_at=null,last_error=null
 where id=p_id and status='PROCESSING' and claim_token=p_token and lease_expires_at>clock_timestamp();
 if found then return true; end if;
 return exists(select 1 from private.outbox_events where id=p_id and status='DONE' and claim_token=p_token);
end $$;

create function command.fail_outbox(p_id uuid,p_token uuid,p_error_code text) returns boolean language plpgsql security definer set search_path='' as $$
begin
 perform command._require_dispatch_job();
 if p_id is null or p_token is null or coalesce(p_error_code,'') !~ '^[A-Z][A-Z0-9_]{0,79}$' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_OUTBOX_FAILURE'); end if;
 perform 1 from private.outbox_events where id = p_id for update;
 update private.outbox_events set status=case when attempts>=8 then 'DEAD' else 'PENDING' end,
  available_at=case when attempts>=8 then available_at else clock_timestamp()+make_interval(secs=>least(3600,5*(2^(attempts-1))::integer)) end,
  lease_expires_at=null,claim_token=null,last_error=p_error_code
 where id=p_id and status='PROCESSING' and claim_token=p_token and lease_expires_at>clock_timestamp();
 return found;
end $$;
create index completed_command_idempotency_age_idx on private.command_idempotency(created_at) where response is not null;

create function command.sweep_expirations() returns jsonb language plpgsql security definer set search_path='' as $$
declare
 checked_at timestamptz:=clock_timestamp(); requests integer; holds integer; reviews integer:=0; reminders integer:=0;
 buckets integer; idempotencies integer; retention_days numeric; review_hours numeric; b record; g record; lead integer; inserted uuid;
begin
 perform command._require_dispatch_job();
 retention_days:=command._booking_config_nonnegative('command_idempotency_retention_days',30);
 if retention_days<14 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_IDEMPOTENCY_RETENTION'); end if;
 review_hours:=command._booking_config_nonnegative('service_completion_dispute_window_hours',72);
 requests:=command.expire_due_requests();
 holds:=command.expire_due_booking_holds();
 for b in
  select id from public.service_bookings s where s.booking_status='COMPLETED' and s.completed_at is not null
   and s.client_user_id is not null and s.booking_origin in ('MARKETPLACE_DISCOVERY','BRAND_SHARE_LINK') and s.review_eligible_at is null
   and (s.client_completion_ack_at is not null or extract(epoch from checked_at-s.completed_at)/3600>=review_hours)
   and not exists(select 1 from public.booking_disputes d where d.booking_id=s.id and d.dispute_status in ('OPEN','UNDER_REVIEW'))
  order by s.completed_at,s.id for update skip locked limit 100
 loop
  if command._recompute_review_eligibility(b.id) is not null then reviews:=reviews+1; end if;
 end loop;
 -- Extension changes expires_at and naturally gives a fresh pair of reminders.
 for g in
  select p.id,p.target_type,p.target_id,p.expires_at from public.promotion_grants p
  where p.grant_status='ACTIVE' and p.expires_at>checked_at and exists (
   select 1 from unnest(array[14,3]) days(n) where p.expires_at<=checked_at+make_interval(days=>days.n)
    and not exists(select 1 from private.grant_expiry_reminders r where r.grant_id=p.id and r.expires_at=p.expires_at and r.lead_days=days.n))
  order by p.expires_at,p.id for update skip locked limit 100
 loop
  foreach lead in array array[14,3] loop
   if g.expires_at<=checked_at+make_interval(days=>lead) then
    inserted:=null;
    insert into private.grant_expiry_reminders(grant_id,expires_at,lead_days) values(g.id,g.expires_at,lead)
     on conflict do nothing returning grant_id into inserted;
    if inserted is not null then
     perform command._outbox('grant.expiry_reminder','promotion_grant',g.id,jsonb_build_object('grant_id',g.id,'target_type',g.target_type,'target_id',g.target_id,'expires_at',g.expires_at,'lead_days',lead));
     reminders:=reminders+1;
    end if;
   end if;
  end loop;
 end loop;
 with expired as (select bucket_key,window_start from private.rate_limit_buckets where window_end<=checked_at order by window_end,bucket_key for update skip locked limit 1000)
 delete from private.rate_limit_buckets rb using expired e where rb.bucket_key=e.bucket_key and rb.window_start=e.window_start;
 get diagnostics buckets=row_count;
 with old as (select actor_id,command,idempotency_key from private.command_idempotency where response is not null and extract(epoch from checked_at-created_at)/86400>=retention_days order by created_at,actor_id for update skip locked limit 1000)
 delete from private.command_idempotency i using old o where i.actor_id=o.actor_id and i.command=o.command and i.idempotency_key=o.idempotency_key;
 get diagnostics idempotencies=row_count;
 return jsonb_build_object('requests_expired',requests,'holds_expired',holds,'reviews_eligible',reviews,'grant_reminders',reminders,'rate_buckets_pruned',buckets,'idempotency_pruned',idempotencies);
end $$;

-- The security-definer projection returns one aggregate row only to currently
-- authorized AAL2 staff; the raw outbox remains private.
create function authz._admin_health_outbox()
returns table(pending_count bigint,processing_count bigint,dead_count bigint,oldest_due_lag_seconds bigint)
language sql stable security definer set search_path='' as $$
 select count(*) filter(where e.status='PENDING'),count(*) filter(where e.status='PROCESSING'),count(*) filter(where e.status='DEAD'),
  coalesce(greatest(0,floor(extract(epoch from (now()-min(e.available_at) filter(where e.status='PENDING' and e.available_at<=now())))))::bigint,0)
 from private.outbox_events e where authz.auth_admin_can('AUDIT_READ')
 having authz.auth_admin_can('AUDIT_READ')
$$;
create view public.v_admin_health_outbox with (security_invoker=true) as select * from authz._admin_health_outbox();
revoke all on function authz._admin_health_outbox() from public,anon,authenticated,service_role,edge_command;
revoke all on public.v_admin_health_outbox from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_health_outbox() to authenticated;
grant select on public.v_admin_health_outbox to authenticated;
revoke all on function command._require_dispatch_job(),command.claim_outbox_batch(),command.complete_outbox(uuid,uuid),command.fail_outbox(uuid,uuid,text),command.sweep_expirations() from public,anon,authenticated,service_role,edge_command;
grant execute on function command.claim_outbox_batch(),command.complete_outbox(uuid,uuid),command.fail_outbox(uuid,uuid,text),command.sweep_expirations() to edge_command;



