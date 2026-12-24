alter table public.brand_memberships alter column user_id drop not null;
alter table public.brand_memberships add constraint brand_membership_user_required check (user_id is not null or (member_role='MANAGER' and status in ('INVITED','REVOKED')));
create unique index brand_invite_token_unique on public.brand_memberships(invite_token_hash) where invite_token_hash is not null;
create table private.brand_invite_secret (singleton boolean primary key default true check(singleton), secret bytea not null);
insert into private.brand_invite_secret(secret) values (extensions.gen_random_bytes(32));
revoke all on private.brand_invite_secret from public,anon,authenticated,service_role,edge_command;
create function private.brand_invite_token(p_id uuid) returns text language sql stable set search_path='' as $$
 select encode(extensions.hmac(convert_to('brand-invite:'||p_id::text,'UTF8'),secret,'sha256'),'hex') from private.brand_invite_secret where singleton
$$;
revoke all on function private.brand_invite_token(uuid) from public,anon,authenticated,service_role,edge_command;
create function command._execute_team_command(req jsonb, scope text) returns jsonb language plpgsql set search_path='' as $$
declare
 actor uuid := command._require_authenticated_actor(scope); p jsonb := req->'payload'; brand uuid; target uuid; rid uuid; idem uuid; result jsonb; aid uuid; token text; m public.brand_memberships%rowtype; perm text;
 re constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
 if jsonb_typeof(req) is distinct from 'object' or not (req ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload']) or req - array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'] <> '{}'::jsonb or req->>'command' is distinct from scope or coalesce(req->>'request_id','') !~* re or coalesce(req->>'idempotency_key','') !~* re or jsonb_typeof(req->'expected_version') is distinct from 'null' or jsonb_typeof(p) is distinct from 'object' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE'); end if;
 if scope='brand.acceptInvite' then
  if jsonb_typeof(req->'aggregate_id') is distinct from 'null' or p - array['token'] <> '{}'::jsonb or coalesce(p->>'token','') !~ '^[0-9a-f]{64}$' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_INVITE'); end if;
 elsif scope in ('brand.inviteMember','brand.setMemberAccess','brand.revokeMember') then
  if coalesce(req->>'aggregate_id','') !~* re then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRAND'); end if;
  brand:=(req->>'aggregate_id')::uuid;
  if scope='brand.inviteMember' and p <> '{}'::jsonb then perform public.raise_command_error('VALIDATION_ERROR','INVALID_INVITE'); end if;
  if scope='brand.revokeMember' and (not (p ? 'membership_id') or p - array['membership_id'] <> '{}'::jsonb or coalesce(p->>'membership_id','') !~* re) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEMBER'); end if;
  if scope='brand.setMemberAccess' and (not (p ?& array['membership_id','branch_id','permissions']) or p - array['membership_id','branch_id','permissions'] <> '{}'::jsonb or coalesce(p->>'membership_id','') !~* re or coalesce(p->>'branch_id','') !~* re or jsonb_typeof(p->'permissions') is distinct from 'array') then perform public.raise_command_error('VALIDATION_ERROR','INVALID_MEMBER_ACCESS'); end if;
 else perform public.raise_command_error('FORBIDDEN_SCOPE','BRAND_COMMAND_NOT_ALLOWED'); end if;
 rid:=(req->>'request_id')::uuid; idem:=(req->>'idempotency_key')::uuid;
 result:=command._idempotency_begin(actor,scope,idem,encode(sha256(convert_to(jsonb_build_object('aggregate_id',req->'aggregate_id','payload',p)::text,'UTF8')),'hex'));
 perform 1 from public.profiles pr join auth.users u on u.id=pr.user_id where pr.user_id=actor and u.deleted_at is null for no key update of pr;
 if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','ACTOR_INACTIVE'); end if;
 perform command._assert_active_actor(actor);
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 if scope<>'brand.acceptInvite' then
  perform 1 from public.brand_memberships where brand_id=brand and user_id=actor and member_role='OWNER' and status='ACTIVE' for share;
  if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','BRAND_OWNER_REQUIRED'); end if;
 end if;
 if result is not null then
  if scope='brand.inviteMember' then
   select * into m from public.brand_memberships where id=(result->>'entity_id')::uuid and brand_id=brand and status='INVITED' and invite_expires_at>now();
   if not found then perform public.raise_command_error('ILLEGAL_TRANSITION','INVITE_UNAVAILABLE'); end if;
   return jsonb_set(result,'{next_action}',to_jsonb(private.brand_invite_token(m.id)));
  elsif scope='brand.acceptInvite' then
   perform 1 from public.brand_memberships where id=(result->>'entity_id')::uuid and user_id=actor and status='ACTIVE';
   if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','MEMBER_INACTIVE'); end if;
  end if;
  return result;
 end if;
 perform command._rate_limit(scope||':'||actor::text,60,60);
 if scope='brand.inviteMember' then
  perform 1 from public.brands where id=brand for update;
  if not found then perform public.raise_command_error('NOT_FOUND','BRAND_NOT_FOUND'); end if;
  perform command._check_quota(brand,'managers_max',(select count(*) from public.brand_memberships where brand_id=brand and member_role='MANAGER' and (status='ACTIVE' or (status='INVITED' and invite_expires_at>now()))));
  target:=gen_random_uuid(); token:=private.brand_invite_token(target);
  insert into public.brand_memberships(id,brand_id,user_id,member_role,status,invited_by,invite_token_hash,invite_expires_at) values(target,brand,null,'MANAGER','INVITED',actor,encode(sha256(convert_to(token,'UTF8')),'hex'),now()+interval '7 days') returning * into m;
 elsif scope='brand.acceptInvite' then
  select * into m from public.brand_memberships where invite_token_hash=encode(sha256(convert_to(p->>'token','UTF8')),'hex') for update;
  if not found or m.status<>'INVITED' or m.invite_expires_at<=now() then perform public.raise_command_error('ILLEGAL_TRANSITION','INVITE_UNAVAILABLE'); end if;
  if exists(select 1 from public.brand_memberships where brand_id=m.brand_id and user_id=actor and status<>'REVOKED') then perform public.raise_command_error('ILLEGAL_TRANSITION','MEMBERSHIP_EXISTS'); end if;
  -- Preserve the old audit-linked row while freeing the user binding for a new invite.
  update public.brand_memberships set user_id=null where brand_id=m.brand_id and user_id=actor and member_role='MANAGER' and status='REVOKED';
  update public.brand_memberships set user_id=actor,status='ACTIVE',accepted_at=now(),invite_token_hash=null where id=m.id returning * into m;
  insert into public.user_roles(user_id,role,source) values(actor,'BRAND_MEMBER','brand.acceptInvite') on conflict do nothing;
 else
  select * into m from public.brand_memberships where id=(p->>'membership_id')::uuid and brand_id=brand for update;
  if not found or m.member_role<>'MANAGER' then perform public.raise_command_error('NOT_FOUND','MEMBER_NOT_FOUND'); end if;
  if m.user_id=actor then perform public.raise_command_error('FORBIDDEN_SCOPE','SELF_ACCESS_FORBIDDEN'); end if;
  if scope='brand.revokeMember' then
   if m.status='REVOKED' then perform public.raise_command_error('ILLEGAL_TRANSITION','MEMBER_REVOKED'); end if;
   update public.brand_memberships set status='REVOKED',invite_token_hash=null where id=m.id returning * into m;
   delete from public.branch_permissions where membership_id=m.id;
  else
   if m.status<>'ACTIVE' then perform public.raise_command_error('ILLEGAL_TRANSITION','MEMBER_INACTIVE'); end if;
   perform 1 from public.branches where id=(p->>'branch_id')::uuid and brand_id=brand and status='ACTIVE' for share;
   if not found then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRANCH'); end if;
   if exists(select 1 from jsonb_array_elements(p->'permissions') x where jsonb_typeof(x)<>'string' or not (x#>>'{}'=any(enum_range(null::public.brand_permission)::text[]))) or (select count(*)<>count(distinct x) from jsonb_array_elements_text(p->'permissions') x) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_PERMISSIONS'); end if;
   delete from public.branch_permissions where membership_id=m.id and branch_id=(p->>'branch_id')::uuid;
   for perm in select jsonb_array_elements_text(p->'permissions') loop insert into public.branch_permissions(membership_id,branch_id,permission) values(m.id,(p->>'branch_id')::uuid,perm::public.brand_permission); end loop;
  end if;
 end if;
 aid:=command._audit(rid,actor,'USER',scope,'brand_membership',m.id,null,null,null,jsonb_build_object('brand_id',m.brand_id,'status',m.status,'branch_id',p->>'branch_id','permissions',p->'permissions'));
 result:=jsonb_build_object('request_id',rid,'entity_id',m.id,'state',m.status,'version',1,'next_action',null,'audit_event_id',aid);
 perform command._idempotency_end(actor,scope,idem,result);
 if scope='brand.inviteMember' then return jsonb_set(result,'{next_action}',to_jsonb(token)); end if;
 return result;
end $$;
create function command.brand_invite_member(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._execute_team_command($1,'brand.inviteMember') $$;
create function command.brand_accept_invite(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._execute_team_command($1,'brand.acceptInvite') $$;
create function command.brand_set_member_access(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._execute_team_command($1,'brand.setMemberAccess') $$;
create function command.brand_revoke_member(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._execute_team_command($1,'brand.revokeMember') $$;
revoke all on function command._execute_team_command(jsonb,text),command.brand_invite_member(jsonb),command.brand_accept_invite(jsonb),command.brand_set_member_access(jsonb),command.brand_revoke_member(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.brand_invite_member(jsonb),command.brand_accept_invite(jsonb),command.brand_set_member_access(jsonb),command.brand_revoke_member(jsonb) to edge_command;

-- Resolve manager branch grants against live branch ownership and status on every read.
create or replace function authz.auth_brand_can(p_brand_id uuid,p_branch_id uuid,p_permission text)
returns boolean language sql stable security definer set search_path='' as $$
 select p_permission=any(enum_range(null::public.brand_permission)::text[]) and exists (
  select 1 from public.brand_memberships m where m.brand_id=p_brand_id and m.user_id=(select auth.uid()) and m.status='ACTIVE' and (select authz.auth_is_active())
   and (m.member_role='OWNER' or ((p_branch_id is null or exists(select 1 from public.branches b where b.id=p_branch_id and b.brand_id=p_brand_id and b.status='ACTIVE'))
    and exists(select 1 from public.branch_permissions bp where bp.membership_id=m.id and bp.permission::text=p_permission and (bp.branch_id is null or bp.branch_id=p_branch_id))))
 );
$$;

