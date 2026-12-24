alter table public.campaign_invites
  add column version integer not null default 1 check (version>0),
  add column created_at timestamptz not null default now(),
  add column revoked_at timestamptz;

create index founder_invites_batch_idx on public.campaign_invites(invitation_batch_id,campaign_id,target_role);
create index promotion_grants_invite_claim_idx on public.promotion_grants(invite_claim_id)
  where invite_claim_id is not null;

create function private.founder_phone_verified(p_actor uuid)
returns boolean language sql stable set search_path='' as $$
  select exists(select 1 from auth.users u where u.id=p_actor and u.deleted_at is null
    and u.phone_confirmed_at is not null and nullif(btrim(u.phone),'') is not null);
$$;

-- M8-07 already emits the matching outbox events from these same transitions.
create function private.record_founder_attribution()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  insert into public.campaign_attributions(claim_id,event,occurred_at)
  values (new.id,case when tg_op='INSERT' then 'CLAIMED' else 'ACTIVATED' end,
    case when tg_op='INSERT' then new.claimed_at else new.activated_at end);
  return new;
end;
$$;
create trigger founder_claim_attribution after insert on public.campaign_invite_claims
for each row execute function private.record_founder_attribution();
create trigger founder_activation_attribution after update of activated_at on public.campaign_invite_claims
for each row when (new.activated_at is not null and old.activated_at is null)
execute function private.record_founder_attribution();

create function private.activate_founder_claims(p_actor uuid,p_role text,p_brand uuid)
returns void language sql set search_path='' as $$
  update public.campaign_invite_claims c set activated_at=greatest(c.claimed_at,clock_timestamp()),brand_id=p_brand
  from public.campaign_invites i
  where c.user_id=p_actor and c.invite_id=i.id and i.target_role=p_role and c.activated_at is null
    and private.founder_phone_verified(p_actor)
    and exists(select 1 from public.profiles p where p.user_id=p_actor and p.account_status='ACTIVE')
    and not command._account_scope_restricted(p_actor,'ACCOUNT',clock_timestamp());
$$;

create function private.activate_founder_on_brand_publication()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  perform private.activate_founder_claims(m.user_id,new.brand_type::text,new.id)
  from public.brand_memberships m where m.brand_id=new.id and m.member_role='OWNER' and m.status='ACTIVE';
  return null;
end;
$$;
create trigger founder_brand_activation after update of brand_status on public.brands
for each row when (new.brand_status='PUBLISHED' and old.brand_status<>'PUBLISHED')
execute function private.activate_founder_on_brand_publication();

create function private.activate_founder_on_brand_ownership()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  perform private.activate_founder_claims(new.user_id,b.brand_type::text,b.id)
  from public.brands b where b.id=new.brand_id and b.brand_status='PUBLISHED';
  return null;
end;
$$;
create trigger founder_brand_owner_activation after insert or update of member_role,status on public.brand_memberships
for each row when (new.member_role='OWNER' and new.status='ACTIVE')
execute function private.activate_founder_on_brand_ownership();

create function private.activate_founder_on_model_registration()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  perform private.activate_founder_claims(new.user_id,'MODEL',null);
  return null;
end;
$$;
create trigger founder_model_activation after insert or update of status on public.model_profiles
for each row when (new.status='ACTIVE') execute function private.activate_founder_on_model_registration();
revoke all on function private.founder_phone_verified(uuid),private.record_founder_attribution(),
  private.activate_founder_claims(uuid,text,uuid),private.activate_founder_on_brand_publication(),private.activate_founder_on_brand_ownership(),
  private.activate_founder_on_model_registration() from public,anon,authenticated,service_role,edge_command;

create function authz._admin_founder_invites()
returns table(id uuid,code_hint text,invitation_batch_id uuid,campaign_id uuid,target_role text,
  seat_limit integer,seats_claimed integer,expires_at timestamptz,invite_status public.invite_status,
  created_at timestamptz,revoked_at timestamptz,version integer,claimed bigint,activated bigint,granted bigint)
language sql stable security definer set search_path='' as $$
  select i.id,i.code_hint,i.invitation_batch_id,i.campaign_id,i.target_role,i.seat_limit,i.seats_claimed,i.expires_at,
    case when i.invite_status='REVOKED' then 'REVOKED'::public.invite_status
      when i.expires_at<=statement_timestamp() then 'EXPIRED' else i.invite_status end,
    i.created_at,i.revoked_at,i.version,stats.claimed,stats.activated,stats.granted
  from public.campaign_invites i
  cross join lateral (
    select count(*) as claimed,count(*) filter (where c.activated_at is not null) as activated,
      count(*) filter (where exists(select 1 from public.promotion_grants g where g.invite_claim_id=c.id)) as granted
    from public.campaign_invite_claims c where c.invite_id=i.id
  ) stats
  where (select authz.auth_admin_can('INVITES_MANAGE') and authz.auth_is_active());
$$;
create view public.v_admin_founder_invites with (security_invoker=true) as select * from authz._admin_founder_invites();
create view public.v_admin_founder_batches with (security_invoker=true) as
select i.invitation_batch_id,i.campaign_id,i.target_role,count(*) as issued,
  sum(i.claimed)::bigint as claimed,sum(i.activated)::bigint as activated,sum(i.granted)::bigint as granted,
  count(*) filter (where i.invite_status='EXPIRED') as expired
from public.v_admin_founder_invites i group by i.invitation_batch_id,i.campaign_id,i.target_role;
revoke all on function authz._admin_founder_invites() from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_founder_invites() to authenticated;
revoke all on public.v_admin_founder_invites,public.v_admin_founder_batches from public,anon,authenticated,service_role,edge_command;
grant select on public.v_admin_founder_invites,public.v_admin_founder_batches to authenticated;

create function command.admin_issue_founder_invite(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  scope constant text := 'admin.issueFounderInvite';
  actor uuid := command._require_admin(scope,'INVITES_MANAGE',true);
  p jsonb := req->'payload';
  rid uuid;
  idem uuid;
  batch uuid;
  campaign uuid;
  seat_count integer;
  deadline timestamptz;
  code text;
  inv public.campaign_invites%rowtype;
  audit_id uuid;
  result jsonb;
begin
  if req->>'command' is distinct from scope or req->'aggregate_id' is distinct from 'null'::jsonb
    or req->'expected_version' is distinct from 'null'::jsonb or jsonb_typeof(p) is distinct from 'object'
    or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or p-array['seat_limit','expires_at','invitation_batch_id','campaign_id','target_role']<>'{}'
    or jsonb_typeof(p->'seat_limit') is distinct from 'number' or p->>'seat_limit' !~ '^[1-9][0-9]{0,9}$'
    or jsonb_typeof(p->'expires_at') is distinct from 'string'
    or p->>'expires_at' !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}([.][0-9]{1,6})?(Z|[+-][0-9]{2}:[0-9]{2})$'
    or coalesce(p->>'target_role','') not in ('MAKEUP_ARTIST','BEAUTY_CENTER','MODEL') then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_FOUNDER_INVITE');
  end if;
  rid := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  batch := (p->>'invitation_batch_id')::uuid;
  campaign := (p->>'campaign_id')::uuid;
  seat_count := (p->>'seat_limit')::integer;
  deadline := (p->>'expires_at')::timestamptz;
  if num_nonnulls(batch,campaign)=0 then perform public.raise_command_error('VALIDATION_ERROR','FOUNDER_BATCH_OR_CAMPAIGN_REQUIRED'); end if;
  result := command._idempotency_begin(actor,scope,idem,encode(sha256(convert_to(p::text,'UTF8')),'hex'));
  if result is not null then return result; end if;
  if not isfinite(deadline) or deadline<=clock_timestamp() then
    perform public.raise_command_error('VALIDATION_ERROR','FOUNDER_EXPIRY_MUST_BE_FUTURE');
  end if;

  code := upper(encode(extensions.gen_random_bytes(16),'hex'));
  insert into public.campaign_invites(code_hash,code_hint,invitation_batch_id,campaign_id,target_role,seat_limit,expires_at,created_by)
  values (encode(sha256(convert_to(code,'UTF8')),'hex'),right(code,4),batch,campaign,p->>'target_role',seat_count,deadline,actor)
  returning * into inv;
  audit_id := command._audit(rid,actor,'ADMIN',scope,'campaign_invite',inv.id,null,null,null,
    jsonb_strip_nulls(jsonb_build_object('state',inv.invite_status,'version',inv.version,'expires_at',deadline,
      'seat_limit',seat_count,'invitation_batch_id',batch,'campaign_id',campaign,'target_role',inv.target_role)));
  result := jsonb_build_object('request_id',rid,'entity_id',inv.id,'state','ACTIVE','version',inv.version,
    'next_action',null,'audit_event_id',audit_id);
  -- Retries recover the issued invite identity. The code is never persisted in a receipt.
  perform command._idempotency_end(actor,scope,idem,result);
  return result || jsonb_build_object('next_action',jsonb_build_object('code',code)::text);
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_FOUNDER_INVITE');
  return null;
end;
$$;

create function command.admin_revoke_founder_invite(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  scope constant text := 'admin.revokeFounderInvite';
  actor uuid := command._require_admin(scope,'INVITES_MANAGE',true);
  p jsonb := req->'payload';
  reason text := btrim(p->>'reason_text');
  rid uuid;
  idem uuid;
  target uuid;
  expected integer;
  inv public.campaign_invites%rowtype;
  audit_id uuid;
  result jsonb;
begin
  if req->>'command' is distinct from scope or jsonb_typeof(p) is distinct from 'object'
    or jsonb_typeof(req->'aggregate_id') is distinct from 'string'
    or jsonb_typeof(req->'expected_version') is distinct from 'number' or req->>'expected_version' !~ '^[1-9][0-9]{0,9}$'
    or jsonb_typeof(req->'request_id') is distinct from 'string' or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or p-'reason_text'<>'{}' or jsonb_typeof(p->'reason_text') is distinct from 'string' or char_length(reason) not between 1 and 500 then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_FOUNDER_REVOCATION');
  end if;
  rid := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  target := (req->>'aggregate_id')::uuid;
  expected := (req->>'expected_version')::integer;
  result := command._idempotency_begin(actor,scope,idem,encode(sha256(
    convert_to(jsonb_build_array(target,expected,p)::text,'UTF8')),'hex'));
  if result is not null then return result; end if;
  select * into inv from public.campaign_invites i where i.id=target for update;
  if not found then perform public.raise_command_error('NOT_FOUND','FOUNDER_INVITE_NOT_FOUND'); end if;
  if inv.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  if inv.invite_status='REVOKED' then perform public.raise_command_error('ILLEGAL_TRANSITION','FOUNDER_INVITE_REVOKED'); end if;
  update public.campaign_invites i set invite_status='REVOKED',revoked_at=clock_timestamp(),version=i.version+1 where i.id=target;
  audit_id := command._audit(rid,actor,'ADMIN',scope,'campaign_invite',target,null,
    regexp_replace(reason,'[0-9A-Fa-f]{32}','[redacted]','g'),jsonb_build_object('state',inv.invite_status,'version',inv.version),
    jsonb_build_object('state','REVOKED','version',inv.version+1,'seats_claimed',inv.seats_claimed));
  result := jsonb_build_object('request_id',rid,'entity_id',target,'state','REVOKED','version',inv.version+1,
    'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_FOUNDER_REVOCATION');
  return null;
end;
$$;

create function private.founder_claim_error(p_code text,p_message text)
returns jsonb language sql immutable set search_path='' as $$
  select jsonb_build_object('error',jsonb_build_object('code',p_code,'message_key',p_message,'retryable',false));
$$;

create function command.founder_claim_invite(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  scope constant text := 'founder.claimInvite';
  actor uuid := command._require_authenticated_actor(scope);
  p jsonb := req->'payload';
  role_name text := p->>'target_role';
  code text := upper(regexp_replace(p->>'code','^[[:space:]]+|[[:space:]]+$','','g'));
  rid uuid;
  idem uuid;
  token_hash text;
  inv public.campaign_invites%rowtype;
  claim public.campaign_invite_claims%rowtype;
  brand public.brands%rowtype;
  checked_at timestamptz;
  audit_id uuid;
  result jsonb;
begin
  if req->>'command' is distinct from scope or req->'aggregate_id' is distinct from 'null'::jsonb
    or req->'expected_version' is distinct from 'null'::jsonb or jsonb_typeof(p) is distinct from 'object'
    or jsonb_typeof(req->'request_id') is distinct from 'string' or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or p-array['code','target_role']<>'{}' or jsonb_typeof(p->'code') is distinct from 'string'
    or coalesce(code,'') !~ '^[0-9A-F]{32}$' or coalesce(role_name,'') not in ('MAKEUP_ARTIST','BEAUTY_CENTER','MODEL') then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_FOUNDER_CLAIM');
  end if;
  rid := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  token_hash := encode(sha256(convert_to(code,'UTF8')),'hex');
  result := command._idempotency_begin(actor,scope,idem,encode(sha256(
    convert_to(jsonb_build_array(token_hash,role_name)::text,'UTF8')),'hex'));
  perform 1 from public.profiles where user_id=actor for no key update;
  perform command._assert_active_actor(actor);
  if not private.founder_phone_verified(actor) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','FOUNDER_PHONE_VERIFICATION_REQUIRED');
  end if;
  if result is not null then return result; end if;

  -- Match brand publishing's profile/portfolio lock order. The invite row is
  -- the exclusive lock for the seat counter and for revocation.
  perform pg_advisory_xact_lock_shared(73024002);
  select * into inv from public.campaign_invites i where i.code_hash=token_hash for update;
  if not found then
    perform command._rate_limit(scope||':'||actor::text,60,10);
    result := private.founder_claim_error('NOT_FOUND','FOUNDER_INVITE_NOT_FOUND');
  else
    select * into claim from public.campaign_invite_claims c where c.invite_id=inv.id and c.user_id=actor;
    checked_at := clock_timestamp();
    if inv.target_role<>role_name then
      result := private.founder_claim_error('FORBIDDEN_SCOPE','FOUNDER_INVITE_ROLE_MISMATCH');
    elsif claim.id is null then
      if inv.invite_status='REVOKED' then
        result := private.founder_claim_error('ILLEGAL_TRANSITION','FOUNDER_INVITE_REVOKED');
      elsif inv.expires_at<=checked_at or inv.invite_status='EXPIRED' then
        result := private.founder_claim_error('ILLEGAL_TRANSITION','FOUNDER_INVITE_EXPIRED');
      elsif inv.seats_claimed>=inv.seat_limit or inv.invite_status='EXHAUSTED' then
        result := private.founder_claim_error('SLOT_UNAVAILABLE','FOUNDER_INVITE_EXHAUSTED');
      else
        if role_name<>'MODEL' then
          select b.* into brand from public.brands b join public.brand_memberships m on m.brand_id=b.id
          where m.user_id=actor and m.member_role='OWNER' and m.status='ACTIVE';
        end if;
        if brand.id is not null and brand.brand_type::text<>role_name then
          result := private.founder_claim_error('FORBIDDEN_SCOPE','FOUNDER_INVITE_ROLE_MISMATCH');
        else
          insert into public.campaign_invite_claims(invite_id,user_id,brand_id,claimed_at)
          values (inv.id,actor,brand.id,checked_at) returning * into claim;
          update public.campaign_invites i set seats_claimed=i.seats_claimed+1,version=i.version+1,
            invite_status=case when i.seats_claimed+1=i.seat_limit then 'EXHAUSTED'::public.invite_status else 'ACTIVE' end
          where i.id=inv.id;
          if brand.brand_status='PUBLISHED' or (role_name='MODEL' and exists(
            select 1 from public.model_profiles m where m.user_id=actor and m.status='ACTIVE')) then
            perform private.activate_founder_claims(actor,role_name,brand.id);
            select * into strict claim from public.campaign_invite_claims c where c.id=claim.id;
          end if;
          audit_id := command._audit(rid,actor,'USER',scope,'campaign_invite_claim',claim.id,null,null,null,
            jsonb_build_object('invite_id',inv.id,'target_role',role_name,'activated',claim.activated_at is not null));
        end if;
      end if;
    end if;
    if result is null then
      if audit_id is null then
        select a.id into audit_id from public.audit_events a
        where a.action_code=scope and a.target_type='campaign_invite_claim' and a.target_id=claim.id
        order by a.created_at,a.id limit 1;
      end if;
      result := jsonb_build_object('request_id',rid,'entity_id',claim.id,
        'state',case when claim.activated_at is null then 'CLAIMED' else 'ACTIVATED' end,
        'version',1,'next_action',null,'audit_event_id',coalesce(audit_id::text,''));
    end if;
  end if;
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_FOUNDER_CLAIM');
  return null;
end;
$$;
create index founder_claim_audit_idx on public.audit_events(target_id,created_at,id)
  where action_code='founder.claimInvite' and target_type='campaign_invite_claim';
revoke all on function private.founder_claim_error(text,text),command.admin_issue_founder_invite(jsonb),
  command.admin_revoke_founder_invite(jsonb),command.founder_claim_invite(jsonb)
from public,anon,authenticated,service_role,edge_command;
grant execute on function command.admin_issue_founder_invite(jsonb),command.admin_revoke_founder_invite(jsonb),
  command.founder_claim_invite(jsonb) to edge_command;
