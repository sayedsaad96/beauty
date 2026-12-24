create type public.collab_review_status as enum (
  'SUBMITTED_HIDDEN','PUBLISHED','FROZEN_BY_DISPUTE','HIDDEN_BY_MODERATION'
);

alter table public.collaboration_sessions add column completed_at timestamptz;

-- Restore historical completion times from the M6-11 command audit.
update public.collaboration_sessions s
set completed_at = coalesce((
  select min(e.created_at) from public.audit_events e
  where e.action_code = 'collaboration.completeSession'
    and e.target_type = 'collaboration_session' and e.target_id = s.id
), greatest(s.ends_at, s.created_at))
where s.session_status = 'SESSION_COMPLETED';

create function private.record_collaboration_session_completion()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.session_status = 'SESSION_COMPLETED' and new.completed_at is null then
    new.completed_at := clock_timestamp();
  end if;
  return new;
end;
$$;
revoke all on function private.record_collaboration_session_completion()
from public,anon,authenticated,service_role,edge_command;
create trigger collaboration_session_completion_time
before insert or update of session_status on public.collaboration_sessions
for each row execute function private.record_collaboration_session_completion();

create table private.collaboration_review_gates (
  agreement_id uuid primary key references public.collaboration_agreements(id),
  eligible_at timestamptz not null,
  blind_until timestamptz not null check (blind_until >= eligible_at)
);
alter table private.collaboration_review_gates enable row level security;
revoke all on private.collaboration_review_gates from public,anon,authenticated,service_role,edge_command;

create table public.collaboration_reviews (
  id uuid primary key default gen_random_uuid(),
  agreement_id uuid not null references public.collaboration_agreements(id),
  from_party text not null check (from_party in ('BRAND','MODEL')),
  from_user_id uuid not null references auth.users(id),
  to_party text not null check (to_party in ('BRAND','MODEL') and to_party <> from_party),
  rating smallint not null check (rating between 1 and 5),
  body text check (char_length(body) <= 1000),
  status public.collab_review_status not null default 'SUBMITTED_HIDDEN',
  eligible_at timestamptz not null,
  submitted_at timestamptz not null default clock_timestamp(),
  published_at timestamptz,
  unique (agreement_id,from_party),
  check (status <> 'PUBLISHED' or published_at is not null)
);
alter table public.collaboration_reviews enable row level security;
revoke all on public.collaboration_reviews from public,anon,authenticated,service_role,edge_command;

create index agreement_disputes_active_review_idx on public.agreement_disputes(agreement_id,created_at)
where affects_reviews and dispute_status in ('OPEN','UNDER_REVIEW');
create index collaboration_reviews_status_deadline_idx on public.collaboration_reviews(agreement_id)
where status in ('SUBMITTED_HIDDEN','FROZEN_BY_DISPUTE');

create function command._collaboration_review_window(p_agreement uuid,p_now timestamptz)
returns table(gate_status text,eligible_at timestamptz,blind_until timestamptz)
language plpgsql stable set search_path = '' as $$
declare
  a record;
  gate private.collaboration_review_gates%rowtype;
  candidate timestamptz;
  terminal_at timestamptz;
  blocked_until timestamptz;
  frozen boolean;
  blocks_candidate boolean;
begin
  select agreement.agreement_status,agreement.confirmed_at,s.session_status,s.completed_at,s.ends_at,
    f.fulfillment_status into a
  from public.collaboration_agreements agreement
  join public.collaboration_sessions s on s.id = agreement.session_id
  left join public.agreement_fulfillments f on f.agreement_id = agreement.id
  where agreement.id = p_agreement;
  if not found or a.agreement_status not in ('CONFIRMED','DISPUTED')
    or a.confirmed_at is null or a.session_status = 'CANCELLED' then
    gate_status := 'INELIGIBLE';
    return next;
    return;
  end if;
  select exists (
    select 1 from public.agreement_disputes d where d.agreement_id = p_agreement
      and d.affects_reviews and d.created_at <= p_now
      and (d.dispute_status in ('OPEN','UNDER_REVIEW') or d.resolved_at > p_now)
  ) into frozen;
  gate_status := case when frozen then 'FROZEN_BY_DISPUTE' else 'WAITING' end;
  if a.session_status <> 'SESSION_COMPLETED' or a.completed_at is null or a.completed_at > p_now then
    return next;
    return;
  end if;
  if a.confirmed_at > a.completed_at then
    gate_status := 'INELIGIBLE';
    return next;
    return;
  end if;

  select g.* into gate from private.collaboration_review_gates g where g.agreement_id = p_agreement;
  if found and gate.eligible_at <= p_now then
    eligible_at := gate.eligible_at;
    blind_until := gate.blind_until;
  else
    select min(e.created_at) into terminal_at from public.fulfillment_events e
    where e.agreement_id = p_agreement and e.event_type in ('FULFILLED','CLOSED_BY_RESOLUTION');
    if terminal_at is null and a.fulfillment_status in ('FULFILLED','CLOSED_BY_RESOLUTION') then
      terminal_at := p_now;
    end if;
    candidate := greatest(a.completed_at,least(terminal_at,
      a.ends_at + make_interval(days => command._brand_trust_config('collab_review_max_wait_days',14,0))));
    -- On historical data or a delayed sweep, move the opening past any
    -- affecting disputes that covered the original eligibility instant.
    while candidate <= p_now loop
      select max(d.resolved_at),coalesce(bool_or(d.dispute_status in ('OPEN','UNDER_REVIEW')
        or d.resolved_at is null),false) into blocked_until,blocks_candidate
      from public.agreement_disputes d where d.agreement_id = p_agreement
        and d.affects_reviews and d.created_at <= candidate
        and (d.dispute_status in ('OPEN','UNDER_REVIEW') or d.resolved_at > candidate or d.resolved_at is null);
      exit when blocks_candidate or blocked_until is null;
      candidate := blocked_until;
    end loop;
    if candidate <= p_now and not coalesce(blocks_candidate,false) then
      eligible_at := candidate;
      blind_until := candidate + make_interval(days => command._brand_trust_config('collab_review_blind_days',7,0));
    end if;
  end if;
  if eligible_at is not null and not frozen then gate_status := 'ELIGIBLE'; end if;
  return next;
end;
$$;

create function command._recompute_collab_review_gate(p_agreement uuid,p_now timestamptz)
returns text language plpgsql set search_path = '' as $$
declare
  gate record;
  can_publish boolean;
  first_publications integer;
begin
  perform 1 from public.collaboration_agreements where id = p_agreement for update;
  select * into gate from command._collaboration_review_window(p_agreement,p_now);
  if gate.eligible_at is not null then
    insert into private.collaboration_review_gates(agreement_id,eligible_at,blind_until)
    values (p_agreement,gate.eligible_at,gate.blind_until) on conflict do nothing;
  end if;

  if gate.gate_status = 'FROZEN_BY_DISPUTE' then
    update public.collaboration_reviews set status = 'FROZEN_BY_DISPUTE'
    where agreement_id = p_agreement and status in ('SUBMITTED_HIDDEN','PUBLISHED');
  elsif gate.gate_status = 'ELIGIBLE' then
    select p_now >= gate.blind_until or count(*) = 2 into can_publish
    from public.collaboration_reviews where agreement_id = p_agreement and status <> 'HIDDEN_BY_MODERATION';
    if can_publish then
      select count(*) into first_publications from public.collaboration_reviews
      where agreement_id = p_agreement and published_at is null and status in ('SUBMITTED_HIDDEN','FROZEN_BY_DISPUTE');
    end if;
    update public.collaboration_reviews
    set status = case when can_publish or published_at is not null then 'PUBLISHED'::public.collab_review_status
      else 'SUBMITTED_HIDDEN'::public.collab_review_status end,
      published_at = case when can_publish then coalesce(published_at,p_now) else published_at end
    where agreement_id = p_agreement and status in ('SUBMITTED_HIDDEN','FROZEN_BY_DISPUTE')
      and (can_publish or status = 'FROZEN_BY_DISPUTE');
    if first_publications > 0 then
      perform command._outbox('collaboration.reviews_published','collaboration_agreement',p_agreement,
        jsonb_build_object('published_count',first_publications));
    end if;
  end if;
  return gate.gate_status;
end;
$$;

create function command.review_submit_collaboration(req jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'review.submitCollaboration';
  r record;
  p jsonb := req->'payload';
  stars numeric;
  a public.collaboration_agreements%rowtype;
  s public.collaboration_sessions%rowtype;
  party text;
  review public.collaboration_reviews%rowtype;
  gate private.collaboration_review_gates%rowtype;
  checked_at timestamptz;
  eligibility text;
  audit_id uuid;
  receipt jsonb;
begin
  select * into r from command._collaboration_lifecycle_request(
    jsonb_set(req,'{payload}','{}',false),scope,array[]::text[],true
  );
  if jsonb_typeof(p) is distinct from 'object' or p - array['rating','comment'] <> '{}'::jsonb
    or jsonb_typeof(p->'rating') is distinct from 'number'
    or (p ? 'comment' and (jsonb_typeof(p->'comment') <> 'string' or char_length(p->>'comment') > 1000)) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_COLLABORATION_REVIEW');
  end if;
  stars := (p->>'rating')::numeric;
  if stars not between 1 and 5 or stars <> trunc(stars) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_COLLABORATION_REVIEW');
  end if;
  perform 1 from public.profiles where user_id = r.actor for no key update;
  perform command._assert_active_actor(r.actor);
  perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
  select * into a from public.collaboration_agreements where id = r.target_id;
  if not found then perform public.raise_command_error('NOT_FOUND','AGREEMENT_NOT_FOUND'); end if;
  -- The same order used by M6-11 and M6-13 covers completion, disputes and both reviewers.
  perform 1 from public.castings where id = a.casting_id for update;
  select * into strict s from public.collaboration_sessions where id = a.session_id for update;
  select * into strict a from public.collaboration_agreements where id = r.target_id for update;
  party := command._collaboration_obligation_party(r.actor,a,s.branch_id,'COLLAB_CASTING_WRITE');
  if party is null then perform public.raise_command_error('FORBIDDEN_SCOPE','COLLABORATION_REVIEW_PARTY_REQUIRED'); end if;
  receipt := command._idempotency_begin(r.actor,scope,r.replay_key,
    encode(sha256(convert_to(jsonb_build_array(a.id,r.expected_version,p)::text,'UTF8')),'hex'));
  if receipt is not null then return receipt; end if;
  if a.version <> r.expected_version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  checked_at := clock_timestamp();
  eligibility := command._recompute_collab_review_gate(a.id,checked_at);
  select * into gate from private.collaboration_review_gates where agreement_id = a.id;
  if eligibility in ('INELIGIBLE','WAITING') or gate.eligible_at is null then
    perform public.raise_command_error('ILLEGAL_TRANSITION',case when eligibility = 'FROZEN_BY_DISPUTE'
      then 'COLLABORATION_REVIEW_FROZEN' else 'COLLABORATION_REVIEW_NOT_ELIGIBLE' end);
  end if;
  insert into public.collaboration_reviews(agreement_id,from_party,from_user_id,to_party,rating,body,
    eligible_at,submitted_at)
  values (a.id,party,r.actor,case party when 'MODEL' then 'BRAND' else 'MODEL' end,stars::smallint,
    nullif(btrim(p->>'comment'),''),gate.eligible_at,checked_at)
  on conflict (agreement_id,from_party) do nothing returning * into review;
  if not found then perform public.raise_command_error('ILLEGAL_TRANSITION','COLLABORATION_REVIEW_ALREADY_SUBMITTED'); end if;
  -- Review writes are independent of the agreement version. A version change
  -- on the first submission would expose that submission to the counterparty.
  perform command._recompute_collab_review_gate(a.id,checked_at);
  select * into strict review from public.collaboration_reviews where id = review.id;
  audit_id := command._audit(r.request_id,r.actor,'USER',scope,'collaboration_review',review.id,
    null,null,null,jsonb_build_object('from_party',party,'agreement_id',a.id));
  receipt := jsonb_build_object('request_id',r.request_id,'entity_id',a.id,'version',a.version,
    'state',case when review.status = 'PUBLISHED' then 'PUBLISHED' else 'SUBMITTED_HIDDEN' end,
    'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(r.actor,scope,r.replay_key,receipt);
  return receipt;
end;
$$;

create function command._sweep_collab_reviews(p_now timestamptz)
returns jsonb language plpgsql set search_path = '' as $$
declare
  item record;
  publication_count integer := 0;
  before_count integer;
  after_count integer;
  escalated integer;
  max_wait interval := make_interval(days => command._brand_trust_config('collab_review_max_wait_days',14,0));
  escalation_wait interval := make_interval(days => command._brand_trust_config('collab_dispute_escalation_days',30,0));
begin
  -- This worker only locks agreements. It never acquires the upstream session
  -- lock held by user commands, and skips agreements being updated by them.
  for item in
    select a.id from public.collaboration_agreements a
    join public.collaboration_sessions s on s.id = a.session_id
    left join private.collaboration_review_gates g on g.agreement_id = a.id
    left join public.agreement_fulfillments f on f.agreement_id = a.id
    where a.agreement_status in ('CONFIRMED','DISPUTED')
      and s.session_status = 'SESSION_COMPLETED' and a.confirmed_at <= s.completed_at and s.completed_at <= p_now
      and ((g.agreement_id is null and (s.ends_at + max_wait <= p_now
          or f.fulfillment_status in ('FULFILLED','CLOSED_BY_RESOLUTION')))
        or exists (select 1 from public.collaboration_reviews r where r.agreement_id = a.id
          and (r.status = 'FROZEN_BY_DISPUTE' or (r.status = 'SUBMITTED_HIDDEN' and g.blind_until <= p_now))))
      and not exists (select 1 from public.agreement_disputes d where d.agreement_id = a.id
        and d.affects_reviews and d.dispute_status in ('OPEN','UNDER_REVIEW'))
    order by s.ends_at,a.id for update of a skip locked limit 100
  loop
    select count(*) into before_count from public.collaboration_reviews r
    where r.agreement_id = item.id and r.published_at is not null;
    perform command._recompute_collab_review_gate(item.id,p_now);
    select count(*) into after_count from public.collaboration_reviews r
    where r.agreement_id = item.id and r.published_at is not null;
    publication_count := publication_count + after_count - before_count;
  end loop;

  insert into public.moderation_cases(case_code,category,severity,target_type,target_id)
  select 'COLLAB-REVIEW-' || d.id,'REPORT','HIGH','AGREEMENT',d.agreement_id
  from public.agreement_disputes d
  where d.affects_reviews and d.dispute_status in ('OPEN','UNDER_REVIEW')
    and d.created_at + escalation_wait <= p_now
    and not exists (select 1 from public.moderation_cases c where c.case_code = 'COLLAB-REVIEW-' || d.id)
  order by d.created_at,d.id for update of d skip locked limit 100
  on conflict (case_code) do nothing;
  get diagnostics escalated = row_count;
  return jsonb_build_object('collab_reviews_published',publication_count,'collab_disputes_escalated',escalated);
end;
$$;

revoke all on function command._collaboration_review_window(uuid,timestamptz),
  command._recompute_collab_review_gate(uuid,timestamptz),command._sweep_collab_reviews(timestamptz),
  command.review_submit_collaboration(jsonb)
from public,anon,authenticated,service_role,edge_command,edge_verification;
grant execute on function command.review_submit_collaboration(jsonb) to edge_command;

create view private.v_published_collaboration_reviews with (security_invoker = true) as
select r.id,r.agreement_id,a.brand_id,a.model_user_id,r.to_party,
  case when r.to_party = 'MODEL' then a.model_user_id else a.brand_id end as subject_id,
  r.rating,r.body,r.published_at
from public.collaboration_reviews r
join public.collaboration_agreements a on a.id = r.agreement_id
where r.status = 'PUBLISHED' and a.agreement_status in ('CONFIRMED','DISPUTED')
  and not exists (select 1 from public.agreement_disputes d where d.agreement_id = a.id
    and d.affects_reviews and d.dispute_status in ('OPEN','UNDER_REVIEW'));
revoke all on private.v_published_collaboration_reviews from public,anon,authenticated,service_role,edge_command;

create function authz._collaboration_review_gates()
returns table(agreement_id uuid,gate_status text,eligible_at timestamptz,blind_until timestamptz)
language sql stable security definer set search_path = '' as $$
  select a.id,g.gate_status,g.eligible_at,g.blind_until
  from public.collaboration_agreements a
  cross join lateral command._collaboration_review_window(a.id,statement_timestamp()) g
  where authz._agreement_reader(a.id);
$$;

create function authz._collaboration_reviews()
returns table(id uuid,agreement_id uuid,from_party text,to_party text,rating smallint,body text,
  status public.collab_review_status,submitted_at timestamptz,published_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select r.id,r.agreement_id,r.from_party,r.to_party,r.rating,r.body,r.status,r.submitted_at,r.published_at
  from public.collaboration_reviews r
  where ((r.from_user_id = (select auth.uid()) or exists (
        select 1 from private.v_published_collaboration_reviews p where p.id = r.id))
      and authz._agreement_reader(r.agreement_id))
    or (select authz.auth_admin_can('MODERATION_DECIDE'));
$$;

create function authz._collaboration_profile_audience()
returns boolean language sql stable set search_path = '' as $$
  select coalesce((select authz.auth_is_active()),false) and (
    exists (select 1 from public.model_profiles m where m.user_id = (select auth.uid())
      and m.status = 'ACTIVE' and m.eligibility_state = 'ELIGIBLE')
    or exists (select 1 from public.brand_memberships m where m.user_id = (select auth.uid())
      and m.status = 'ACTIVE' and command._directory_brand_error(m.user_id,m.brand_id) is null)
  );
$$;

create function authz._collaboration_profile_reviews()
returns table(id uuid,subject_id uuid,to_party text,rating smallint,body text,published_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select p.id,p.subject_id,p.to_party,p.rating,p.body,p.published_at
  from private.v_published_collaboration_reviews p
  where (select authz._collaboration_profile_audience())
    and not command._directory_blocked((select auth.uid()),p.brand_id,p.model_user_id);
$$;

create function authz._collaboration_ratings()
returns table(subject_id uuid,to_party text,average numeric,sample_size bigint)
language sql stable security definer set search_path = '' as $$
  select p.subject_id,p.to_party,
    case when count(*) >= command._brand_trust_config('review_min_sample_for_average',3,1)
      then round(avg(p.rating),2) end,count(*)
  from authz._collaboration_profile_reviews() p group by p.subject_id,p.to_party;
$$;

create view public.v_collaboration_review_gates with (security_invoker = true) as select * from authz._collaboration_review_gates();
create view public.v_collaboration_reviews with (security_invoker = true) as select * from authz._collaboration_reviews();
create view public.v_collaboration_profile_reviews with (security_invoker = true) as select * from authz._collaboration_profile_reviews();
create view public.v_collaboration_ratings with (security_invoker = true) as select * from authz._collaboration_ratings();
revoke all on public.v_collaboration_review_gates,public.v_collaboration_reviews,
  public.v_collaboration_profile_reviews,public.v_collaboration_ratings
from public,anon,authenticated,service_role,edge_command;
grant select on public.v_collaboration_review_gates,public.v_collaboration_reviews,
  public.v_collaboration_profile_reviews,public.v_collaboration_ratings to authenticated;
revoke all on function authz._collaboration_review_gates(),authz._collaboration_reviews(),
  authz._collaboration_profile_audience(),authz._collaboration_profile_reviews(),authz._collaboration_ratings()
from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._collaboration_review_gates(),authz._collaboration_reviews(),
  authz._collaboration_profile_reviews(),authz._collaboration_ratings() to authenticated;

create or replace function command._directory_collaboration_rating(p_model uuid)
returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'average',case when count(*) >= command._brand_trust_config('review_min_sample_for_average',3,1)
      then round(avg(p.rating),2) end,
    'sample_size',count(*))
  from private.v_published_collaboration_reviews p
  where p.model_user_id = p_model and p.to_party = 'MODEL';
$$;

-- M6-11 completion and M6-13 obligations share this transaction boundary.
create or replace function command._recompute_fulfillment(
  p_agreement uuid, p_session public.session_status, p_actor uuid, p_closed_dispute boolean default false
) returns public.fulfillment_status language plpgsql set search_path = '' as $$
declare
  before_state public.fulfillment_status;
  next_state public.fulfillment_status;
begin
  select f.fulfillment_status into before_state
  from public.agreement_fulfillments f where f.agreement_id = p_agreement for update;
  if not found then
    perform command._recompute_collab_review_gate(p_agreement,clock_timestamp());
    return null;
  end if;
  next_state := before_state;
  if exists (select 1 from public.agreement_disputes d where d.agreement_id = p_agreement
    and d.dispute_status in ('OPEN','UNDER_REVIEW')) then
    next_state := 'DISPUTED';
  elsif p_closed_dispute then
    next_state := 'CLOSED_BY_RESOLUTION';
  elsif p_session = 'SESSION_COMPLETED' and before_state in ('OPEN','DELIVERY_PENDING') then
    if exists (select 1 from public.collaboration_deliverables d where d.agreement_id = p_agreement
      and d.deliverable_status not in ('RECEIVED','WAIVED')) then
      next_state := 'DELIVERY_PENDING';
    elsif exists (select 1 from public.agreement_payment_summaries p where p.agreement_id = p_agreement
      and p.payment_status in ('RECEIVED_CONFIRMED','NOT_APPLICABLE')) then
      next_state := 'FULFILLED';
    end if;
  end if;
  if next_state <> before_state then
    update public.agreement_fulfillments
    set fulfillment_status = next_state, version = version + 1 where agreement_id = p_agreement;
    insert into public.fulfillment_events(agreement_id,event_type,actor_user_id)
    values (p_agreement,next_state::text,p_actor);
  end if;
  perform command._recompute_collab_review_gate(p_agreement,clock_timestamp());
  return next_state;
end;
$$;

create or replace function command.sweep_expirations() returns jsonb language plpgsql security definer set search_path='' as $$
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
 return jsonb_build_object('requests_expired',requests,'holds_expired',holds,'reviews_eligible',reviews,'grant_reminders',reminders,'rate_buckets_pruned',buckets,'idempotency_pruned',idempotencies)
   || command._sweep_collab_reviews(checked_at);
end $$;
