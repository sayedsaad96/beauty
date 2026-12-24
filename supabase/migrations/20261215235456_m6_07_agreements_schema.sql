-- M6-07 agreement data is available only through authorized projections and commands.
create type public.agreement_status as enum ('DRAFT','AWAITING_APPROVALS','AWAITING_VERIFICATION','READY_TO_CONFIRM','CONFIRMED','CANCELLED','DISPUTED');
create type public.rights_scope as enum ('PORTFOLIO','SOCIAL_MEDIA','PAID_ADVERTISING','OTHER_COMMERCIAL');
create type public.payment_status as enum ('NOT_APPLICABLE','AWAITING_PAYMENT','MARKED_SENT','RECEIVED_CONFIRMED','DISPUTED','REFUND_PENDING','REFUNDED');
create type public.fulfillment_status as enum ('OPEN','DELIVERY_PENDING','FULFILLED','DISPUTED','CLOSED_BY_RESOLUTION');
create type public.deliverable_status as enum ('AWAITING_DELIVERY','LINK_SUBMITTED','RECEIVED','REVISION_REQUESTED','DISPUTED','WAIVED');
create type public.dispute_status as enum ('OPEN','UNDER_REVIEW','RESOLVED','REJECTED');

-- The redundant casting key joins the application and session to the same casting.
alter table public.collaboration_sessions add constraint collaboration_sessions_id_casting_brand_key unique (id, casting_id, brand_id);
alter table public.casting_applications add constraint casting_applications_id_casting_model_key unique (id, casting_id, model_user_id);
create table public.collaboration_agreements (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null,
  casting_id uuid not null,
  application_id uuid not null,
  model_user_id uuid not null,
  brand_id uuid not null,
  agreement_status public.agreement_status not null default 'DRAFT',
  active_version_id uuid,
  confirmed_version_id uuid,
  confirmed_at timestamptz,
  version integer not null default 1 check (version > 0),
  created_at timestamptz not null default now(),
  unique (session_id, model_user_id),
  unique (id, model_user_id),
  foreign key (session_id, casting_id, brand_id) references public.collaboration_sessions(id, casting_id, brand_id),
  foreign key (application_id, casting_id, model_user_id) references public.casting_applications(id, casting_id, model_user_id),
  check ((confirmed_at is null) = (confirmed_version_id is null)),
  check (agreement_status <> 'CONFIRMED' or confirmed_version_id is not null)
);
create index collaboration_agreements_brand_idx on public.collaboration_agreements(brand_id, session_id);
create index collaboration_agreements_model_idx on public.collaboration_agreements(model_user_id, created_at desc);

create table public.agreement_versions (
  id uuid primary key default gen_random_uuid(),
  agreement_id uuid not null references public.collaboration_agreements(id),
  version_no integer not null check (version_no > 0),
  terms jsonb not null check (jsonb_typeof(terms) = 'object'),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  unique (agreement_id, version_no),
  unique (agreement_id, id)
);
alter table public.collaboration_agreements add constraint agreements_active_version_fk foreign key (id, active_version_id) references public.agreement_versions(agreement_id, id);
alter table public.collaboration_agreements add constraint agreements_confirmed_version_fk foreign key (id, confirmed_version_id) references public.agreement_versions(agreement_id, id);

create function private.reject_agreement_version_mutation() returns trigger
language plpgsql set search_path = pg_catalog as $$
begin
  raise exception 'agreement versions are immutable' using errcode = '55000';
end;
$$;
create trigger agreement_versions_immutable before update or delete on public.agreement_versions
for each row execute function private.reject_agreement_version_mutation();
create trigger agreement_versions_no_truncate before truncate on public.agreement_versions
for each statement execute function private.reject_agreement_version_mutation();
revoke all on function private.reject_agreement_version_mutation() from public, anon, authenticated, service_role, edge_command;

create table public.agreement_signatures (
  id uuid primary key default gen_random_uuid(),
  agreement_version_id uuid not null references public.agreement_versions(id),
  party text not null check (party in ('BRAND','MODEL')),
  actor_user_id uuid not null references auth.users(id),
  signed_at timestamptz not null default now(),
  unique (agreement_version_id, party)
);
create table public.agreement_rights (
  id uuid primary key default gen_random_uuid(),
  agreement_version_id uuid not null references public.agreement_versions(id),
  scope public.rights_scope not null,
  allowed boolean not null default false,
  limits jsonb not null default '{}'::jsonb check (jsonb_typeof(limits) = 'object'),
  unique (agreement_version_id, scope)
);
create table public.phone_share_consents (
  id uuid primary key default gen_random_uuid(),
  agreement_id uuid not null references public.collaboration_agreements(id),
  party_user_id uuid not null references auth.users(id),
  granted_at timestamptz not null default now(),
  revoked_at timestamptz,
  unique (agreement_id, party_user_id),
  check (revoked_at is null or revoked_at >= granted_at)
);
create table public.model_busy_slots (
  id uuid primary key default gen_random_uuid(),
  agreement_id uuid not null,
  model_user_id uuid not null,
  period tstzrange not null check (not isempty(period) and not lower_inf(period) and not upper_inf(period)
    and isfinite(lower(period)) and isfinite(upper(period)) and lower_inc(period) and not upper_inc(period)),
  status text not null default 'ACTIVE' check (status in ('ACTIVE','RELEASED')),
  created_at timestamptz not null default now(),
  foreign key (agreement_id, model_user_id) references public.collaboration_agreements(id, model_user_id),
  exclude using gist (model_user_id extensions.gist_uuid_ops with =, period with &&) where (status = 'ACTIVE')
);
create unique index model_busy_slots_one_active_per_agreement on public.model_busy_slots(agreement_id) where status = 'ACTIVE';
create index model_busy_slots_agreement_idx on public.model_busy_slots(agreement_id);

create table public.agreement_payment_events (
  id uuid primary key default gen_random_uuid(),
  agreement_id uuid not null references public.collaboration_agreements(id),
  event_type text not null check (event_type in ('MARKED_SENT','RECEIVED_CONFIRMED','DISPUTED','REFUND_PENDING','REFUNDED')),
  installment_no integer check (installment_no > 0),
  amount numeric(14,2) check (amount >= 0),
  actor_user_id uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);
create table public.agreement_payment_summaries (
  agreement_id uuid primary key references public.collaboration_agreements(id),
  payment_status public.payment_status not null,
  version integer not null default 1 check (version > 0)
);
create table public.collaboration_deliverables (
  id uuid primary key default gen_random_uuid(),
  agreement_id uuid not null references public.collaboration_agreements(id),
  deliverable_type text not null check (btrim(deliverable_type) <> ''),
  quantity integer not null check (quantity > 0),
  due_at timestamptz,
  owed_by text not null check (owed_by in ('BRAND','MODEL')),
  deliverable_status public.deliverable_status not null default 'AWAITING_DELIVERY',
  external_url text check (external_url is null or external_url ~ '^https://[^[:space:]]+$'),
  submitted_at timestamptz,
  received_at timestamptz,
  revision_note text,
  version integer not null default 1 check (version > 0),
  created_at timestamptz not null default now()
);
create table public.agreement_fulfillments (
  agreement_id uuid primary key references public.collaboration_agreements(id),
  fulfillment_status public.fulfillment_status not null default 'OPEN',
  due_at timestamptz,
  version integer not null default 1 check (version > 0)
);
create table public.fulfillment_events (
  id uuid primary key default gen_random_uuid(),
  agreement_id uuid not null references public.collaboration_agreements(id),
  event_type text not null check (btrim(event_type) <> ''),
  actor_user_id uuid not null references auth.users(id),
  note text,
  created_at timestamptz not null default now()
);
create function private.reject_fulfillment_event_mutation() returns trigger
language plpgsql set search_path = '' as $$
begin
  raise exception 'fulfillment events are append-only' using errcode = '55000';
end;
$$;
create trigger fulfillment_events_append_only before update or delete or truncate on public.fulfillment_events
for each statement execute function private.reject_fulfillment_event_mutation();
revoke all on function private.reject_fulfillment_event_mutation() from public,anon,authenticated,service_role,edge_command;
create table public.agreement_disputes (
  id uuid primary key default gen_random_uuid(),
  agreement_id uuid not null references public.collaboration_agreements(id),
  opened_by uuid not null references auth.users(id),
  dispute_status public.dispute_status not null default 'OPEN',
  reason_code text not null,
  affects_reviews boolean not null default false,
  resolution_code text,
  resolved_by uuid references auth.users(id),
  resolved_at timestamptz,
  created_at timestamptz not null default now()
);

create index agreement_payment_events_agreement_idx on public.agreement_payment_events(agreement_id);
create index collaboration_deliverables_agreement_idx on public.collaboration_deliverables(agreement_id);
create index fulfillment_events_agreement_idx on public.fulfillment_events(agreement_id);
create index agreement_disputes_agreement_idx on public.agreement_disputes(agreement_id);

alter table public.collaboration_agreements enable row level security;
alter table public.agreement_versions enable row level security;
alter table public.agreement_signatures enable row level security;
alter table public.agreement_rights enable row level security;
alter table public.phone_share_consents enable row level security;
alter table public.model_busy_slots enable row level security;
alter table public.agreement_payment_events enable row level security;
alter table public.agreement_payment_summaries enable row level security;
alter table public.collaboration_deliverables enable row level security;
alter table public.agreement_fulfillments enable row level security;
alter table public.fulfillment_events enable row level security;
alter table public.agreement_disputes enable row level security;
revoke all on public.collaboration_agreements, public.agreement_versions, public.agreement_signatures,
  public.agreement_rights, public.phone_share_consents, public.model_busy_slots,
  public.agreement_payment_events, public.agreement_payment_summaries, public.collaboration_deliverables,
  public.agreement_fulfillments, public.fulfillment_events, public.agreement_disputes
  from public, anon, authenticated, service_role, edge_command;

create function command._agreement_occupies_seat(a public.collaboration_agreements)
returns boolean language sql stable set search_path = ''
as $$
  select a.confirmed_version_id is not null and a.confirmed_at is not null
    and a.agreement_status in ('CONFIRMED','DISPUTED')
    and (
      exists (select 1 from public.model_busy_slots b where b.agreement_id = a.id and b.status = 'ACTIVE')
      -- A confirmation with a missing slot must not free capacity. An explicit
      -- release is represented by existing slot history with no active slot.
      or not exists (select 1 from public.model_busy_slots b where b.agreement_id = a.id)
    );
$$;

create or replace function command._casting_occupied_seats(p_casting uuid)
returns integer language sql stable set search_path = ''
as $$
  select count(*)::integer
  from public.collaboration_sessions s
  join public.collaboration_agreements a on a.session_id = s.id
  where s.casting_id = p_casting and command._agreement_occupies_seat(a);
$$;

create or replace function command._casting_end(c public.castings, cancelling boolean)
returns void language plpgsql set search_path = ''
as $$
begin
  if cancelling then
    -- Casting commands already hold the casting lock. Confirmation must take
    -- the same casting-then-session order before reading shared occupancy.
    perform 1 from public.collaboration_sessions s where s.casting_id = c.id for update;
    if exists (
      select 1 from public.collaboration_agreements a
      join public.collaboration_sessions s on s.id = a.session_id
      where s.casting_id = c.id and a.confirmed_version_id is not null and a.agreement_status <> 'CANCELLED'
    ) then
      perform public.raise_command_error('ILLEGAL_TRANSITION','CASTING_CANCEL_SESSION_REQUIRED');
    end if;
    update public.collaboration_agreements a set agreement_status = 'CANCELLED', version = a.version + 1
    from public.collaboration_sessions s
    where s.id = a.session_id and s.casting_id = c.id and a.confirmed_version_id is null and a.agreement_status <> 'CANCELLED';
    update public.collaboration_sessions set session_status = 'CANCELLED', version = version + 1 where casting_id = c.id;
    update public.moderation_cases m set case_status = 'CLOSED', version = m.version + 1
    from private.casting_revision_reviews r where r.casting_id = c.id and r.case_id = m.id
      and m.case_status not in ('DECIDED','CLOSED');
  end if;
  update public.casting_applications set application_status = 'EXPIRED', version = version + 1
  where casting_id = c.id and application_status in ('SUBMITTED','SHORTLISTED','OFFERED','COUNTER_PROPOSED');
  update public.castings set
    casting_status = case when cancelling then 'CANCELLED'::public.casting_status else 'CLOSED'::public.casting_status end,
    closed_at = clock_timestamp(), version = version + 1
  where id = c.id;
end;
$$;

revoke all on function command._agreement_occupies_seat(public.collaboration_agreements),
  command._casting_occupied_seats(uuid),command._casting_end(public.castings,boolean)
from public,anon,authenticated,service_role,edge_command;

-- Read access goes through projections only. In particular, raw version terms
-- and contact data must never be exposed through table grants.
create function authz._agreement_reader(p_agreement uuid, p_permission text default 'COLLAB_CASTING_WRITE')
returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce((select authz.auth_is_active()), false) and exists (
    select 1 from public.collaboration_agreements a
    join public.collaboration_sessions s on s.id = a.session_id
    where a.id = p_agreement and (a.model_user_id = (select auth.uid())
      or authz.auth_brand_can(a.brand_id, s.branch_id, p_permission)
      or (p_permission = 'COLLAB_CASTING_WRITE' and authz.auth_brand_can(a.brand_id,s.branch_id,'SIGN_COLLABORATION')))
  );
$$;

create function authz._agreement_finance_reader(p_agreement uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select authz._agreement_reader(p_agreement, 'COLLAB_FINANCE_ACK');
$$;

create function authz._model_agreements()
returns setof public.collaboration_agreements language sql stable security definer set search_path = '' as $$
  select a.* from public.collaboration_agreements a
  where (select authz.auth_is_active()) and a.model_user_id = (select auth.uid());
$$;
create function authz._brand_session_agreements()
returns setof public.collaboration_agreements language sql stable security definer set search_path = '' as $$
  select a.* from public.collaboration_agreements a
  join public.collaboration_sessions s on s.id = a.session_id
  where authz.auth_brand_can(a.brand_id,s.branch_id,'COLLAB_CASTING_WRITE')
    or authz.auth_brand_can(a.brand_id,s.branch_id,'SIGN_COLLABORATION');
$$;
create function authz._session_shared()
returns table(session_id uuid, agreement_id uuid, brand_id uuid, starts_at timestamptz, ends_at timestamptz,
  venue_type public.venue_type, venue_name text, venue_address_text text, area_id uuid, session_status public.session_status, own_slot tstzrange)
language sql stable security definer set search_path = '' as $$
  select s.id,a.id,s.brand_id,s.starts_at,s.ends_at,c.venue_type,c.venue_name,c.venue_address_text,c.area_id,s.session_status,
    (select b.period from public.model_busy_slots b where b.agreement_id = a.id and b.model_user_id = a.model_user_id and b.status = 'ACTIVE')
  from public.collaboration_agreements a join public.collaboration_sessions s on s.id = a.session_id
  join public.castings c on c.id = s.casting_id
  where (select authz.auth_is_active()) and a.model_user_id = (select auth.uid());
$$;
create function authz._agreement_versions()
returns table (id uuid,agreement_id uuid,version_no integer,terms jsonb,created_by uuid,created_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select v.id,v.agreement_id,v.version_no,
    case when authz._agreement_finance_reader(v.agreement_id) then v.terms end,v.created_by,v.created_at
  from public.agreement_versions v where authz._agreement_reader(v.agreement_id);
$$;

create function authz._agreement_signatures() returns setof public.agreement_signatures
language sql stable security definer set search_path = '' as $$
  select t.* from public.agreement_signatures t where exists (select 1 from public.agreement_versions v where v.id = t.agreement_version_id and authz._agreement_reader(v.agreement_id));
$$;

create function authz._agreement_rights() returns setof public.agreement_rights
language sql stable security definer set search_path = '' as $$
  select t.* from public.agreement_rights t where exists (select 1 from public.agreement_versions v where v.id = t.agreement_version_id and authz._agreement_reader(v.agreement_id));
$$;

create function authz._agreement_payment_events() returns setof public.agreement_payment_events
language sql stable security definer set search_path = '' as $$
  select t.* from public.agreement_payment_events t where authz._agreement_finance_reader(t.agreement_id);
$$;

create function authz._agreement_payment_summaries() returns setof public.agreement_payment_summaries
language sql stable security definer set search_path = '' as $$
  select t.* from public.agreement_payment_summaries t where authz._agreement_finance_reader(t.agreement_id);
$$;

create function authz._collaboration_deliverables() returns setof public.collaboration_deliverables
language sql stable security definer set search_path = '' as $$
  select t.* from public.collaboration_deliverables t where authz._agreement_reader(t.agreement_id);
$$;

create function authz._agreement_fulfillments() returns setof public.agreement_fulfillments
language sql stable security definer set search_path = '' as $$
  select t.* from public.agreement_fulfillments t where authz._agreement_reader(t.agreement_id);
$$;

create function authz._fulfillment_events() returns setof public.fulfillment_events
language sql stable security definer set search_path = '' as $$
  select t.* from public.fulfillment_events t where authz._agreement_reader(t.agreement_id);
$$;

create function authz._agreement_disputes() returns setof public.agreement_disputes
language sql stable security definer set search_path = '' as $$
  select t.* from public.agreement_disputes t where authz._agreement_reader(t.agreement_id);
$$;

create function authz._phone_share_consents() returns setof public.phone_share_consents
language sql stable security definer set search_path = '' as $$
  select t.* from public.phone_share_consents t where authz._agreement_reader(t.agreement_id, 'COLLAB_CONTACT_VIEW');
$$;

create function authz._model_busy_slots() returns setof public.model_busy_slots
language sql stable security definer set search_path = '' as $$
  select t.* from public.model_busy_slots t where (select authz.auth_is_active()) and t.model_user_id = (select auth.uid());
$$;

create view public.v_model_agreements with (security_invoker = true) as select * from authz._model_agreements();
revoke all on public.v_model_agreements from public, anon, authenticated, service_role, edge_command;
grant select on public.v_model_agreements to authenticated;
revoke all on function authz._model_agreements() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._model_agreements() to authenticated;

create view public.v_brand_session_agreements with (security_invoker = true) as select * from authz._brand_session_agreements();
revoke all on public.v_brand_session_agreements from public, anon, authenticated, service_role, edge_command;
grant select on public.v_brand_session_agreements to authenticated;
revoke all on function authz._brand_session_agreements() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._brand_session_agreements() to authenticated;

create view public.v_session_shared with (security_invoker = true) as select * from authz._session_shared();
revoke all on public.v_session_shared from public, anon, authenticated, service_role, edge_command;
grant select on public.v_session_shared to authenticated;
revoke all on function authz._session_shared() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._session_shared() to authenticated;

create view public.v_agreement_versions with (security_invoker = true) as select * from authz._agreement_versions();
revoke all on public.v_agreement_versions from public, anon, authenticated, service_role, edge_command;
grant select on public.v_agreement_versions to authenticated;
revoke all on function authz._agreement_versions() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._agreement_versions() to authenticated;

create view public.v_agreement_signatures with (security_invoker = true) as select * from authz._agreement_signatures();
revoke all on public.v_agreement_signatures from public, anon, authenticated, service_role, edge_command;
grant select on public.v_agreement_signatures to authenticated;
revoke all on function authz._agreement_signatures() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._agreement_signatures() to authenticated;

create view public.v_agreement_rights with (security_invoker = true) as select * from authz._agreement_rights();
revoke all on public.v_agreement_rights from public, anon, authenticated, service_role, edge_command;
grant select on public.v_agreement_rights to authenticated;
revoke all on function authz._agreement_rights() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._agreement_rights() to authenticated;

create view public.v_agreement_payment_events with (security_invoker = true) as select * from authz._agreement_payment_events();
revoke all on public.v_agreement_payment_events from public, anon, authenticated, service_role, edge_command;
grant select on public.v_agreement_payment_events to authenticated;
revoke all on function authz._agreement_payment_events() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._agreement_payment_events() to authenticated;

create view public.v_agreement_payment_summaries with (security_invoker = true) as select * from authz._agreement_payment_summaries();
revoke all on public.v_agreement_payment_summaries from public, anon, authenticated, service_role, edge_command;
grant select on public.v_agreement_payment_summaries to authenticated;
revoke all on function authz._agreement_payment_summaries() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._agreement_payment_summaries() to authenticated;

create view public.v_collaboration_deliverables with (security_invoker = true) as select * from authz._collaboration_deliverables();
revoke all on public.v_collaboration_deliverables from public, anon, authenticated, service_role, edge_command;
grant select on public.v_collaboration_deliverables to authenticated;
revoke all on function authz._collaboration_deliverables() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._collaboration_deliverables() to authenticated;

create view public.v_agreement_fulfillments with (security_invoker = true) as select * from authz._agreement_fulfillments();
revoke all on public.v_agreement_fulfillments from public, anon, authenticated, service_role, edge_command;
grant select on public.v_agreement_fulfillments to authenticated;
revoke all on function authz._agreement_fulfillments() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._agreement_fulfillments() to authenticated;

create view public.v_fulfillment_events with (security_invoker = true) as select * from authz._fulfillment_events();
revoke all on public.v_fulfillment_events from public, anon, authenticated, service_role, edge_command;
grant select on public.v_fulfillment_events to authenticated;
revoke all on function authz._fulfillment_events() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._fulfillment_events() to authenticated;

create view public.v_agreement_disputes with (security_invoker = true) as select * from authz._agreement_disputes();
revoke all on public.v_agreement_disputes from public, anon, authenticated, service_role, edge_command;
grant select on public.v_agreement_disputes to authenticated;
revoke all on function authz._agreement_disputes() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._agreement_disputes() to authenticated;

create view public.v_phone_share_consents with (security_invoker = true) as select * from authz._phone_share_consents();
revoke all on public.v_phone_share_consents from public, anon, authenticated, service_role, edge_command;
grant select on public.v_phone_share_consents to authenticated;
revoke all on function authz._phone_share_consents() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._phone_share_consents() to authenticated;

create view public.v_model_busy_slots with (security_invoker = true) as select * from authz._model_busy_slots();
revoke all on public.v_model_busy_slots from public, anon, authenticated, service_role, edge_command;
grant select on public.v_model_busy_slots to authenticated;
revoke all on function authz._model_busy_slots() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._model_busy_slots() to authenticated;

revoke all on function authz._agreement_reader(uuid,text), authz._agreement_finance_reader(uuid) from public, anon, authenticated, service_role, edge_command;
