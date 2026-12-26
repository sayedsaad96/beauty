-- P1-01, P1-02, P1-03: Content & Media P1 backends (all flag-gated OFF).
-- No Commerce entities. Billing-gated flags (PAID_SUBSCRIPTIONS, MARKETPLACE_COMMISSION) remain untouched.

-- Seed all P1 feature flags (default OFF) across dev/staging/prod.
insert into public.feature_flags (key, environment, enabled, stage, client_visible)
select f.key, e.env, false, 'P1', f.client_visible
from (values
  ('editorial_collections_rail', true),
  ('PORTFOLIO_VIDEO', true),
  ('cms_scheduling', false),
  ('featured_placement', true),
  ('promoted_casting', true),
  ('loyalty_offers', true),
  ('follow_and_digest', true),
  ('marketing_campaigns', false),
  ('verified_referral_program', true),
  ('advanced_analytics', false),
  ('p1_admin_roles_sso', false),
  ('crm_bulk_import', true)
) as f(key, client_visible)
cross join (values ('dev'), ('staging'), ('prod')) as e(env)
on conflict (key, environment) do nothing;

-- ============================================================================
-- P1-01: Editorial Collections rail (FR-D11, AT-04 P1 part)
-- Returns only licensed, published, visible items when flag is ON. Zero UGC.
-- ============================================================================
create function authz._p1_editorial_collections()
returns table (
  collection_id uuid,
  title text,
  subtitle text,
  placement text,
  display_rank integer,
  item_id uuid,
  item_type text,
  portfolio_license_id uuid
)
language sql stable security definer set search_path = '' as $$
  select
    c.id as collection_id,
    c.title,
    c.subtitle,
    c.placement,
    c.sort as display_rank,
    i.item_id,
    i.item_type,
    i.portfolio_license_id
  from public.editorial_collections c
  join public.editorial_items i on i.collection_id = c.id
  where command._flag_enabled('editorial_collections_rail')
    and c.status = 'PUBLISHED'
    and c.rights_verified = true
    and c.visible = true
    and i.portfolio_license_id is not null
  order by c.sort asc, i.sort asc;
$$;

revoke all on function authz._p1_editorial_collections()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._p1_editorial_collections() to anon, authenticated;

create or replace view public.v_p1_editorial_collections
with (security_invoker = true, security_barrier = true) as
  select * from authz._p1_editorial_collections();

revoke all on public.v_p1_editorial_collections
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant select on public.v_p1_editorial_collections to anon, authenticated;

-- ============================================================================
-- P1-02: Portfolio short video server-side validator (FR-B09, FR-B14, AT-07)
-- Rejects all video requests while PORTFOLIO_VIDEO flag is OFF.
-- ============================================================================
create function command.p1_validate_portfolio_video(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'portfolio.validateVideo';
  actor uuid := command._require_authenticated_actor(scope);
  p jsonb := req->'payload';
  req_id uuid := (req->>'request_id')::uuid;
  duration_sec integer;
  size_bytes bigint;
  mime text := btrim(coalesce(p->>'mime_type', ''));
  poster_id uuid;
begin
  if not command._flag_enabled('PORTFOLIO_VIDEO') then
    perform public.raise_command_error('FEATURE_DISABLED', 'PORTFOLIO_VIDEO_DISABLED');
  end if;

  if jsonb_typeof(req) is distinct from 'object'
    or jsonb_typeof(p) is distinct from 'object'
    or jsonb_typeof(p->'duration_seconds') is distinct from 'number'
    or jsonb_typeof(p->'size_bytes') is distinct from 'number'
    or jsonb_typeof(p->'poster_media_id') is distinct from 'string' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_VIDEO_METADATA');
  end if;

  duration_sec := (p->>'duration_seconds')::integer;
  size_bytes := (p->>'size_bytes')::bigint;
  poster_id := (p->>'poster_media_id')::uuid;

  if duration_sec < 1 or duration_sec > 30 then
    perform public.raise_command_error('VALIDATION_ERROR', 'VIDEO_DURATION_OUT_OF_RANGE');
  end if;

  if size_bytes < 1 or size_bytes > 26214400 then
    perform public.raise_command_error('VALIDATION_ERROR', 'VIDEO_SIZE_LIMIT_EXCEEDED');
  end if;

  if mime not in ('video/mp4', 'video/webm') then
    perform public.raise_command_error('VALIDATION_ERROR', 'UNSUPPORTED_VIDEO_MIME');
  end if;

  if not exists (select 1 from public.media_assets m where m.id = poster_id) then
    perform public.raise_command_error('VALIDATION_ERROR', 'POSTER_MEDIA_REQUIRED');
  end if;

  return jsonb_build_object(
    'request_id', req_id,
    'entity_id', poster_id,
    'state', 'VALIDATED',
    'version', 1,
    'next_action', 'no_cellular_autoplay',
    'audit_event_id', command._audit(
      req_id, actor, 'USER', scope, 'media_asset', poster_id,
      null, null, null,
      jsonb_build_object('duration_seconds', duration_sec, 'size_bytes', size_bytes, 'mime_type', mime)
    )
  );
end;
$$;

revoke all on function command.p1_validate_portfolio_video(jsonb)
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function command.p1_validate_portfolio_video(jsonb) to edge_command;

-- ============================================================================
-- P1-03: CMS scheduling & multi-editor review (FR-A13 P1 part, AT-58 P1 part)
-- ============================================================================
create table public.cms_schedule_reviews (
  id uuid primary key default gen_random_uuid(),
  collection_id uuid not null references public.editorial_collections(id) on delete cascade,
  review_state text not null check (review_state in ('IN_REVIEW', 'SCHEDULED', 'PUBLISHED', 'REJECTED')),
  scheduled_publish_at timestamptz,
  submitted_by uuid not null references public.profiles(user_id),
  approved_by uuid references public.profiles(user_id),
  reason_text text not null check (btrim(reason_text) <> '' and char_length(reason_text) <= 500),
  created_at timestamptz not null default clock_timestamp(),
  check (approved_by is null or approved_by <> submitted_by),
  check (review_state <> 'SCHEDULED' or (scheduled_publish_at is not null and approved_by is not null))
);

create index cms_schedule_reviews_collection_idx on public.cms_schedule_reviews(collection_id);
create index cms_schedule_reviews_due_idx on public.cms_schedule_reviews(scheduled_publish_at)
  where review_state = 'SCHEDULED';

alter table public.cms_schedule_reviews enable row level security;
revoke all on public.cms_schedule_reviews
  from public, anon, authenticated, service_role, edge_command, edge_verification;

create function command.admin_cms_submit_review(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.cmsSubmitReview';
  actor uuid := command._require_admin(scope, 'CMS_PUBLISH', true);
  p jsonb := req->'payload';
  req_id uuid := (req->>'request_id')::uuid;
  idem uuid := (req->>'idempotency_key')::uuid;
  col_id uuid := (req->>'aggregate_id')::uuid;
  sched_at timestamptz := (p->>'scheduled_publish_at')::timestamptz;
  reason text := btrim(coalesce(p->>'reason_text', ''));
  review_id uuid;
  audit_id uuid;
  replay jsonb;
begin
  if not command._flag_enabled('cms_scheduling') then
    perform public.raise_command_error('FEATURE_DISABLED', 'CMS_SCHEDULING_DISABLED');
  end if;
  if col_id is null or reason = '' or not exists (
    select 1 from public.editorial_collections where id = col_id
  ) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_CMS_REVIEW');
  end if;

  replay := command._idempotency_begin(actor, scope, idem,
    encode(sha256(convert_to(p::text, 'UTF8')), 'hex'));
  if replay is not null then return replay; end if;

  insert into public.cms_schedule_reviews(collection_id, review_state, scheduled_publish_at, submitted_by, reason_text)
  values (col_id, 'IN_REVIEW', sched_at, actor, reason)
  returning id into review_id;

  audit_id := command._audit(
    req_id, actor, 'ADMIN', scope, 'cms_schedule_review', review_id,
    null, reason, null,
    jsonb_build_object('collection_id', col_id, 'review_state', 'IN_REVIEW', 'scheduled_publish_at', sched_at)
  );

  replay := jsonb_build_object(
    'request_id', req_id,
    'entity_id', review_id,
    'state', 'IN_REVIEW',
    'version', 1,
    'next_action', 'second_editor_approval',
    'audit_event_id', audit_id
  );
  perform command._idempotency_end(actor, scope, idem, replay);
  return replay;
end;
$$;

create function command.admin_cms_approve_schedule(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.cmsApproveSchedule';
  actor uuid := command._require_admin(scope, 'CMS_PUBLISH', true);
  p jsonb := req->'payload';
  req_id uuid := (req->>'request_id')::uuid;
  idem uuid := (req->>'idempotency_key')::uuid;
  review_id uuid := (req->>'aggregate_id')::uuid;
  reason text := btrim(coalesce(p->>'reason_text', ''));
  rev public.cms_schedule_reviews;
  audit_id uuid;
  replay jsonb;
begin
  if not command._flag_enabled('cms_scheduling') then
    perform public.raise_command_error('FEATURE_DISABLED', 'CMS_SCHEDULING_DISABLED');
  end if;
  if review_id is null or reason = '' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_CMS_APPROVAL');
  end if;

  replay := command._idempotency_begin(actor, scope, idem,
    encode(sha256(convert_to(p::text, 'UTF8')), 'hex'));
  if replay is not null then return replay; end if;

  select * into rev from public.cms_schedule_reviews where id = review_id for update;
  if not found or rev.review_state <> 'IN_REVIEW' then
    perform public.raise_command_error('ILLEGAL_TRANSITION', 'CMS_REVIEW_NOT_PENDING');
  end if;
  if rev.submitted_by = actor then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'SELF_APPROVAL_NOT_ALLOWED');
  end if;
  if rev.scheduled_publish_at is null then
    perform public.raise_command_error('VALIDATION_ERROR', 'SCHEDULE_TIME_REQUIRED');
  end if;

  update public.cms_schedule_reviews
  set review_state = 'SCHEDULED',
      approved_by = actor,
      reason_text = reason
  where id = review_id;

  audit_id := command._audit(
    req_id, actor, 'ADMIN', scope, 'cms_schedule_review', review_id,
    null, reason,
    jsonb_build_object('review_state', 'IN_REVIEW'),
    jsonb_build_object('review_state', 'SCHEDULED', 'approved_by', actor)
  );

  replay := jsonb_build_object(
    'request_id', req_id,
    'entity_id', review_id,
    'state', 'SCHEDULED',
    'version', 1,
    'next_action', null,
    'audit_event_id', audit_id
  );
  perform command._idempotency_end(actor, scope, idem, replay);
  return replay;
end;
$$;

create function command.publish_due_scheduled_cms()
returns integer
language plpgsql security definer set search_path = '' as $$
declare
  affected integer := 0;
  rev record;
begin
  perform command._require_dispatch_job();
  if not command._flag_enabled('cms_scheduling') then
    return 0;
  end if;

  for rev in
    select id, collection_id
    from public.cms_schedule_reviews
    where review_state = 'SCHEDULED'
      and scheduled_publish_at <= clock_timestamp()
    for update skip locked
  loop
    update public.editorial_collections
    set status = 'PUBLISHED',
        visible = true,
        published_at = coalesce(published_at, clock_timestamp())
    where id = rev.collection_id
      and rights_verified = true;

    update public.cms_schedule_reviews
    set review_state = 'PUBLISHED'
    where id = rev.id;

    affected := affected + 1;
  end loop;
  return affected;
end;
$$;

revoke all on function command.admin_cms_submit_review(jsonb),
  command.admin_cms_approve_schedule(jsonb),
  command.publish_due_scheduled_cms()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function command.admin_cms_submit_review(jsonb),
  command.admin_cms_approve_schedule(jsonb),
  command.publish_due_scheduled_cms()
  to edge_command;
