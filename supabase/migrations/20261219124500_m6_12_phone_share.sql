-- Store an opaque identity epoch instead of a copy or a digest of a phone.
-- Reads match the consent and current Auth phone against the same row version.
create table private.collaboration_phone_epochs (
  user_id uuid primary key references auth.users(id) on delete cascade,
  epoch uuid not null default gen_random_uuid(),
  changed_at timestamptz not null default clock_timestamp()
);
create table private.collaboration_phone_consent_epochs (
  agreement_id uuid not null,
  party_user_id uuid not null,
  epoch uuid not null,
  primary key (agreement_id,party_user_id),
  foreign key (agreement_id,party_user_id)
    references public.phone_share_consents(agreement_id,party_user_id) on delete cascade
);
alter table private.collaboration_phone_epochs enable row level security;
alter table private.collaboration_phone_consent_epochs enable row level security;
revoke all on private.collaboration_phone_epochs,private.collaboration_phone_consent_epochs
from public,anon,authenticated,service_role,edge_command,edge_verification;

create function private.refresh_collaboration_phone_epoch()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op='UPDATE' then
    if (old.phone,old.phone_confirmed_at,old.deleted_at) is not distinct from
      (new.phone,new.phone_confirmed_at,new.deleted_at) then return null; end if;
  end if;
  insert into private.collaboration_phone_epochs(user_id) values(new.id)
  on conflict(user_id) do update set epoch=gen_random_uuid(),changed_at=clock_timestamp();
  return null;
end;
$$;
revoke all on function private.refresh_collaboration_phone_epoch()
from public,anon,authenticated,service_role,edge_command,edge_verification;
create trigger beauty_auth_collaboration_phone_epoch
after insert or update of phone,phone_confirmed_at,deleted_at on auth.users
for each row execute function private.refresh_collaboration_phone_epoch();
insert into private.collaboration_phone_epochs(user_id) select id from auth.users on conflict do nothing;

create function command._collab_contact_viewer(p_actor uuid,p_brand uuid,p_branch uuid)
returns boolean language sql stable set search_path = '' as $$
  select exists (
    select 1 from public.brand_memberships m
    where m.user_id=p_actor and m.brand_id=p_brand and m.status='ACTIVE'
      and (m.member_role='OWNER' or (
        (p_branch is null or exists(select 1 from public.branches br
          where br.id=p_branch and br.brand_id=p_brand and br.status='ACTIVE'))
        and exists(select 1 from public.branch_permissions bp where bp.membership_id=m.id
          and bp.permission='COLLAB_CONTACT_VIEW' and (bp.branch_id is null or bp.branch_id=p_branch))
      ))
  );
$$;

create function command._collab_verified_phone(p_user uuid)
returns table(phone text,epoch uuid) language sql stable set search_path = '' as $$
  select private.auth_phone_e164(u.phone),e.epoch
  from auth.users u join public.profiles p on p.user_id=u.id
  join private.collaboration_phone_epochs e on e.user_id=u.id
  where u.id=p_user and u.deleted_at is null and u.phone_confirmed_at is not null
    and private.auth_phone_e164(u.phone) is not null and p.account_status='ACTIVE'
    and not exists(select 1 from public.account_restrictions r
      where r.subject_type='USER' and r.subject_id=u.id and r.scope='ACCOUNT'
        and r.starts_at<=statement_timestamp() and (r.ends_at is null or r.ends_at>statement_timestamp()));
$$;

create function command._collab_phone_command(req jsonb,scope text)
returns jsonb language plpgsql set search_path = '' as $$
declare
  r record;
  a public.collaboration_agreements%rowtype;
  s public.collaboration_sessions%rowtype;
  brand_signer uuid;
  phone_owner uuid;
  is_model boolean;
  contact record;
  receipt jsonb;
  next_action text;
  audit_id uuid;
  state text;
begin
  select * into r from command._collaboration_lifecycle_request(req,scope,array[]::text[],true);
  perform command._assert_active_actor(r.actor);
  -- Team changes use the exclusive form of this lock. The agreement lock
  -- serializes consent changes and reveals with cancellation and amendments.
  perform pg_catalog.pg_advisory_xact_lock_shared(73024002);
  select ca.* into a from public.collaboration_agreements ca where ca.id=r.target_id for update;
  if not found then perform public.raise_command_error('NOT_FOUND','AGREEMENT_NOT_FOUND'); end if;
  select cs.* into strict s from public.collaboration_sessions cs where cs.id=a.session_id;
  select sig.actor_user_id into brand_signer from public.agreement_signatures sig
  where sig.agreement_version_id=a.confirmed_version_id and sig.party='BRAND';
  is_model:=r.actor=a.model_user_id;

  if scope='collab.revealContact' then
    if not is_model and not command._collab_contact_viewer(r.actor,a.brand_id,s.branch_id) then
      perform public.raise_command_error('FORBIDDEN_SCOPE','CONTACT_VIEW_PERMISSION_REQUIRED');
    end if;
  elsif not is_model and r.actor is distinct from brand_signer then
    perform public.raise_command_error('FORBIDDEN_SCOPE','PHONE_SHARE_PARTY_REQUIRED');
  end if;
  if a.agreement_status<>'CONFIRMED' or s.session_status='CANCELLED' or brand_signer is null
    or not exists(select 1 from public.agreement_signatures sig where sig.agreement_version_id=a.confirmed_version_id
      and sig.party='MODEL' and sig.actor_user_id=a.model_user_id) then
    perform public.raise_command_error('ILLEGAL_TRANSITION','PHONE_SHARE_REQUIRES_CONFIRMED_AGREEMENT');
  end if;
  if a.version<>r.expected_version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;

  if scope='collab.revealContact' then
    if command._directory_blocked(brand_signer,a.brand_id,a.model_user_id)
      or (not is_model and command._directory_blocked(r.actor,a.brand_id,a.model_user_id)) then
      perform public.raise_command_error('FORBIDDEN_SCOPE','CONTACT_UNAVAILABLE');
    end if;
    if is_model and not command._collaboration_can_sign(brand_signer,a) then
      perform public.raise_command_error('FORBIDDEN_SCOPE','CONTACT_UNAVAILABLE');
    end if;
    phone_owner:=case when is_model then brand_signer else a.model_user_id end;
    select p.* into contact
    from command._collab_verified_phone(phone_owner) p
    join private.collaboration_phone_consent_epochs ce
      on ce.agreement_id=a.id and ce.party_user_id=phone_owner and ce.epoch=p.epoch
    join public.phone_share_consents c
      on c.agreement_id=ce.agreement_id and c.party_user_id=ce.party_user_id and c.revoked_at is null;
    if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','CONTACT_NOT_SHARED'); end if;
    state:='REVEALED';
    next_action:=jsonb_build_object('phone_e164',contact.phone,
      'whatsapp_url','https://wa.me/'||substr(contact.phone,2))::text;
  else
    if scope='collab.grantPhoneShare' then
      if not is_model and not command._collaboration_can_sign(r.actor,a) then
        perform public.raise_command_error('FORBIDDEN_SCOPE','PHONE_SHARE_PARTY_REQUIRED');
      end if;
      select p.* into contact from command._collab_verified_phone(r.actor) p;
      if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','VERIFIED_PHONE_REQUIRED'); end if;
    end if;
    receipt:=command._idempotency_begin(r.actor,scope,r.replay_key,
      encode(sha256(convert_to(jsonb_build_array(r.target_id,r.expected_version)::text,'UTF8')),'hex'));
    if receipt is not null then return receipt; end if;
    phone_owner:=r.actor;
    if scope='collab.grantPhoneShare' then
      insert into public.phone_share_consents(agreement_id,party_user_id,granted_at)
      values(a.id,phone_owner,clock_timestamp()) on conflict(agreement_id,party_user_id)
      do update set granted_at=excluded.granted_at,revoked_at=null;
      insert into private.collaboration_phone_consent_epochs(agreement_id,party_user_id,epoch)
      values(a.id,phone_owner,contact.epoch) on conflict(agreement_id,party_user_id)
      do update set epoch=excluded.epoch;
      state:='GRANTED';
    else
      update public.phone_share_consents c set revoked_at=greatest(c.granted_at,clock_timestamp())
      where c.agreement_id=a.id and c.party_user_id=phone_owner and c.revoked_at is null;
      state:='REVOKED';
    end if;
  end if;

  audit_id:=command._audit(r.request_id,r.actor,'USER',scope,'collaboration_agreement',a.id,null,null,
    null,jsonb_build_object('phone_owner_id',phone_owner,'state',state));
  receipt:=jsonb_build_object('request_id',r.request_id,'entity_id',a.id,'version',a.version,
    'state',state,'next_action',next_action,'audit_event_id',audit_id);
  if scope<>'collab.revealContact' then
    perform command._idempotency_end(r.actor,scope,r.replay_key,receipt);
  end if;
  return receipt;
end;
$$;

-- Expose effective consent state in the existing metadata view, without
-- projecting the phone or the private identity epoch.
create or replace function authz._phone_share_consents()
returns setof public.phone_share_consents language sql stable security definer set search_path = '' as $$
  select c.id,c.agreement_id,c.party_user_id,c.granted_at,
    case when c.revoked_at is not null then c.revoked_at
      when e.epoch is null or ce.epoch is distinct from e.epoch
        then greatest(c.granted_at,coalesce(e.changed_at,c.granted_at))
    end as revoked_at
  from public.phone_share_consents c
  left join private.collaboration_phone_consent_epochs ce
    on ce.agreement_id=c.agreement_id and ce.party_user_id=c.party_user_id
  left join private.collaboration_phone_epochs e on e.user_id=c.party_user_id
  where authz._agreement_reader(c.agreement_id,'COLLAB_CONTACT_VIEW');
$$;

create function command.collab_grant_phone_share(jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._collab_phone_command($1,'collab.grantPhoneShare') $$;
create function command.collab_revoke_phone_share(jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._collab_phone_command($1,'collab.revokePhoneShare') $$;
create function command.collab_reveal_contact(jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._collab_phone_command($1,'collab.revealContact') $$;

revoke all on function command._collab_contact_viewer(uuid,uuid,uuid),command._collab_verified_phone(uuid),
  command._collab_phone_command(jsonb,text),command.collab_grant_phone_share(jsonb),
  command.collab_revoke_phone_share(jsonb),command.collab_reveal_contact(jsonb)
from public,anon,authenticated,service_role,edge_command,edge_verification;
grant execute on function command.collab_grant_phone_share(jsonb),command.collab_revoke_phone_share(jsonb),
  command.collab_reveal_contact(jsonb) to edge_command;
