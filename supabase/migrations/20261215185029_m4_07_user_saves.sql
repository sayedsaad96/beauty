create table public.user_saves (
  user_id uuid not null references auth.users(id) on delete cascade,
  target_type text not null check (target_type in ('BRAND', 'LOOK')),
  target_id uuid not null,
  created_at timestamptz not null default now(),
  primary key (user_id, target_type, target_id)
);

alter table public.user_saves enable row level security;
revoke all on public.user_saves from public, anon, authenticated, service_role, edge_command;
grant select on public.user_saves to authenticated;
create policy user_saves_read_own on public.user_saves for select to authenticated
  using (user_id = (select auth.uid()) and (select authz.auth_is_active()));

create view public.v_my_saves with (security_invoker = true) as
select s.target_type, s.target_id, s.created_at,
  (b.id is not null or l.id is not null) as available,
  coalesce(b.id, l.brand_id) as brand_id,
  b.slug as brand_slug, b.brand_type, b.name as brand_name, b.logo_public_path,
  l.title as look_title, l.public_path as look_public_path, l.bookable_now, l.linked_services
from public.user_saves s
left join public.v_public_brands b on s.target_type = 'BRAND' and b.id = s.target_id
left join public.v_public_portfolio l on s.target_type = 'LOOK' and l.id = s.target_id;

revoke all on public.v_my_saves from public, anon, authenticated, service_role, edge_command;
grant select on public.v_my_saves to authenticated;

create function command.save_item_tx(p_request jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  scope constant text := 'portfolio.save';
  actor uuid := command._require_authenticated_actor(scope);
  fields constant text[] := array['command', 'request_id', 'idempotency_key', 'aggregate_id', 'expected_version', 'payload'];
  payload_fields constant text[] := array['target_type', 'target_id', 'saved'];
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  payload jsonb := p_request->'payload';
  target_kind text := payload->>'target_type';
  target uuid;
  desired boolean;
  request_id uuid;
  idem_key uuid;
  audit_id uuid;
  result jsonb;
begin
  if jsonb_typeof(p_request) is distinct from 'object' or not (p_request ?& fields)
    or p_request - fields <> '{}'::jsonb or p_request->>'command' is distinct from scope
    or coalesce(p_request->>'request_id', '') !~* uuid_pattern
    or coalesce(p_request->>'idempotency_key', '') !~* uuid_pattern
    or p_request->'aggregate_id' is distinct from 'null'::jsonb
    or p_request->'expected_version' is distinct from 'null'::jsonb
    or jsonb_typeof(payload) is distinct from 'object' or not (payload ?& payload_fields)
    or payload - payload_fields <> '{}'::jsonb
    or coalesce(target_kind, '') not in ('BRAND', 'LOOK')
    or coalesce(payload->>'target_id', '') !~* uuid_pattern
    or jsonb_typeof(payload->'saved') is distinct from 'boolean' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_SAVE_REQUEST');
  end if;

  request_id := (p_request->>'request_id')::uuid;
  idem_key := (p_request->>'idempotency_key')::uuid;
  target := (payload->>'target_id')::uuid;
  desired := (payload->>'saved')::boolean;

  perform 1 from public.profiles where user_id = actor for no key update;
  perform command._assert_active_actor(actor);
  result := command._idempotency_begin(actor, scope, idem_key,
    encode(sha256(convert_to(jsonb_build_array(target_kind, target, desired)::text, 'UTF8')), 'hex'));
  if result is not null then return result; end if;
  perform command._rate_limit(scope || ':' || actor::text, 60, 60);

  if desired then
    if not (
      (target_kind = 'BRAND' and exists (select 1 from public.v_public_brands where id = target))
      or (target_kind = 'LOOK' and exists (select 1 from public.v_public_portfolio where id = target))
    ) then
      perform public.raise_command_error('NOT_FOUND', 'SAVE_TARGET_NOT_FOUND');
    end if;

    insert into public.user_saves (user_id, target_type, target_id)
    values (actor, target_kind, target)
    on conflict do nothing;
  else
    -- Retain the remove action even after the target has lost publication.
    delete from public.user_saves where user_id = actor and target_type = target_kind and target_id = target;
  end if;

  audit_id := command._audit(request_id, actor, 'USER', scope, 'user_save', target,
    null, null, null, jsonb_build_object('target_type', target_kind, 'saved', desired));
  result := jsonb_build_object('request_id', request_id, 'entity_id', target,
    'state', case when desired then 'SAVED' else 'UNSAVED' end, 'version', 1,
    'next_action', null, 'audit_event_id', audit_id);
  perform command._idempotency_end(actor, scope, idem_key, result);
  return result;
end;
$$;

revoke all on function command.save_item_tx(jsonb) from public, anon, authenticated, service_role, edge_command;
grant execute on function command.save_item_tx(jsonb) to edge_command;
