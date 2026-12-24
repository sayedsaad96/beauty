create table public.brand_customers (
 id uuid primary key default gen_random_uuid(), brand_id uuid not null references public.brands(id),
 display_name text not null check (btrim(display_name) <> ''), phone_e164 text check(phone_e164 ~ '^\+[1-9][0-9]{1,14}$'),
 phone_source text check(phone_source in ('CLIENT_ACCOUNT','ENTERED_BY_BRAND')),
 linked_user_id uuid references auth.users(id), collection_purpose text not null default 'BOOKING_MANAGEMENT' check(collection_purpose='BOOKING_MANAGEMENT'),
 created_via text not null check(created_via in ('CLIENT_APP','BUSINESS_APP')), erased_at timestamptz, created_at timestamptz not null default now(),
 unique(brand_id,id),
 check((phone_e164 is null) = (phone_source is null)),
 check((created_via='CLIENT_APP') = (linked_user_id is not null) or (erased_at is not null and linked_user_id is null)),
 check(phone_source is null or (created_via='CLIENT_APP' and phone_source='CLIENT_ACCOUNT') or (created_via='BUSINESS_APP' and phone_source='ENTERED_BY_BRAND')),
 check(erased_at is null or (phone_e164 is null and linked_user_id is null))
);
create unique index brand_customers_active_user on public.brand_customers(brand_id,linked_user_id) where linked_user_id is not null and erased_at is null;
create table public.customer_consents (
 id uuid primary key default gen_random_uuid(), brand_id uuid not null, brand_customer_id uuid not null,
 consent_type text not null check(consent_type in ('CONTACT_FOR_BOOKING','REMINDERS')), granted boolean not null,
 recorded_by uuid not null references auth.users(id), recorded_at timestamptz not null default now(),
 foreign key(brand_id,brand_customer_id) references public.brand_customers(brand_id,id)
);
create table public.brand_customer_notes (
 id uuid primary key default gen_random_uuid(), brand_id uuid not null, brand_customer_id uuid not null, branch_id uuid not null,
 body text not null check(char_length(body) <= 500 and btrim(body) <> ''), created_by uuid not null references auth.users(id), created_at timestamptz not null default now(),
 foreign key(brand_id,brand_customer_id) references public.brand_customers(brand_id,id),
 foreign key(brand_id,branch_id) references public.branches(brand_id,id)
);
alter table public.service_bookings add constraint booking_customer_same_brand foreign key(brand_id,brand_customer_id) references public.brand_customers(brand_id,id);
create index service_bookings_crm_scope on public.service_bookings(brand_id,brand_customer_id,branch_id)
where brand_customer_id is not null;
create index customer_consents_customer_idx on public.customer_consents(brand_id,brand_customer_id,recorded_at desc);
create index brand_customer_notes_customer_idx on public.brand_customer_notes(brand_id,brand_customer_id,branch_id,created_at desc);
create function private.guard_customer_identity() returns trigger language plpgsql set search_path='' as $$
begin
 if new.brand_id is distinct from old.brand_id or new.created_via is distinct from old.created_via or
   (new.linked_user_id is distinct from old.linked_user_id and not (new.erased_at is not null and new.linked_user_id is null)) then
   raise exception 'customer identity is immutable except erasure' using errcode='23514';
 end if;
 return new;
end $$;
create trigger customer_identity_guard before update on public.brand_customers for each row execute function private.guard_customer_identity();
revoke all on function private.guard_customer_identity() from public,anon,authenticated,service_role,edge_command;

-- Owners may see all their customers. Managers need a booking at an authorized branch.
create function authz.crm_customer_access(p_brand uuid,p_customer uuid,p_permission text) returns boolean language sql stable security definer set search_path='' as $$
 select p_permission in ('CRM_VIEW','CRM_CONTACT_VIEW') and (
  (authz.auth_brand_role(p_brand)='OWNER' and authz.auth_brand_can(p_brand,null,p_permission)) or
  exists(select 1 from public.service_bookings b where b.brand_id=p_brand and b.brand_customer_id=p_customer and authz.auth_brand_can(p_brand,b.branch_id,p_permission)
    and authz.auth_brand_can(p_brand,b.branch_id,'CRM_VIEW')))
$$;
create function authz.crm_note_access(p_brand uuid,p_customer uuid,p_branch uuid) returns boolean language sql stable security definer set search_path='' as $$
 select authz.crm_customer_access(p_brand,p_customer,'CRM_VIEW') and authz.auth_brand_can(p_brand,p_branch,'CRM_VIEW')
   and (authz.auth_brand_role(p_brand)='OWNER' or exists(select 1 from public.service_bookings b where b.brand_id=p_brand and b.brand_customer_id=p_customer and b.branch_id=p_branch))
$$;
create function authz.crm_customer_phone(p_brand uuid,p_customer uuid) returns text language sql stable security definer set search_path='' as $$
 select case when authz.crm_customer_access(p_brand,p_customer,'CRM_CONTACT_VIEW') then c.phone_e164 else null end from public.brand_customers c where c.brand_id=p_brand and c.id=p_customer and c.erased_at is null
$$;
create function authz.crm_booking_phone(p_brand uuid,p_branch uuid,p_customer uuid) returns text language sql stable security definer set search_path='' as $$
 select c.phone_e164 from public.brand_customers c where c.brand_id=p_brand and c.id=p_customer and c.erased_at is null
  and authz.auth_brand_can(p_brand,p_branch,'BOOKINGS_VIEW') and authz.auth_brand_can(p_brand,p_branch,'CRM_VIEW') and authz.auth_brand_can(p_brand,p_branch,'CRM_CONTACT_VIEW')
  and exists(select 1 from public.service_bookings b where b.brand_id=p_brand and b.branch_id=p_branch and b.brand_customer_id=p_customer)
$$;
revoke all on function authz.crm_customer_access(uuid,uuid,text),authz.crm_note_access(uuid,uuid,uuid),authz.crm_customer_phone(uuid,uuid),authz.crm_booking_phone(uuid,uuid,uuid) from public,anon,authenticated,service_role,edge_command;
grant execute on function authz.crm_customer_access(uuid,uuid,text),authz.crm_note_access(uuid,uuid,uuid),authz.crm_customer_phone(uuid,uuid),authz.crm_booking_phone(uuid,uuid,uuid) to authenticated;
alter table public.brand_customers enable row level security;
alter table public.customer_consents enable row level security;
alter table public.brand_customer_notes enable row level security;
revoke all on public.brand_customers,public.customer_consents,public.brand_customer_notes from public,anon,authenticated,service_role,edge_command;
grant select(id,brand_id,display_name,phone_source,linked_user_id,collection_purpose,created_via,erased_at,created_at) on public.brand_customers to authenticated;
grant select on public.customer_consents,public.brand_customer_notes to authenticated;
create policy customer_read on public.brand_customers for select to authenticated using(authz.crm_customer_access(brand_id,id,'CRM_VIEW'));
create policy consent_read on public.customer_consents for select to authenticated using(authz.crm_customer_access(brand_id,brand_customer_id,'CRM_VIEW'));
create policy note_read on public.brand_customer_notes for select to authenticated using(authz.crm_note_access(brand_id,brand_customer_id,branch_id));
create view public.v_brand_customers with (security_invoker=true) as
 select c.id,c.brand_id,c.display_name,authz.crm_customer_phone(c.brand_id,c.id) as phone_e164,c.phone_source,c.linked_user_id,c.collection_purpose,c.created_via,c.erased_at,c.created_at from public.brand_customers c;
revoke all on public.v_brand_customers from public,anon,authenticated,service_role,edge_command;
grant select on public.v_brand_customers to authenticated;
create or replace view public.v_brand_bookings with (security_invoker=true) as
 select b.*,authz.crm_booking_phone(b.brand_id,b.branch_id,b.brand_customer_id) as customer_phone from public.service_bookings b where authz.booking_brand_access(b.id,'BOOKINGS_VIEW');

