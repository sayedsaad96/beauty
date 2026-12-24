-- M6-05 schema. Writes and reads are exposed only through authorized functions.
create type public.casting_status as enum ('DRAFT','PUBLISHED','CLOSED','CANCELLED');
create type public.application_status as enum ('SUBMITTED','SHORTLISTED','OFFERED','COUNTER_PROPOSED','DECLINED','WITHDRAWN','EXPIRED','ACCEPTED');
create type public.session_status as enum ('SCHEDULED','SESSION_COMPLETED','CANCELLED');
create type public.compensation_type as enum ('PAID','TFP','NEGOTIABLE');
create type public.casting_visibility as enum ('PUBLIC_PROFESSIONAL','INVITE_ONLY');
create type public.venue_type as enum ('STUDIO','SALON_PREMISES','PROFESSIONAL_VENUE');
create type public.application_origin as enum ('APPLIED','INVITED');

create table public.castings (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid not null references public.brands(id),
  branch_id uuid,
  created_by uuid not null references auth.users(id),
  title text not null check (btrim(title) <> ''),
  description text not null,
  work_type text not null check (btrim(work_type) <> ''),
  venue_type public.venue_type not null,
  venue_name text not null check (btrim(venue_name) <> ''),
  venue_address_text text not null check (btrim(venue_address_text) <> ''),
  area_id uuid not null references public.areas(id),
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at > starts_at),
  model_slots integer not null check (model_slots >= 1),
  compensation_type public.compensation_type not null,
  compensation_summary text not null,
  visibility public.casting_visibility not null,
  casting_status public.casting_status not null default 'DRAFT',
  revision integer not null default 1 check (revision > 0),
  review_required boolean not null default false,
  resource_requirements jsonb not null default '[]'::jsonb check (jsonb_typeof(resource_requirements) = 'array'),
  published_at timestamptz,
  closed_at timestamptz,
  version integer not null default 1 check (version > 0),
  created_at timestamptz not null default now(),
  unique (id, brand_id),
  unique (id, brand_id, branch_id),
  foreign key (brand_id, branch_id) references public.branches(brand_id, id)
);
create index castings_brand_created_idx on public.castings(brand_id, created_at desc);
create index castings_published_area_start_idx on public.castings(area_id, starts_at) where casting_status = 'PUBLISHED';

create table public.casting_applications (
  id uuid primary key default gen_random_uuid(),
  casting_id uuid not null references public.castings(id),
  model_user_id uuid not null references public.model_profiles(user_id),
  origin public.application_origin not null,
  application_status public.application_status not null default 'SUBMITTED',
  note text check (char_length(note) <= 300),
  version integer not null default 1 check (version > 0),
  created_at timestamptz not null default now(),
  unique (casting_id, model_user_id)
);
create index casting_applications_model_idx on public.casting_applications(model_user_id, created_at desc);

create table public.collaboration_sessions (
  id uuid primary key default gen_random_uuid(),
  casting_id uuid not null unique,
  brand_id uuid not null references public.brands(id),
  branch_id uuid,
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at > starts_at),
  session_status public.session_status not null default 'SCHEDULED',
  version integer not null default 1 check (version > 0),
  created_at timestamptz not null default now(),
  unique (id, brand_id),
  unique (id, brand_id, branch_id),
  foreign key (casting_id, brand_id, branch_id) references public.castings(id, brand_id, branch_id),
  foreign key (casting_id, brand_id) references public.castings(id, brand_id),
  foreign key (brand_id, branch_id) references public.branches(brand_id, id)
);
create index collaboration_sessions_brand_start_idx on public.collaboration_sessions(brand_id, starts_at);

create table public.session_resource_requirements (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null,
  brand_id uuid not null,
  branch_id uuid not null,
  resource_id uuid not null,
  units integer not null check (units >= 1),
  created_at timestamptz not null default now(),
  unique (session_id, resource_id),
  foreign key (session_id, brand_id, branch_id) references public.collaboration_sessions(id, brand_id, branch_id),
  foreign key (brand_id, branch_id, resource_id) references public.resources(brand_id, branch_id, id)
);
create index session_resource_requirements_resource_idx on public.session_resource_requirements(resource_id);

-- Bind each review case to the exact submitted revision; approval of an older
-- revision must never authorize a later revision.
create table private.casting_revision_reviews (
  casting_id uuid not null references public.castings(id),
  revision integer not null check (revision > 0),
  case_id uuid not null unique references public.moderation_cases(id),
  decision text not null default 'PENDING' check (decision in ('PENDING','CHANGES_REQUESTED','APPROVED','REJECTED')),
  created_at timestamptz not null default now(),
  primary key (casting_id, revision)
);

alter table public.castings enable row level security;
alter table public.casting_applications enable row level security;
alter table public.collaboration_sessions enable row level security;
alter table public.session_resource_requirements enable row level security;
alter table private.casting_revision_reviews enable row level security;
revoke all on public.castings, public.casting_applications, public.collaboration_sessions,
  public.session_resource_requirements, private.casting_revision_reviews
  from public, anon, authenticated, service_role, edge_command;

create function command._casting_can_write(actor uuid, brand uuid, branch uuid)
returns boolean language sql stable set search_path = ''
as $$
  select exists (
    select 1 from public.brand_memberships m
    where m.brand_id = brand and m.user_id = actor and m.status = 'ACTIVE'
      and (m.member_role = 'OWNER' or exists (
        select 1 from public.branch_permissions p where p.membership_id = m.id
          and p.permission = 'COLLAB_CASTING_WRITE' and (p.branch_id is null or p.branch_id = branch)
      ))
  );
$$;

create function command._casting_access_open(actor uuid, brand uuid)
returns boolean language sql stable set search_path = ''
as $$
  select authz.auth_brand_trusted(brand) and not exists (
    select 1 from public.account_restrictions r
    where ((r.subject_type = 'BRAND' and r.subject_id = brand)
        or (r.subject_type = 'USER' and r.subject_id = actor))
      and r.scope = 'CASTING_PUBLISH' and r.starts_at <= statement_timestamp()
      and (r.ends_at is null or r.ends_at > statement_timestamp())
  );
$$;

create function command._casting_check_resources(c public.castings)
returns void language plpgsql set search_path = ''
as $$
declare item jsonb; seen uuid[] := '{}'; resource_id uuid; units numeric;
begin
  if jsonb_typeof(c.resource_requirements) <> 'array' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CASTING_RESOURCES');
  end if;
  if jsonb_array_length(c.resource_requirements) > 100 then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CASTING_RESOURCES');
  end if;
  for item in select value from jsonb_array_elements(c.resource_requirements) loop
    if jsonb_typeof(item) <> 'object' or item - array['resource_id','units'] <> '{}'::jsonb
      or coalesce(item->>'resource_id','') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
      or jsonb_typeof(item->'units') is distinct from 'number'
      or item->>'units' !~ '^[1-9][0-9]{0,9}$' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_CASTING_RESOURCES');
    end if;
    resource_id := (item->>'resource_id')::uuid;
    units := (item->>'units')::numeric;
    if resource_id = any(seen) or not exists (
      select 1 from public.resources r where r.id = resource_id
        and r.brand_id = c.brand_id and r.branch_id = c.branch_id and r.is_active and r.capacity_units >= units
    ) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_CASTING_RESOURCES'); end if;
    seen := array_append(seen,resource_id);
  end loop;
end;
$$;

create function command._casting_draft_fields(p jsonb)
returns public.castings language plpgsql set search_path = ''
as $$
declare
  data public.castings%rowtype;
  field text;
  required constant text[] := array['brand_id','branch_id','title','description','work_type','venue_type',
    'venue_name','venue_address_text','area_id','starts_at','ends_at','model_slots','compensation_type',
    'compensation_summary','visibility'];
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  timestamp_pattern constant text := '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]{1,6})?(Z|[+-][0-9]{2}:[0-9]{2})$';
begin
  if not(p ?& required) or p - (required || array['resources','draft_only']) <> '{}'::jsonb
    or coalesce(p->>'venue_type','') not in ('STUDIO','SALON_PREMISES','PROFESSIONAL_VENUE')
    or coalesce(p->>'visibility','') not in ('PUBLIC_PROFESSIONAL','INVITE_ONLY')
    or coalesce(p->>'compensation_type','') not in ('PAID','TFP','NEGOTIABLE')
    or jsonb_typeof(p->'model_slots') <> 'number' or p->>'model_slots' !~ '^[1-9][0-9]{0,9}$'
    or (p ? 'draft_only' and jsonb_typeof(p->'draft_only') <> 'boolean')
    or (p ? 'resources' and jsonb_typeof(p->'resources') <> 'array') then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CASTING_DRAFT');
  end if;
  foreach field in array array['brand_id','branch_id','area_id'] loop
    if coalesce(p->>field,'') !~* uuid_pattern then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_CASTING_DRAFT');
    end if;
  end loop;
  foreach field in array array['title','description','work_type','venue_name','venue_address_text','compensation_summary'] loop
    if jsonb_typeof(p->field) <> 'string' or p->>field !~ '[^[:space:]]' or length(p->>field) > 2000 then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_CASTING_DRAFT');
    end if;
  end loop;
  if coalesce(p->>'starts_at','') !~ timestamp_pattern or coalesce(p->>'ends_at','') !~ timestamp_pattern then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CASTING_WINDOW');
  end if;
  begin
    data := jsonb_populate_record(null::public.castings,p - array['resources','draft_only']);
  exception when data_exception then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CASTING_DRAFT');
  end;
  if data.ends_at <= data.starts_at then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CASTING_WINDOW');
  end if;
  data.resource_requirements := coalesce(p->'resources','[]'::jsonb);
  return data;
end;
$$;

create function command._execute_casting(req jsonb, scope text)
returns jsonb language plpgsql set search_path = ''
as $$
declare
  is_admin boolean := scope = 'admin.reviewCasting';
  is_publish boolean := scope = 'casting.publish';
  actor uuid;
  p jsonb := req->'payload';
  draft public.castings%rowtype;
  c public.castings%rowtype;
  target uuid;
  expected numeric;
  rid uuid;
  replay_key uuid;
  review private.casting_revision_reviews%rowtype;
  reason_code text;
  reason_text text;
  action text;
  review_decision text;
  last_state public.casting_status;
  review_state text;
  result jsonb;
  audit_id uuid;
  fields constant text[] := array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'];
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
  if is_admin then actor := command._require_admin(scope,'CASTING_REVIEW',true);
  else actor := command._require_authenticated_actor(scope); end if;
  if jsonb_typeof(req) is distinct from 'object' or not(req ?& fields) or req - fields <> '{}'::jsonb
    or req->>'command' is distinct from scope
    or coalesce(req->>'request_id','') !~* uuid_pattern
    or coalesce(req->>'idempotency_key','') !~* uuid_pattern
    or (req->'aggregate_id' <> 'null'::jsonb and coalesce(req->>'aggregate_id','') !~* uuid_pattern)
    or jsonb_typeof(req->'expected_version') not in ('number','null')
    or jsonb_typeof(p) is distinct from 'object' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE');
  end if;
  target := (req->>'aggregate_id')::uuid;
  expected := (req->>'expected_version')::numeric;
  if (target is null) <> (expected is null) or (target is null and not is_publish)
    or expected not between 1 and 2147483647 or expected <> trunc(expected) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION');
  end if;
  if is_admin then
    action := p->>'decision';
    reason_code := p->>'reason_code';
    reason_text := p->>'reason_text';
    if not(p ?& array['decision','reason_code','reason_text']) or p - array['decision','reason_code','reason_text'] <> '{}'::jsonb
      or coalesce(action,'') not in ('APPROVE','REQUEST_CHANGES','REJECT')
      or jsonb_typeof(p->'reason_code') <> 'string' or reason_code !~ '^[A-Z][A-Z0-9_]{0,63}$'
      or jsonb_typeof(p->'reason_text') <> 'string' or reason_text !~ '[^[:space:]]' or length(reason_text) > 1000 then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_CASTING_REVIEW');
    end if;
  elsif is_publish and (target is null or p <> '{}'::jsonb) then
    draft := command._casting_draft_fields(p);
  elsif p <> '{}'::jsonb then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CASTING_REQUEST');
  end if;

  rid := (req->>'request_id')::uuid;
  replay_key := (req->>'idempotency_key')::uuid;
  result := command._idempotency_begin(actor,scope,replay_key,encode(sha256(convert_to(
    jsonb_build_array(target,expected::integer,p)::text,'UTF8')),'hex'));
  if not is_admin then
    perform 1 from public.profiles where user_id = actor for no key update;
    perform command._assert_active_actor(actor);
  end if;
  -- Match the lock ordering used by brand trust, catalog and membership changes.
  perform pg_catalog.pg_advisory_xact_lock(73024002);
  if target is not null then
    select * into c from public.castings where id = target for update;
    if not found then perform public.raise_command_error('NOT_FOUND','CASTING_NOT_FOUND'); end if;
    last_state := c.casting_status;
  else
    c.brand_id := draft.brand_id;
    c.branch_id := draft.branch_id;
  end if;
  perform 1 from public.brands where id = c.brand_id for update;
  if is_admin then
    if exists (select 1 from public.brand_memberships m
      where m.brand_id = c.brand_id and m.user_id = actor and m.status = 'ACTIVE') then
      perform public.raise_command_error('FORBIDDEN_SCOPE','CASTING_SELF_REVIEW');
    end if;
  else
    if not command._casting_can_write(actor,c.brand_id,c.branch_id)
      or (draft.brand_id is not null and (draft.brand_id <> c.brand_id
         or not command._casting_can_write(actor,draft.brand_id,draft.branch_id))) then
      perform public.raise_command_error('FORBIDDEN_SCOPE','CASTING_PERMISSION_REQUIRED');
    end if;
    if not command._casting_access_open(actor,c.brand_id) then
      perform public.raise_command_error('NOT_TRUSTED','CASTING_TRUST_REQUIRED');
    end if;
  end if;
  if result is not null then return result; end if;
  if target is not null and c.version <> expected then
    perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT');
  end if;

  if draft.brand_id is not null then
    perform command._casting_check_publishable(draft);
    if target is null then
      insert into public.castings(brand_id,branch_id,created_by,title,description,work_type,venue_type,venue_name,
        venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility,resource_requirements)
      values (draft.brand_id,draft.branch_id,actor,draft.title,draft.description,draft.work_type,draft.venue_type,draft.venue_name,
        draft.venue_address_text,draft.area_id,draft.starts_at,draft.ends_at,draft.model_slots,draft.compensation_type,
        draft.compensation_summary,draft.visibility,draft.resource_requirements)
      returning * into c;
    else
      if c.casting_status <> 'DRAFT' then perform public.raise_command_error('ILLEGAL_TRANSITION','CASTING_DRAFT_REQUIRED'); end if;
      update public.moderation_cases m set case_status = 'CLOSED', version = m.version + 1
      from private.casting_revision_reviews r
      where r.casting_id = c.id and r.revision = c.revision and r.case_id = m.id
        and m.case_status not in ('DECIDED','CLOSED');
      update public.castings set branch_id = draft.branch_id,title = draft.title,description = draft.description,
        work_type = draft.work_type,venue_type = draft.venue_type,venue_name = draft.venue_name,
        venue_address_text = draft.venue_address_text,area_id = draft.area_id,starts_at = draft.starts_at,ends_at = draft.ends_at,
        model_slots = draft.model_slots,compensation_type = draft.compensation_type,compensation_summary = draft.compensation_summary,
        visibility = draft.visibility,resource_requirements = draft.resource_requirements,revision = revision + 1,version = version + 1
      where id = c.id returning * into c;
    end if;
    target := c.id;
  end if;

  if is_admin then
    select * into review from private.casting_revision_reviews r where r.casting_id = c.id and r.revision = c.revision for update;
    if c.casting_status <> 'DRAFT' or review.decision is distinct from 'PENDING' then
      perform public.raise_command_error('ILLEGAL_TRANSITION','CASTING_REVIEW_NOT_PENDING');
    end if;
    if action = 'APPROVE' then
      if not command._casting_access_open(c.created_by,c.brand_id) then
        perform public.raise_command_error('NOT_TRUSTED','CASTING_TRUST_REQUIRED');
      end if;
      perform command._casting_check_publishable(c);
      perform command._casting_publish_approved(c);
      review_decision := 'APPROVED';
    else
      review_decision := case when action = 'REQUEST_CHANGES' then 'CHANGES_REQUESTED' else 'REJECTED' end;
      update public.castings set version = version + 1 where id = c.id;
    end if;
    update private.casting_revision_reviews set decision = review_decision
    where casting_id = c.id and revision = c.revision;
    update public.moderation_cases set case_status = case when action = 'REQUEST_CHANGES'
      then 'CHANGES_REQUESTED'::public.moderation_case_status else 'DECIDED'::public.moderation_case_status end,
      decision_code = 'CASTING_' || review_decision, decision_reason = reason_text, decided_by = actor,
      decided_at = clock_timestamp(), version = version + 1 where id = review.case_id;
  elsif scope in ('casting.close','casting.cancel') then
    if (scope = 'casting.close' and c.casting_status <> 'PUBLISHED')
      or (scope = 'casting.cancel' and c.casting_status not in ('DRAFT','PUBLISHED')) then
      perform public.raise_command_error('ILLEGAL_TRANSITION','CASTING_CANNOT_END');
    end if;
    perform command._casting_end(c,scope = 'casting.cancel');
  elsif not coalesce((p->>'draft_only')::boolean,false) then
    if c.casting_status <> 'DRAFT' then perform public.raise_command_error('ILLEGAL_TRANSITION','CASTING_DRAFT_REQUIRED'); end if;
    perform command._casting_check_publishable(c);
    select * into review from private.casting_revision_reviews r where r.casting_id = c.id and r.revision = c.revision;
    if review.decision in ('CHANGES_REQUESTED','REJECTED') then
      perform public.raise_command_error('ILLEGAL_TRANSITION','CASTING_EDIT_REQUIRED');
    end if;
    if review.decision is distinct from 'PENDING' then
      if scope = 'casting.submitForReview' or command._casting_needs_review(c) then
        perform command._casting_open_review(c);
      else
        perform command._casting_publish_approved(c);
      end if;
    end if;
  end if;

  select * into c from public.castings where id = target;
  select r.decision into review_state from private.casting_revision_reviews r where r.casting_id = c.id and r.revision = c.revision;
  review_state := coalesce(review_state,'NOT_REQUIRED');
  audit_id := command._audit(rid,actor,case when is_admin then 'ADMIN' else 'USER' end,scope,'casting',target,
    reason_code,reason_text,jsonb_build_object('state',last_state),
    jsonb_build_object('state',c.casting_status,'revision',c.revision,'review_state',review_state,'version',c.version));
  if c.casting_status = 'PUBLISHED' and last_state is distinct from c.casting_status then
    perform command._outbox('casting.published','casting',target,jsonb_build_object('audit_event_id',audit_id));
  elsif is_admin or scope in ('casting.close','casting.cancel') then
    perform command._outbox('casting.status_changed','casting',target,
      jsonb_build_object('audit_event_id',audit_id,'state',c.casting_status,'review_state',review_state));
  end if;
  result := jsonb_build_object('request_id',rid,'entity_id',target,'state',c.casting_status,'version',c.version,
    'next_action',jsonb_build_object('casting_review_state',review_state)::text,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,replay_key,result);
  return result;
end;
$$;

create function command.casting_publish(jsonb) returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_casting($1,'casting.publish'); $$;
create function command.casting_submit_for_review(jsonb) returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_casting($1,'casting.submitForReview'); $$;
create function command.casting_close(jsonb) returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_casting($1,'casting.close'); $$;
create function command.casting_cancel(jsonb) returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_casting($1,'casting.cancel'); $$;
create function command.admin_review_casting(jsonb) returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_casting($1,'admin.reviewCasting'); $$;

create function command._casting_check_publishable(c public.castings)
returns void language plpgsql set search_path = ''
as $$
begin
  if c.starts_at <= clock_timestamp() or not exists (
    select 1 from public.branches b where b.id = c.branch_id and b.brand_id = c.brand_id and b.status = 'ACTIVE'
  ) or not exists (select 1 from public.public_areas a where a.id = c.area_id) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CASTING_LOCATION_OR_TIME');
  end if;
  perform command._casting_check_resources(c);
  perform command._check_quota(c.brand_id,'castings_published_per_month',private.brand_castings_this_month(c.brand_id));
end;
$$;

create function command._casting_needs_review(c public.castings)
returns boolean language sql stable set search_path = ''
as $$
  -- This gate is mandatory even if the installation has not seeded the locked flag.
  select c.review_required or not exists (
    select 1 from private.casting_revision_reviews r join public.castings earlier on earlier.id = r.casting_id
    where earlier.brand_id = c.brand_id and r.decision = 'APPROVED'
  ) or exists (
    select 1 from public.moderation_cases r
    where r.severity in ('HIGH','CRITICAL') and r.case_status not in ('DECIDED','CLOSED')
      and ((r.target_type = 'BRAND' and r.target_id = c.brand_id)
        or (r.target_type = 'CASTING' and r.target_id = c.id)
        or (r.target_type = 'USER' and exists (
          select 1 from public.brand_memberships m where m.brand_id = c.brand_id and m.member_role = 'OWNER'
            and m.status = 'ACTIVE' and m.user_id = r.target_id
        )))
  );
$$;

create function command._casting_open_review(c public.castings)
returns void language plpgsql set search_path = ''
as $$
declare moderation_id uuid;
begin
  insert into public.moderation_cases (case_code,category,severity,target_type,target_id,subject_user_id)
  values ('CAST-'||gen_random_uuid(),'FIRST_CASTING_REVIEW','NORMAL','CASTING',c.id,c.created_by)
  returning id into moderation_id;
  insert into private.casting_revision_reviews (casting_id,revision,case_id,decision)
  values (c.id,c.revision,moderation_id,'PENDING');
  update public.castings set review_required = true, version = version + 1 where id = c.id;
end;
$$;

create function command._casting_publish_approved(c public.castings)
returns void language plpgsql set search_path = ''
as $$
declare session_id uuid;
begin
  update public.castings set casting_status = 'PUBLISHED', published_at = coalesce(published_at,clock_timestamp()),
    version = version + 1 where id = c.id;
  insert into public.collaboration_sessions (casting_id,brand_id,branch_id,starts_at,ends_at)
  values (c.id,c.brand_id,c.branch_id,c.starts_at,c.ends_at) returning id into session_id;
  insert into public.session_resource_requirements (session_id,brand_id,branch_id,resource_id,units)
  select session_id,c.brand_id,c.branch_id,(item->>'resource_id')::uuid,(item->>'units')::integer
  from jsonb_array_elements(c.resource_requirements) item;
end;
$$;

create function command._casting_end(c public.castings, cancelling boolean)
returns void language plpgsql set search_path = ''
as $$
declare has_confirmation boolean;
begin
  if cancelling then
    -- Lock the session before consulting its agreements, in the same order as the confirmation flow.
    perform 1 from public.collaboration_sessions s where s.casting_id = c.id for update;
    if to_regclass('public.collaboration_agreements') is not null then
      execute $sql$
        select exists(select 1 from public.collaboration_agreements a join public.collaboration_sessions s on s.id = a.session_id
          where s.casting_id = $1 and (a.agreement_status = 'CONFIRMED'
            or (a.agreement_status = 'DISPUTED' and a.confirmed_at is not null)))
      $sql$ into has_confirmation using c.id;
      if has_confirmation then
        perform public.raise_command_error('ILLEGAL_TRANSITION','CASTING_CANCEL_SESSION_REQUIRED');
      end if;
      execute $sql$
        update public.collaboration_agreements a set agreement_status = 'CANCELLED',version = a.version + 1
        from public.collaboration_sessions s where s.id = a.session_id and s.casting_id = $1
          and a.agreement_status <> 'CANCELLED'
      $sql$ using c.id;
    end if;
    update public.collaboration_sessions set session_status = 'CANCELLED', version = version + 1 where casting_id = c.id;
    update public.moderation_cases m set case_status = 'CLOSED', version = m.version + 1
    from private.casting_revision_reviews r where r.casting_id = c.id and r.case_id = m.id
      and m.case_status not in ('DECIDED','CLOSED');
  end if;
  update public.casting_applications set application_status = 'EXPIRED', version = version + 1
  where casting_id = c.id and application_status in ('SUBMITTED','SHORTLISTED','OFFERED','COUNTER_PROPOSED');
  update public.castings set casting_status = case when cancelling then 'CANCELLED'::public.casting_status
    else 'CLOSED'::public.casting_status end, closed_at = clock_timestamp(), version = version + 1 where id = c.id;
end;
$$;

create function command._casting_model_visible(actor uuid, casting_id uuid)
returns boolean language sql stable set search_path = ''
as $$
  select exists (
    select 1 from public.castings c
    join public.model_profiles m on m.user_id = actor and m.status = 'ACTIVE'
    join public.profiles p on p.user_id = actor and p.account_status = 'ACTIVE'
    join auth.users u on u.id = actor and u.deleted_at is null
    where c.id = casting_id and c.casting_status = 'PUBLISHED' and c.starts_at > statement_timestamp()
      and command._casting_access_open(c.created_by,c.brand_id)
      and not exists (
        select 1 from public.account_restrictions r where r.subject_type = 'USER' and r.subject_id = actor
          and r.scope in ('ACCOUNT','MODEL_DIRECTORY') and r.starts_at <= statement_timestamp()
          and (r.ends_at is null or r.ends_at > statement_timestamp())
      )
      and (not c.review_required or exists (
        select 1 from private.casting_revision_reviews r where r.casting_id = c.id
          and r.revision = c.revision and r.decision = 'APPROVED'
      ))
      and not command._directory_blocked(c.created_by,c.brand_id,actor)
      and (c.visibility = 'PUBLIC_PROFESSIONAL' or exists (
        select 1 from public.casting_applications a where a.casting_id = c.id
          and a.model_user_id = actor and a.origin = 'INVITED'
          and a.application_status not in ('WITHDRAWN','DECLINED','EXPIRED')
      ))
  );
$$;

create function command._casting_occupied_seats(p_casting uuid)
returns integer language plpgsql stable set search_path = ''
as $$
declare occupied integer;
begin
  if to_regclass('public.collaboration_agreements') is null then return 0; end if;
  execute $sql$
    select count(*)::integer from public.collaboration_agreements a
    join public.collaboration_sessions s on s.id = a.session_id
    where s.casting_id = $1 and (a.agreement_status = 'CONFIRMED'
      or (a.agreement_status = 'DISPUTED' and a.confirmed_at is not null))
  $sql$ into occupied using p_casting;
  return occupied;
end;
$$;

create function authz._model_castings()
returns table (id uuid,brand_id uuid,title text,description text,work_type text,venue_type public.venue_type,venue_name text,
  area_id uuid,starts_at timestamptz,ends_at timestamptz,model_slots integer,compensation_type public.compensation_type,
  compensation_summary text,visibility public.casting_visibility,casting_status public.casting_status,
  casting_review_state text,occupied_seats integer,is_filled boolean)
language sql stable security definer set search_path = ''
as $$
  select c.id,c.brand_id,c.title,c.description,c.work_type,c.venue_type,c.venue_name,
    c.area_id,c.starts_at,c.ends_at,c.model_slots,c.compensation_type,c.compensation_summary,c.visibility,c.casting_status,
    coalesce(r.decision,'NOT_REQUIRED'),seats.occupied,seats.occupied >= c.model_slots
  from public.castings c
  left join private.casting_revision_reviews r on r.casting_id = c.id and r.revision = c.revision
  cross join lateral (select command._casting_occupied_seats(c.id) as occupied) seats
  where c.casting_status = 'PUBLISHED' and command._casting_model_visible((select auth.uid()),c.id);
$$;

create function authz._brand_castings()
returns table (id uuid,brand_id uuid,branch_id uuid,title text,description text,work_type text,venue_type public.venue_type,
  venue_name text,venue_address_text text,area_id uuid,starts_at timestamptz,ends_at timestamptz,model_slots integer,
  compensation_type public.compensation_type,compensation_summary text,visibility public.casting_visibility,
  casting_status public.casting_status,casting_review_state text,revision integer,version integer,
  published_at timestamptz,closed_at timestamptz,occupied_seats integer,is_filled boolean,session_id uuid,
  session_status public.session_status,resource_requirements jsonb)
language sql stable security definer set search_path = ''
as $$
  select c.id,c.brand_id,c.branch_id,c.title,c.description,c.work_type,c.venue_type,c.venue_name,
    c.venue_address_text,c.area_id,c.starts_at,c.ends_at,c.model_slots,c.compensation_type,c.compensation_summary,
    c.visibility,c.casting_status,coalesce(r.decision,'NOT_REQUIRED'),c.revision,c.version,c.published_at,c.closed_at,
    seats.occupied,c.casting_status = 'PUBLISHED' and seats.occupied >= c.model_slots,
    s.id,s.session_status,c.resource_requirements
  from public.castings c
  left join private.casting_revision_reviews r on r.casting_id = c.id and r.revision = c.revision
  left join public.collaboration_sessions s on s.casting_id = c.id
  cross join lateral (select command._casting_occupied_seats(c.id) as occupied) seats
  where (select authz.auth_is_active()) and (
    ((select authz.auth_admin_can('CASTING_REVIEW')) and r.case_id is not null)
    or (command._casting_access_open((select auth.uid()),c.brand_id)
      and command._casting_can_write((select auth.uid()),c.brand_id,c.branch_id))
  );
$$;

create view public.v_model_castings with (security_invoker = true) as select * from authz._model_castings();
create view public.v_brand_castings with (security_invoker = true) as select * from authz._brand_castings();
revoke all on public.v_model_castings,public.v_brand_castings from public,anon,authenticated,service_role,edge_command;
grant select on public.v_model_castings,public.v_brand_castings to authenticated;
revoke all on function authz._model_castings(),authz._brand_castings() from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._model_castings(),authz._brand_castings() to authenticated;

revoke all on function command._casting_can_write(uuid,uuid,uuid), command._casting_access_open(uuid,uuid),
  command._casting_check_resources(public.castings), command._casting_check_publishable(public.castings),
  command._casting_needs_review(public.castings),command._casting_open_review(public.castings),
  command._casting_publish_approved(public.castings),command._casting_end(public.castings,boolean),
  command._casting_draft_fields(jsonb),command._execute_casting(jsonb,text),
  command._casting_model_visible(uuid,uuid),command._casting_occupied_seats(uuid),
  command.casting_publish(jsonb),command.casting_submit_for_review(jsonb),command.casting_close(jsonb),
  command.casting_cancel(jsonb), command.admin_review_casting(jsonb)
from public,anon,authenticated,service_role,edge_command;
grant execute on function command.casting_publish(jsonb),command.casting_submit_for_review(jsonb),command.casting_close(jsonb),
  command.casting_cancel(jsonb),command.admin_review_casting(jsonb) to edge_command;

create or replace function command.share_create_link(req jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=command._require_authenticated_actor('share.createLink'); p jsonb:=req->'payload'; target uuid; brand uuid; rid uuid; idem uuid; result jsonb; path text; aid uuid; fp text;
 re constant text:='^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
 perform command._share_envelope(req,'share.createLink');
 if not(p ?& array['target_type','target_id']) or p-array['target_type','target_id']<>'{}'::jsonb or coalesce(p->>'target_type','') not in ('BRAND','PORTFOLIO_ITEM','MODEL_PROFILE','CASTING') or coalesce(p->>'target_id','') !~* re then perform public.raise_command_error('VALIDATION_ERROR','INVALID_SHARE_TARGET'); end if;
 target:=(p->>'target_id')::uuid; rid:=(req->>'request_id')::uuid; idem:=(req->>'idempotency_key')::uuid;
 fp:=encode(sha256(convert_to(p::text,'UTF8')),'hex');
 result:=command._idempotency_begin(actor,'share.createLink',idem,fp);
 perform 1 from public.profiles where user_id=actor for no key update;
 perform command._assert_active_actor(actor);
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 if p->>'target_type'='MODEL_PROFILE' then
  if target is distinct from actor then perform public.raise_command_error('FORBIDDEN_SCOPE','MODEL_ACTOR_MISMATCH'); end if;
  perform 1 from public.model_profiles where user_id=target and status='ACTIVE' for update;
  if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','ACTIVE_MODEL_REQUIRED'); end if;
 elsif p->>'target_type'='CASTING' then
  select c.brand_id into brand from public.castings c where c.id=target and c.casting_status <> 'CANCELLED' for update;
  if brand is null then perform public.raise_command_error('NOT_FOUND','SHARE_TARGET_NOT_FOUND'); end if;
  perform 1 from public.brands b where b.id=brand for update;
  perform 1 from public.brand_memberships m where m.brand_id=brand and m.user_id=actor and m.member_role='OWNER' and m.status='ACTIVE' for update;
  if not found or not authz.auth_brand_trusted(brand) then perform public.raise_command_error('FORBIDDEN_SCOPE','TRUSTED_BRAND_OWNER_REQUIRED'); end if;
 else
  if p->>'target_type'='BRAND' then select id into brand from public.public_brand_projection where id=target;
  else select brand_id into brand from public.public_portfolio_projection where id=target; end if;
  if brand is null then perform public.raise_command_error('NOT_FOUND','SHARE_TARGET_NOT_FOUND'); end if;
  perform command._lock_media_authorization(actor,'BRAND',brand);
  if not command._media_authorized(actor,'BRAND',brand) then perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_MANAGE_REQUIRED'); end if;
 end if;
 if result is not null then return result; end if;
 perform command._rate_limit('share.createLink:'||actor::text,60,60);
 update private.share_links set revoked_at=now() where target_type=p->>'target_type' and target_id=target and revoked_at is null;
 if p->>'target_type'='MODEL_PROFILE' then
  insert into private.share_links(token,target_type,target_id,created_by) values (encode(extensions.gen_random_bytes(24),'hex'),'MODEL_PROFILE',target,actor) returning '/m/'||token into path;
 elsif p->>'target_type'='CASTING' then
  insert into private.share_links(token,target_type,target_id,created_by) values (encode(extensions.gen_random_bytes(24),'hex'),'CASTING',target,actor) returning '/c/'||token into path;
 elsif p->>'target_type'='BRAND' then
  update public.public_brand_projection set share_path=null where id=target returning share_path into path;
 else
  update public.public_portfolio_projection set share_path=null where id=target returning share_path into path;
 end if;
 update private.share_links set created_by=actor where target_type=p->>'target_type' and target_id=target and revoked_at is null;
 aid:=command._audit(rid,actor,'USER','share.createLink','share_target',target,null,null,null,jsonb_build_object('target_type',p->>'target_type','brand_id',brand));
 result:=jsonb_build_object('request_id',rid,'entity_id',target,'state','ACTIVE','version',1,'next_action',path,'audit_event_id',aid);
 perform command._idempotency_end(actor,'share.createLink',idem,result); return result;
end $$;

create or replace function command.share_resolve(req jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := command._require_share_principal('share.resolve');
  p jsonb := req->'payload';
  token_value text := p->>'token';
  brand_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  link private.share_links%rowtype;
  details jsonb;
  access_result jsonb;
begin
  perform command._share_envelope(req,'share.resolve');
  if p - array['token','brand_id'] <> '{}'::jsonb
    or coalesce(token_value,'') !~ '^[0-9a-f]{48}$'
    or (p ? 'brand_id' and coalesce(p->>'brand_id','') !~* brand_pattern) then
    perform public.raise_command_error('NOT_FOUND','SHARE_NOT_FOUND');
  end if;
  select * into link from private.share_links where token = token_value and revoked_at is null;
  if not found then perform public.raise_command_error('NOT_FOUND','SHARE_NOT_FOUND'); end if;

  if link.target_type in ('MODEL_PROFILE','CASTING') then
    if link.target_type = 'MODEL_PROFILE' then
      -- Serialize model link resolution with rotation and live brand permission changes.
      perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
      select * into link from private.share_links
      where token = token_value and revoked_at is null and target_type = 'MODEL_PROFILE';
      if not found then perform public.raise_command_error('NOT_FOUND','SHARE_NOT_FOUND'); end if;
      if actor is not null then
        access_result := command._directory_link_access(actor,(p->>'brand_id')::uuid,link.target_id,(req->>'request_id')::uuid);
        if access_result ? 'error' then return access_result; end if;
        if access_result->>'state' = 'AUTHORIZED' then
          details := jsonb_build_object('target_type','MODEL_PROFILE','brand_id',access_result->>'brand_id');
          return jsonb_build_object('request_id',req->>'request_id','entity_id',link.target_id,
            'state','AUTHORIZED','version',1,'next_action',details::text,'audit_event_id',access_result->>'audit_event_id');
        end if;
      end if;
    else
      perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
      select * into link from private.share_links
      where token = token_value and revoked_at is null and target_type = 'CASTING';
      if not found then perform public.raise_command_error('NOT_FOUND','SHARE_NOT_FOUND'); end if;
      if actor is not null and command._casting_model_visible(actor,link.target_id) then
        details := jsonb_build_object('target_type','CASTING');
        return jsonb_build_object('request_id',req->>'request_id','entity_id',link.target_id,
          'state','AUTHORIZED','version',1,'next_action',details::text,'audit_event_id','');
      end if;
    end if;
    return jsonb_build_object('request_id',req->>'request_id','entity_id','',
      'state',case when actor is null then 'SIGN_IN_REQUIRED' else 'NOT_ALLOWED' end,
      'version',1,'next_action',null,'audit_event_id','');
  end if;

  if link.target_type = 'BRAND' and exists (
    select 1 from public.public_brand_projection b where b.id = link.target_id and b.share_path = '/b/' || link.token
  ) then
    details := jsonb_build_object('target_type',link.target_type,'brand_id',link.target_id);
  elsif link.target_type = 'PORTFOLIO_ITEM' and exists (
    select 1 from public.public_portfolio_projection x join public.public_brand_projection b on b.id = x.brand_id
    where x.id = link.target_id and x.public_path = link.publication_key and x.share_path = '/l/' || link.token
  ) then
    details := jsonb_build_object('target_type',link.target_type,'brand_id',link.brand_id);
  else
    perform public.raise_command_error('NOT_FOUND','SHARE_NOT_FOUND');
  end if;
  return jsonb_build_object('request_id',req->>'request_id','entity_id',link.target_id,'state','PUBLIC',
    'version',1,'next_action',details::text,'audit_event_id','');
end;
$$;
