-- Record the production's declared subjects once per original asset. A publish
-- request cannot replace the roster or relabel a registered asset as self-owned.
create table private.collaboration_media_subjects (
  media_asset_id uuid primary key references public.media_assets(id),
  session_id uuid not null references public.collaboration_sessions(id),
  model_user_ids uuid[] not null check (cardinality(model_user_ids) between 1 and 30),
  declared_by uuid not null references auth.users(id),
  created_at timestamptz not null default clock_timestamp()
);

-- Signed terms stay immutable. Withdrawal applies to the agreement and scope
-- and records the exact version under which the model withdrew consent.
create table public.agreement_rights_withdrawals (
  agreement_id uuid not null references public.collaboration_agreements(id),
  agreement_version_id uuid not null,
  scope public.rights_scope not null,
  actor_user_id uuid not null references auth.users(id),
  reason_text text not null check (char_length(reason_text) between 1 and 1000),
  withdrawn_at timestamptz not null default clock_timestamp(),
  primary key (agreement_id,scope),
  foreign key (agreement_id,agreement_version_id) references public.agreement_versions(agreement_id,id)
);

create table private.portfolio_rights_reports (
  case_id uuid primary key references public.moderation_cases(id),
  report_id uuid not null unique references public.content_reports(id),
  item_id uuid not null references public.portfolio_items(id),
  asset_id uuid not null references public.media_assets(id),
  evidence_id uuid not null references public.rights_evidence(id)
);
create index portfolio_rights_reports_asset_idx on private.portfolio_rights_reports(asset_id);
create index portfolio_rights_evidence_versions_idx on public.rights_evidence using gin(agreement_version_ids)
where kind = 'AGREEMENT_RIGHTS';
alter table private.collaboration_media_subjects enable row level security;
alter table public.agreement_rights_withdrawals enable row level security;
alter table private.portfolio_rights_reports enable row level security;
revoke all on private.collaboration_media_subjects, public.agreement_rights_withdrawals, private.portfolio_rights_reports
from public,anon,authenticated,service_role,edge_command;

create function private.collaboration_rights_time_allowed(p_limits jsonb,p_now timestamptz)
returns boolean language plpgsql stable set search_path = '' as $$
declare
  iso constant text := '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}([.][0-9]{1,6})?(Z|[+-][0-9]{2}:[0-9]{2})$';
begin
  if p_limits - array['starts_at','expires_at'] <> '{}'::jsonb
    or (p_limits ? 'starts_at' and coalesce(p_limits->>'starts_at','') !~ iso)
    or (p_limits ? 'expires_at' and coalesce(p_limits->>'expires_at','') !~ iso) then
    return false;
  end if;
  return (not p_limits ? 'starts_at' or p_now >= (p_limits->>'starts_at')::timestamptz)
    and (not p_limits ? 'expires_at' or p_now < (p_limits->>'expires_at')::timestamptz);
exception when data_exception then
  return false;
end;
$$;

create function command._rights_allow_publish(p_versions uuid[],p_scope public.rights_scope)
returns boolean language sql stable set search_path = '' as $$
  select coalesce(cardinality(p_versions) between 1 and 30, false)
    and cardinality(p_versions) = (
      select count(*) from public.agreement_versions v
      join public.collaboration_agreements a on a.id = v.agreement_id and a.confirmed_version_id = v.id
      join public.agreement_rights r on r.agreement_version_id = v.id and r.scope = p_scope
      where v.id = any(p_versions) and a.confirmed_at is not null and a.agreement_status in ('CONFIRMED','DISPUTED')
        and r.allowed and private.collaboration_rights_time_allowed(r.limits,statement_timestamp())
        and exists (select 1 from public.agreement_signatures sig
          where sig.agreement_version_id = v.id and sig.party = 'MODEL' and sig.actor_user_id = a.model_user_id)
        and exists (select 1 from public.agreement_signatures sig where sig.agreement_version_id = v.id and sig.party = 'BRAND')
        and not exists (select 1 from public.agreement_rights_withdrawals w where w.agreement_id = a.id and w.scope = p_scope)
    );
$$;

create function private.portfolio_asset_blocked(p_asset uuid)
returns boolean language sql stable set search_path = '' as $$
  select exists (
    select 1 from private.portfolio_rights_reports p join public.moderation_cases c on c.id = p.case_id
    where p.asset_id = p_asset and c.decision_code = 'RIGHTS_UPHELD' and c.case_status in ('DECIDED','CLOSED')
  );
$$;

create function private.collaboration_portfolio_allowed(p_item public.portfolio_items,p_versions uuid[])
returns boolean language sql stable set search_path = '' as $$
  select p_item.source = 'COLLABORATION'
    and not private.portfolio_asset_blocked(p_item.media_asset_id)
    and command._rights_allow_publish(p_versions,'PORTFOLIO')
    and exists (
      select 1 from private.collaboration_media_subjects m
      join public.collaboration_sessions s on s.id = m.session_id and s.brand_id = p_item.brand_id
      where m.media_asset_id = p_item.media_asset_id
        and s.session_status <> 'CANCELLED' and cardinality(m.model_user_ids) = cardinality(p_versions)
        and m.model_user_ids = array(
          select a.model_user_id from public.collaboration_agreements a
          where a.confirmed_version_id = any(p_versions) and a.brand_id = p_item.brand_id and a.session_id = m.session_id
          order by a.model_user_id
        )
    );
$$;

-- Retire an exposed generation with the existing withdrawal trigger, while
-- retaining the evidence and original private asset. In-flight copies are
-- handled by the prepare/commit recheck and abandonment reconciliation.
create function private.hide_collaboration_publications(p_versions uuid[])
returns uuid[] language sql set search_path = '' as $$
  with hidden as (
    update public.portfolio_items p set publish_status = 'HIDDEN',version = p.version + 1
    from public.rights_evidence e, public.portfolio_items previous
    where previous.id = p.id and p.rights_evidence_id = e.id and e.kind = 'AGREEMENT_RIGHTS'
      and e.agreement_version_ids && p_versions and p.publish_status = 'PUBLISHED'
    returning previous.public_path
  )
  select coalesce(array_agg(public_path::uuid) filter (where public_path is not null),'{}'::uuid[]) from hidden;
$$;

create function private.retire_superseded_collaboration_publications()
returns trigger language plpgsql set search_path = '' as $$
begin
  if old.confirmed_version_id is not null and (
    new.confirmed_version_id is distinct from old.confirmed_version_id
    or new.agreement_status not in ('CONFIRMED','DISPUTED')
  ) then
    -- Lifecycle commands hold the shared advisory lock. The public read
    -- policy rejects stale evidence immediately, and the cleanup worker hides
    -- these items under the exclusive lock without upgrading inside this trigger.
    insert into private.portfolio_publication_cleanup(public_path)
    select p.public_path from public.portfolio_items p join public.rights_evidence e on e.id = p.rights_evidence_id
    where p.publish_status = 'PUBLISHED' and p.public_path is not null and e.kind = 'AGREEMENT_RIGHTS'
      and e.agreement_version_ids @> array[old.confirmed_version_id]
    order by p.public_path on conflict do nothing;
  end if;
  return null;
end;
$$;
create trigger portfolio_agreement_rights_current
after update of confirmed_version_id,agreement_status on public.collaboration_agreements
for each row when (old.confirmed_version_id is distinct from new.confirmed_version_id
  or old.agreement_status is distinct from new.agreement_status)
execute function private.retire_superseded_collaboration_publications();

create function private.rights_uuid_list(p_list jsonb)
returns uuid[] language plpgsql immutable set search_path = '' as $$
declare
  ids uuid[];
begin
  if jsonb_typeof(p_list) is distinct from 'array' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_RIGHTS_REFERENCES');
  end if;
  if jsonb_array_length(p_list) not between 1 and 30 or exists (
    select 1 from jsonb_array_elements(p_list) x(value)
    where jsonb_typeof(x.value) <> 'string'
      or x.value #>> '{}' !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
  ) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_RIGHTS_REFERENCES');
  end if;
  select array_agg(distinct value::uuid order by value::uuid) into ids from jsonb_array_elements_text(p_list);
  if cardinality(ids) <> jsonb_array_length(p_list) then
    perform public.raise_command_error('VALIDATION_ERROR','DUPLICATE_RIGHTS_REFERENCES');
  end if;
  return ids;
end;
$$;

create function command.rights_change_or_report(req jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'rights.changeOrReport';
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  r record;
  p jsonb := req->'payload';
  action text := p->>'action';
  allowed_fields text[];
  item public.portfolio_items%rowtype;
  a public.collaboration_agreements%rowtype;
  manifest private.collaboration_media_subjects%rowtype;
  report private.portfolio_rights_reports%rowtype;
  review_case public.moderation_cases%rowtype;
  model_ids uuid[];
  selected_scope public.rights_scope;
  case_id uuid;
  report_id uuid;
  subject_user uuid;
  generation_ids uuid[] := '{}';
  version_now integer;
  state text;
  audit_id uuid;
  result jsonb;
  evidence_id uuid;
begin
  select * into r from command._collaboration_lifecycle_request(
    jsonb_set(req,'{payload}','{}',false),scope,array[]::text[],true);
  allowed_fields := case action
    when 'DECLARE_SUBJECTS' then array['action','session_id','model_user_ids']
    when 'WITHDRAW' then array['action','scope','reason_text']
    when 'REPORT' then array['action','reason_text']
    when 'RESOLVE_REPORT' then array['action','case_id','decision','reason_text'] end;
  if allowed_fields is null or jsonb_typeof(p) is distinct from 'object'
    or p - allowed_fields <> '{}'::jsonb or not p ?& allowed_fields
    or (p ? 'reason_text' and (jsonb_typeof(p->'reason_text') <> 'string'
      or p->>'reason_text' !~ '[^[:space:]]' or char_length(p->>'reason_text') > 1000))
    or (p ? 'session_id' and coalesce(p->>'session_id','') !~* uuid_pattern)
    or (p ? 'case_id' and coalesce(p->>'case_id','') !~* uuid_pattern)
    or (p ? 'decision' and coalesce(p->>'decision','') not in ('UPHOLD','DISMISS'))
    or (p ? 'scope' and coalesce(p->>'scope','') not in ('PORTFOLIO','SOCIAL_MEDIA','PAID_ADVERTISING','OTHER_COMMERCIAL')) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_RIGHTS_COMMAND');
  end if;
  perform 1 from public.profiles where user_id = r.actor for no key update;
  if action = 'RESOLVE_REPORT' then
    perform command._require_admin(scope,'MODERATION_DECIDE',true);
  else
    perform command._assert_active_actor(r.actor);
  end if;
  -- Publish prepare/commit and brand edits use the same exclusive interlock.
  perform pg_catalog.pg_advisory_xact_lock(73024002);
  if action = 'WITHDRAW' then
    select * into a from public.collaboration_agreements where id = r.target_id for update;
    if not found then perform public.raise_command_error('NOT_FOUND','AGREEMENT_NOT_FOUND'); end if;
    if a.model_user_id <> r.actor then perform public.raise_command_error('FORBIDDEN_SCOPE','RIGHTS_HOLDER_REQUIRED'); end if;
    version_now := a.version;
  else
    select * into item from public.portfolio_items where id = r.target_id for update;
    if not found then perform public.raise_command_error('NOT_FOUND','PORTFOLIO_NOT_FOUND'); end if;
    if action = 'DECLARE_SUBJECTS' and not command._media_authorized(r.actor,'BRAND',item.brand_id) then
      perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_MANAGE_REQUIRED');
    end if;
    version_now := item.version;
  end if;
  result := command._idempotency_begin(r.actor,scope,r.replay_key,
    encode(sha256(convert_to(jsonb_build_array(r.target_id,r.expected_version,p)::text,'UTF8')),'hex'));
  if result is not null then return result; end if;
  if version_now <> r.expected_version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  perform command._rate_limit(scope||':'||r.actor::text,60,60);

  if action = 'DECLARE_SUBJECTS' then
    model_ids := private.rights_uuid_list(p->'model_user_ids');
    if item.publish_status not in ('DRAFT','HIDDEN') or not exists (
      select 1 from public.media_assets asset where asset.id = item.media_asset_id and asset.owner_type = 'BRAND'
        and asset.owner_id = item.brand_id and asset.status = 'READY' and asset.bucket = 'private-media'
    ) or not exists (select 1 from public.collaboration_sessions s
      where s.id = (p->>'session_id')::uuid and s.brand_id = item.brand_id and s.session_status <> 'CANCELLED')
      or cardinality(model_ids) <> (select count(*) from public.collaboration_agreements q
        where q.session_id = (p->>'session_id')::uuid and q.model_user_id = any(model_ids)
          and q.agreement_status <> 'CANCELLED') then
      perform public.raise_command_error('CONTENT_RIGHTS_DENIED','INVALID_COLLABORATION_SUBJECTS');
    end if;
    if exists (select 1 from public.portfolio_items q where q.media_asset_id = item.media_asset_id
      and q.publish_status = 'PUBLISHED' and q.source = 'SELF_OWNED') then
      perform public.raise_command_error('ILLEGAL_TRANSITION','HIDE_SELF_OWNED_PUBLICATION_FIRST');
    end if;
    select * into manifest from private.collaboration_media_subjects where media_asset_id = item.media_asset_id;
    if found then
      if manifest.session_id <> (p->>'session_id')::uuid or manifest.model_user_ids <> model_ids then
        perform public.raise_command_error('CONTENT_RIGHTS_DENIED','COLLABORATION_SUBJECTS_ALREADY_BOUND');
      end if;
    else
      insert into private.collaboration_media_subjects(media_asset_id,session_id,model_user_ids,declared_by)
      values(item.media_asset_id,(p->>'session_id')::uuid,model_ids,r.actor);
    end if;
    update public.portfolio_items set source = 'COLLABORATION',rights_evidence_id = null,version = version + 1
    where id = item.id returning version into version_now;
    state := 'SUBJECTS_DECLARED';
  elsif action = 'WITHDRAW' then
    selected_scope := (p->>'scope')::public.rights_scope;
    if a.confirmed_version_id is null or not exists (select 1 from public.agreement_rights e
      where e.agreement_version_id = a.confirmed_version_id and e.scope = selected_scope and e.allowed) then
      perform public.raise_command_error('ILLEGAL_TRANSITION','RIGHTS_GRANT_NOT_FOUND');
    end if;
    insert into public.agreement_rights_withdrawals(agreement_id,agreement_version_id,scope,actor_user_id,reason_text)
    values (a.id,a.confirmed_version_id,selected_scope,r.actor,btrim(p->>'reason_text'))
    on conflict on constraint agreement_rights_withdrawals_pkey do nothing;
    if not found then perform public.raise_command_error('ILLEGAL_TRANSITION','RIGHTS_ALREADY_WITHDRAWN'); end if;
    if selected_scope = 'PORTFOLIO' then
      generation_ids := private.hide_collaboration_publications(array(
        select v.id from public.agreement_versions v where v.agreement_id = a.id));
    end if;
    update public.collaboration_agreements set version = version + 1 where id = a.id returning version into version_now;
    state := 'WITHDRAWN';
  elsif action = 'REPORT' then
    if item.publish_status <> 'PUBLISHED' or not exists (select 1 from public.public_portfolio_projection q where q.id = item.id)
      or item.rights_evidence_id is null then
      perform public.raise_command_error('NOT_FOUND','PUBLIC_PORTFOLIO_NOT_FOUND');
    end if;
    if exists (select 1 from private.portfolio_rights_reports x
      join public.content_reports cr on cr.id = x.report_id and cr.reporter_user_id = r.actor
      join public.moderation_cases c on c.id = x.case_id and c.case_status not in ('DECIDED','CLOSED')
      where x.item_id = item.id and x.asset_id = item.media_asset_id) then
      perform public.raise_command_error('ILLEGAL_TRANSITION','RIGHTS_REPORT_ALREADY_OPEN');
    end if;
    select created_by into subject_user from public.rights_evidence where id = item.rights_evidence_id;
    case_id := gen_random_uuid();
    insert into public.moderation_cases(id,case_code,category,severity,target_type,target_id,subject_user_id)
    values (case_id,'PORTFOLIO-RIGHTS-'||case_id,'RIGHTS','NORMAL','PORTFOLIO_ITEM',item.id,subject_user);
    insert into public.content_reports(reporter_user_id,target_type,target_id,reason_code,note,report_status,moderation_case_id)
    values (r.actor,'PORTFOLIO_ITEM',item.id,'PORTFOLIO_RIGHTS',btrim(p->>'reason_text'),'LINKED_TO_CASE',case_id)
    returning id into report_id;
    insert into private.portfolio_rights_reports(case_id,report_id,item_id,asset_id,evidence_id)
    values (case_id,report_id,item.id,item.media_asset_id,item.rights_evidence_id);
    state := 'REPORTED';
  else
    select p_report.* into report from private.portfolio_rights_reports p_report
    where p_report.case_id = (p->>'case_id')::uuid and p_report.item_id = item.id;
    if not found then perform public.raise_command_error('NOT_FOUND','RIGHTS_CASE_NOT_FOUND'); end if;
    case_id := report.case_id;
    select * into strict review_case from public.moderation_cases c where c.id = report.case_id for update;
    if review_case.subject_user_id = r.actor or exists (select 1 from public.content_reports cr
      where cr.id = report.report_id and cr.reporter_user_id = r.actor) then
      perform public.raise_command_error('FORBIDDEN_SCOPE','RIGHTS_CASE_CONFLICT_OF_INTEREST');
    end if;
    if review_case.case_status not in ('OPEN','IN_REVIEW') then
      perform public.raise_command_error('ILLEGAL_TRANSITION','RIGHTS_CASE_ALREADY_DECIDED');
    end if;
    state := case p->>'decision' when 'UPHOLD' then 'UPHELD' else 'DISMISSED' end;
    update public.moderation_cases set case_status = 'DECIDED',decision_code = 'RIGHTS_'||state,
      decision_reason = btrim(p->>'reason_text'),decided_by = r.actor,decided_at = clock_timestamp(),
      version = version + 1 where id = report.case_id;
    update public.content_reports set report_status = 'CLOSED' where id = report.report_id;
    if state = 'UPHELD' then
      with removed as (
        update public.portfolio_items q set publish_status = 'REMOVED_BY_MODERATION',version = q.version + 1
        from public.portfolio_items previous where previous.id = q.id and q.media_asset_id = report.asset_id
          and q.publish_status <> 'REMOVED_BY_MODERATION'
        returning previous.public_path
      )
      select coalesce(array_agg(public_path::uuid) filter (where public_path is not null),'{}'::uuid[])
      into generation_ids from removed;
      select version into version_now from public.portfolio_items q where q.id = item.id;
    end if;
    evidence_id := report.evidence_id;
  end if;

  audit_id := command._audit(r.request_id,r.actor,case when action = 'RESOLVE_REPORT' then 'ADMIN' else 'USER' end,
    scope,case when action = 'WITHDRAW' then 'collaboration_agreement' else 'portfolio_item' end,
    r.target_id,null,null,null,jsonb_strip_nulls(jsonb_build_object('action',action,'outcome',state,
      'scope',selected_scope,'agreement_version_id',a.confirmed_version_id,'case_id',case_id,'evidence_id',evidence_id)));
  result := jsonb_build_object('request_id',r.request_id,'entity_id',r.target_id,'state',state,'version',version_now,
    'next_action',case when case_id is not null then jsonb_build_object('case_id',case_id)::text end,
    'audit_event_id',audit_id,'cleanup_generations',to_jsonb(generation_ids));
  perform command._idempotency_end(r.actor,scope,r.replay_key,result);
  return result;
end;
$$;

revoke all on function private.collaboration_rights_time_allowed(jsonb,timestamptz),
  command._rights_allow_publish(uuid[],public.rights_scope),private.portfolio_asset_blocked(uuid),
  private.collaboration_portfolio_allowed(public.portfolio_items,uuid[]),private.hide_collaboration_publications(uuid[]),
  private.retire_superseded_collaboration_publications(),private.rights_uuid_list(jsonb),command.rights_change_or_report(jsonb)
from public,anon,authenticated,service_role,edge_command,edge_verification;
grant execute on function command.rights_change_or_report(jsonb) to edge_command;

create function private.portfolio_evidence_valid(p_item public.portfolio_items,p_evidence public.rights_evidence)
returns boolean language sql stable set search_path = '' as $$
  select coalesce(p_evidence.portfolio_item_id = p_item.id and p_evidence.all_subjects_consented
    and p_evidence.photographer_rights_declared and not private.portfolio_asset_blocked(p_item.media_asset_id)
    and case when p_evidence.kind = 'AGREEMENT_RIGHTS' then
      private.collaboration_portfolio_allowed(p_item,p_evidence.agreement_version_ids)
    else p_item.source = 'SELF_OWNED' and p_evidence.kind = 'SELF_DECLARATION'
      and p_evidence.declaration_doc_version is not null
      and not exists (select 1 from private.collaboration_media_subjects m where m.media_asset_id = p_item.media_asset_id)
    end,false);
$$;

create function authz.portfolio_publication_rights_current(p_item uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.portfolio_items p
    join public.rights_evidence e on e.id = p.rights_evidence_id
    where p.id = p_item and p.publish_status = 'PUBLISHED' and private.portfolio_evidence_valid(p,e));
$$;
revoke all on function authz.portfolio_publication_rights_current(uuid)
from public,anon,authenticated,service_role,edge_command;
grant execute on function authz.portfolio_publication_rights_current(uuid) to anon,authenticated;
create policy public_portfolio_rights_current on public.public_portfolio_projection
as restrictive for select to anon,authenticated using (authz.portfolio_publication_rights_current(id));

create function authz._agreement_rights_withdrawals()
returns table(agreement_id uuid,agreement_version_id uuid,scope public.rights_scope,withdrawn_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select w.agreement_id,w.agreement_version_id,w.scope,w.withdrawn_at from public.agreement_rights_withdrawals w
  where authz._agreement_reader(w.agreement_id) or (select authz.auth_admin_can('MODERATION_DECIDE'));
$$;
create view public.v_agreement_rights_withdrawals with (security_invoker = true)
as select * from authz._agreement_rights_withdrawals();
revoke all on function authz._agreement_rights_withdrawals() from public,anon,authenticated,service_role,edge_command;
revoke all on public.v_agreement_rights_withdrawals from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._agreement_rights_withdrawals() to authenticated;
grant select on public.v_agreement_rights_withdrawals to authenticated;

create function authz._collaboration_media_subjects()
returns table(media_asset_id uuid,session_id uuid,model_user_ids uuid[],created_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select m.media_asset_id,m.session_id,m.model_user_ids,m.created_at
  from private.collaboration_media_subjects m join public.media_assets a on a.id = m.media_asset_id
  where a.owner_type = 'BRAND' and (select authz.auth_is_active())
    and command._media_authorized((select auth.uid()),'BRAND',a.owner_id);
$$;
create view public.v_collaboration_media_subjects with (security_invoker = true)
as select * from authz._collaboration_media_subjects();
revoke all on function authz._collaboration_media_subjects() from public,anon,authenticated,service_role,edge_command;
revoke all on public.v_collaboration_media_subjects from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._collaboration_media_subjects() to authenticated;
grant select on public.v_collaboration_media_subjects to authenticated;

create function private.require_portfolio_declaration(p_actor uuid,p_document uuid,p_version text default null)
returns text language plpgsql set search_path = '' as $$
declare
  doc public.legal_documents%rowtype;
begin
  select * into doc from public.legal_documents where id = p_document
    and doc_type = 'RIGHTS_DECLARATION' and status = 'PUBLISHED' for share;
  if not found or (p_version is not null and doc.version::text <> p_version) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_RIGHTS_DECLARATION');
  end if;
  if exists (select 1 from public.legal_documents newer where newer.doc_type = doc.doc_type
    and newer.locale = doc.locale and newer.status = 'PUBLISHED' and newer.version > doc.version) then
    perform public.raise_command_error('VALIDATION_ERROR','LEGAL_DOCUMENT_VERSION_OUTDATED');
  end if;
  if not command._portfolio_rights_accepted(p_actor,doc.id) then
    perform public.raise_command_error('VALIDATION_ERROR','RIGHTS_CONSENT_REQUIRED');
  end if;
  return doc.version::text;
end;
$$;

alter table private.portfolio_publish_operations alter column legal_id drop not null;

create or replace function command.portfolio_publish_prepare(req jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'portfolio.publish';
  r record;
  p jsonb := req->'payload';
  item public.portfolio_items%rowtype;
  asset public.media_assets%rowtype;
  op private.portfolio_publish_operations%rowtype;
  evidence public.rights_evidence%rowtype;
  legal_id uuid;
  legal_version text;
  versions uuid[] := '{}';
  fp text;
  max_bytes bigint;
  collaboration boolean := coalesce(p->>'source','SELF_DECLARATION') = 'COLLABORATION';
begin
  select * into r from command._collaboration_lifecycle_request(
    jsonb_set(req,'{payload}','{}',false),scope,array[]::text[],true);
  if jsonb_typeof(p) is distinct from 'object' or r.expected_version > 999999999
    or (p ? 'source' and coalesce(p->>'source','') not in ('COLLABORATION','SELF_DECLARATION'))
    or p->'photographer_rights_declared' is distinct from 'true'::jsonb then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_PUBLICATION');
  end if;
  if collaboration then
    if p - array['source','agreement_version_ids','photographer_rights_declared'] <> '{}'::jsonb then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_PUBLICATION');
    end if;
    versions := private.rights_uuid_list(p->'agreement_version_ids');
  else
    if p - array['source','legal_document_id','all_subjects_consented','photographer_rights_declared'] <> '{}'::jsonb
      or coalesce(p->>'legal_document_id','') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
      or p->'all_subjects_consented' is distinct from 'true'::jsonb then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_PUBLICATION');
    end if;
    legal_id := (p->>'legal_document_id')::uuid;
  end if;
  perform 1 from public.profiles where user_id = r.actor for no key update;
  perform pg_catalog.pg_advisory_xact_lock(73024002);
  perform command._assert_active_actor(r.actor);
  fp := encode(sha256(convert_to(jsonb_build_object('aggregate_id',req->'aggregate_id',
    'expected_version',req->'expected_version','payload',p)::text,'UTF8')),'hex');
  perform pg_advisory_xact_lock(hashtextextended(r.actor::text||r.replay_key::text,0));
  if exists (select 1 from private.portfolio_publish_operations x
    where x.actor_id = r.actor and x.idempotency_key = r.replay_key and x.fingerprint <> fp) then
    perform public.raise_command_error('VALIDATION_ERROR','IDEMPOTENCY_KEY_REUSED');
  end if;
  select x.* into op from private.portfolio_publish_operations x
  where x.actor_id = r.actor and x.idempotency_key = r.replay_key and x.state <> 'ABANDONED' for update;
  select * into item from public.portfolio_items where id = r.target_id for update;
  if not found then perform public.raise_command_error('NOT_FOUND','PORTFOLIO_NOT_FOUND'); end if;
  if not command._media_authorized(r.actor,'BRAND',item.brand_id) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_MANAGE_REQUIRED');
  end if;
  if op.state = 'COMMITTED' then
    if collaboration and (item.public_path is distinct from op.generation::text
      or item.publish_status <> 'PUBLISHED' or not private.collaboration_portfolio_allowed(item,versions)) then
      perform public.raise_command_error('CONTENT_RIGHTS_DENIED','COLLABORATION_RIGHTS_REQUIRED');
    end if;
    return jsonb_build_object('result',op.response);
  elsif op.state = 'COPYING' then
    perform public.raise_command_error('CONFLICT_RETRY','PUBLICATION_IN_PROGRESS');
  end if;
  if item.version <> r.expected_version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  if item.publish_status not in ('DRAFT','HIDDEN') then
    perform public.raise_command_error('ILLEGAL_TRANSITION','PORTFOLIO_NOT_PUBLISHABLE');
  end if;
  select * into asset from public.media_assets where id = item.media_asset_id and owner_type = 'BRAND'
    and owner_id = item.brand_id and status = 'READY' and bucket = 'private-media' for share;
  if not found then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA_ASSET'); end if;
  if private.portfolio_asset_blocked(asset.id) then
    perform public.raise_command_error('CONTENT_RIGHTS_DENIED','PORTFOLIO_ASSET_REMOVED');
  end if;
  if collaboration then
    if not private.collaboration_portfolio_allowed(item,versions) then
      perform public.raise_command_error('CONTENT_RIGHTS_DENIED','COLLABORATION_RIGHTS_REQUIRED');
    end if;
  else
    if item.source <> 'SELF_OWNED' or exists (
      select 1 from private.collaboration_media_subjects m where m.media_asset_id = asset.id
    ) then
      perform public.raise_command_error('CONTENT_RIGHTS_DENIED','COLLABORATION_RIGHTS_REQUIRED');
    end if;
    legal_version := private.require_portfolio_declaration(r.actor,legal_id);
  end if;
  perform 1 from public.brands where id = item.brand_id for update;
  perform command._check_quota(item.brand_id,'portfolio_published_max',(
    select count(*) from public.portfolio_items where brand_id = item.brand_id and publish_status = 'PUBLISHED'));
  insert into public.rights_evidence(portfolio_item_id,kind,declaration_doc_version,agreement_version_ids,
    all_subjects_consented,photographer_rights_declared,created_by)
  values(item.id,case when collaboration then 'AGREEMENT_RIGHTS' else 'SELF_DECLARATION' end,
    legal_version,versions,true,true,r.actor) returning * into evidence;
  insert into private.portfolio_publish_operations(actor_id,idempotency_key,fingerprint,request_id,item_id,
    expected_version,asset_id,asset_hash,asset_full,asset_thumb,asset_mime,evidence_id,legal_id)
  values (r.actor,r.replay_key,fp,r.request_id,item.id,item.version,asset.id,asset.content_hash,asset.path_full,
    asset.path_thumb,asset.mime,evidence.id,legal_id) returning * into op;
  select min(file_size_limit) into max_bytes from storage.buckets where id in ('private-media','public-portfolio');
  if max_bytes is null or max_bytes<1 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA_LIMIT'); end if;
  return jsonb_build_object('operationId',op.id,'publicationKey',op.generation,'bucket',asset.bucket,
    'fullPath',asset.path_full,'thumbPath',asset.path_thumb,'mime',asset.mime,'maxBytes',max_bytes,'contentHash',asset.content_hash);
end;
$$;

create or replace function command.portfolio_publish_commit(p_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := command._require_authenticated_actor('portfolio.publish');
  op private.portfolio_publish_operations%rowtype;
  item public.portfolio_items%rowtype;
  evidence public.rights_evidence%rowtype;
  aid uuid;
  result jsonb;
begin
  perform 1 from public.profiles where user_id = actor for no key update;
  perform pg_catalog.pg_advisory_xact_lock(73024002);
  perform command._assert_active_actor(actor);
  select * into op from private.portfolio_publish_operations where id = p_id and actor_id = actor for update;
  if not found then perform public.raise_command_error('NOT_FOUND','PUBLICATION_NOT_FOUND'); end if;
  select * into item from public.portfolio_items where id = op.item_id for update;
  if not command._media_authorized(actor,'BRAND',item.brand_id) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','MEDIA_MANAGE_REQUIRED');
  end if;
  if op.state = 'COMMITTED' and op.legal_id is not null then return op.response; end if;
  select * into evidence from public.rights_evidence where id = op.evidence_id and portfolio_item_id = item.id for share;
  if not found or not private.portfolio_evidence_valid(item,evidence) then
    if op.legal_id is not null and not private.portfolio_asset_blocked(item.media_asset_id)
      and item.source = 'SELF_OWNED' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_RIGHTS_DECLARATION');
    end if;
    perform public.raise_command_error('CONTENT_RIGHTS_DENIED','COLLABORATION_RIGHTS_REQUIRED');
  end if;
  if op.state = 'COMMITTED' then
    if item.public_path is distinct from op.generation::text or item.publish_status <> 'PUBLISHED' then
      perform public.raise_command_error('CONTENT_RIGHTS_DENIED','COLLABORATION_RIGHTS_REQUIRED');
    end if;
    return op.response;
  end if;
  if op.state <> 'COPYING' or op.expires_at <= clock_timestamp() then
    perform public.raise_command_error('CONFLICT_RETRY','PUBLICATION_EXPIRED');
  end if;
  if item.version <> op.expected_version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  if item.publish_status not in ('DRAFT','HIDDEN') then
    perform public.raise_command_error('ILLEGAL_TRANSITION','PORTFOLIO_NOT_PUBLISHABLE');
  end if;
  perform 1 from public.media_assets where id = item.media_asset_id and id = op.asset_id
    and content_hash is not distinct from op.asset_hash and path_full = op.asset_full and path_thumb = op.asset_thumb
    and mime = op.asset_mime and owner_type = 'BRAND' and owner_id = item.brand_id and bucket = 'private-media'
    and status = 'READY' for share;
  if not found then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEDIA_ASSET'); end if;
  if evidence.kind = 'SELF_DECLARATION' then
    perform private.require_portfolio_declaration(actor,op.legal_id,evidence.declaration_doc_version);
  end if;
  perform 1 from public.brands where id = item.brand_id for update;
  perform command._check_quota(item.brand_id,'portfolio_published_max',(
    select count(*) from public.portfolio_items where brand_id = item.brand_id and publish_status = 'PUBLISHED'));
  update public.portfolio_items set rights_evidence_id = op.evidence_id,public_path = op.generation::text,
    publish_status = 'PUBLISHED',published_at = clock_timestamp(),version = version + 1
  where id = item.id returning * into item;
  aid := command._audit(op.request_id,actor,'USER','portfolio.publish','portfolio_item',item.id,null,null,null,
    jsonb_build_object('brand_id',item.brand_id,'state',item.publish_status,'version',item.version,'source',item.source));
  result := jsonb_build_object('request_id',op.request_id,'entity_id',item.id,'state',item.publish_status,
    'version',item.version,'next_action',null,'audit_event_id',aid);
  update private.portfolio_publish_operations set state = 'COMMITTED',response = result where id = op.id;
  return result;
end;
$$;

revoke all on function private.portfolio_evidence_valid(public.portfolio_items,public.rights_evidence),
  private.require_portfolio_declaration(uuid,uuid,text)
from public,anon,authenticated,service_role,edge_command;

create or replace function private.refresh_portfolio_projection() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  -- Rebuild in the source transaction, including eligibility changes in related rows.
  delete from public.public_portfolio_projection;
  insert into public.public_portfolio_projection (id, brand_id, title, caption, category_id, public_path, sort, published_at, linked_services, bookable_now)
  select p.id, p.brand_id, p.title, p.caption, p.category_id, p.public_path, p.sort, p.published_at,
    connected.services, connected.services <> '[]'::jsonb
  from public.portfolio_items p join public.brands br on br.id = p.brand_id
  join public.media_assets a on a.id = p.media_asset_id and a.owner_type = 'BRAND' and a.owner_id = p.brand_id and a.status = 'READY'
  join public.rights_evidence r on r.id = p.rights_evidence_id and r.portfolio_item_id = p.id
  cross join lateral (
    select coalesce(jsonb_agg(jsonb_build_object('id', s.service_id, 'name', s.name, 'branch_ids', s.branch_ids)
      order by s.service_id), '[]'::jsonb) as services
    from (
      select bs.service_id, bs.name, jsonb_agg(distinct bs.branch_id order by bs.branch_id) as branch_ids
      from public.portfolio_service_links link
      join public.public_service_projection bs on bs.id = link.branch_service_id and bs.brand_id = p.brand_id
      where link.portfolio_item_id = p.id
      group by bs.service_id, bs.name
    ) s
  ) connected
  where p.publish_status = 'PUBLISHED' and br.brand_status = 'PUBLISHED' and p.public_path is not null
    and private.portfolio_evidence_valid(p,r);
  return null;
end $$;

create or replace function command.portfolio_cleanup_pending(p_limit integer) returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 perform command._require_portfolio_cleanup_job();
 if p_limit is null or p_limit<1 or p_limit>100 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_CLEANUP_LIMIT'); end if;
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 update public.portfolio_items p set publish_status='HIDDEN',version=p.version+1
 where p.id in (
   select i.id from public.portfolio_items i join public.rights_evidence e on e.id=i.rights_evidence_id
   where i.source='COLLABORATION' and i.publish_status='PUBLISHED' and not private.portfolio_evidence_valid(i,e)
   order by i.id limit p_limit
 );
 with abandoned as (update private.portfolio_publish_operations set state='ABANDONED' where state='COPYING' and expires_at < now() returning generation) insert into private.portfolio_publication_cleanup(public_path) select generation::text from abandoned on conflict do nothing;
 select coalesce(jsonb_agg(public_path order by enqueued_at,public_path),'[]'::jsonb) into result from (
  select public_path,enqueued_at from private.portfolio_publication_cleanup where completed_at is null order by enqueued_at,public_path limit p_limit
 ) q;
 return result;
end $$;
