create table public.attribution_policy_versions (
 version integer primary key check(version > 0), rules jsonb not null, effective_at timestamptz not null default now()
);
insert into public.attribution_policy_versions(version,rules) values (1, '{"ordered_rules":[{"created_via":"BUSINESS_APP","origin":"MANUAL_EXTERNAL","confidence":"HIGH"},{"token_kind":"SHARE_LINK","origin":"BRAND_SHARE_LINK","confidence":"HIGH"},{"token_kind":"DISCOVERY","origin":"MARKETPLACE_DISCOVERY","confidence":"MEDIUM"},{"origin":"UNKNOWN","confidence":"NONE"}],"rebook_inherits_origin":false,"commission_flag_off":false}'::jsonb);
create table public.service_bookings (
 id uuid primary key default gen_random_uuid(), code text not null unique,
 brand_id uuid not null, branch_id uuid not null, client_user_id uuid references auth.users(id), brand_customer_id uuid,
 booking_status text not null check(booking_status in ('REQUESTED','AWAITING_DEPOSIT','CONFIRMED','REJECTED','EXPIRED','CANCELLED_BY_CLIENT','CANCELLED_BY_BUSINESS','COMPLETED','NO_SHOW')),
 booking_origin text not null check(booking_origin in ('MARKETPLACE_DISCOVERY','BRAND_SHARE_LINK','MANUAL_EXTERNAL','UNKNOWN')),
 external_channel text, customer_relationship text not null check(customer_relationship in ('NEW','RETURNING','UNKNOWN')),
 location_mode public.location_mode not null, client_area_id uuid references public.areas(id),
 scheduled_start_at timestamptz not null, scheduled_end_at timestamptz not null check(scheduled_end_at > scheduled_start_at),
 currency text not null, subtotal_snapshot numeric(12,2) not null check(subtotal_snapshot >= 0), travel_fee_snapshot numeric(12,2) not null default 0 check(travel_fee_snapshot >= 0), total_snapshot numeric(12,2) not null check(total_snapshot >= 0),
 policy_id uuid not null, policy_version integer not null, requires_approval_snapshot boolean not null,
 request_expires_at timestamptz, created_via text not null check(created_via in ('CLIENT_APP','BUSINESS_APP')), created_by_user_id uuid not null references auth.users(id),
 rebook_of_booking_id uuid, completed_at timestamptz, client_completion_ack_at timestamptz, review_eligible_at timestamptz,
 version integer not null default 1 check(version > 0), created_at timestamptz not null default now(),
 check((booking_origin='MANUAL_EXTERNAL') = (external_channel is not null)),
 check((created_via='BUSINESS_APP') = (booking_origin='MANUAL_EXTERNAL')),
 check((created_via='CLIENT_APP') = (client_user_id is not null)),
 unique(brand_id,branch_id,id), unique(brand_id,id),
 foreign key(brand_id,branch_id) references public.branches(brand_id,id),
 foreign key(brand_id,policy_id) references public.policies(brand_id,id),
 foreign key(policy_id,policy_version) references public.policies(id,version),
 foreign key(brand_id,rebook_of_booking_id) references public.service_bookings(brand_id,id)
);
create table public.booking_items (
 id uuid primary key default gen_random_uuid(), brand_id uuid not null, branch_id uuid not null, booking_id uuid not null, branch_service_id uuid not null,
 quantity integer not null check(quantity > 0), start_at timestamptz not null, end_at timestamptz not null check(end_at > start_at),
 execution_mode text not null check(execution_mode in ('PARALLEL','SEQUENTIAL')), schedule_group_id uuid, predecessor_item_id uuid,
 service_snapshot jsonb not null, unit_price_snapshot numeric(12,2) not null check(unit_price_snapshot >= 0), duration_snapshot integer not null check(duration_snapshot > 0), deposit_snapshot numeric(12,2) not null check(deposit_snapshot >= 0),
 unique(brand_id,branch_id,id), unique(booking_id,id),
 foreign key(brand_id,branch_id,booking_id) references public.service_bookings(brand_id,branch_id,id),
 foreign key(brand_id,branch_id,branch_service_id) references public.branch_services(brand_id,branch_id,id),
 foreign key(booking_id,predecessor_item_id) references public.booking_items(booking_id,id)
);
alter table public.resource_reservations add constraint reservation_scope_key unique(brand_id,branch_id,resource_id,id);
create table public.booking_item_allocations (
 id uuid primary key default gen_random_uuid(), brand_id uuid not null, branch_id uuid not null, booking_item_id uuid not null, resource_id uuid not null,
 units integer not null check(units > 0), reserved_start_at timestamptz not null, reserved_end_at timestamptz not null check(reserved_end_at > reserved_start_at), resource_reservation_id uuid,
 foreign key(brand_id,branch_id,booking_item_id) references public.booking_items(brand_id,branch_id,id),
 foreign key(brand_id,branch_id,resource_id) references public.resources(brand_id,branch_id,id),
 foreign key(brand_id,branch_id,resource_id,resource_reservation_id) references public.resource_reservations(brand_id,branch_id,resource_id,id)
);
create table public.booking_private_details (
 booking_id uuid primary key references public.service_bookings(id), address_text text, address_notes text,
 contact_phone_e164 text check(contact_phone_e164 ~ '^\+[1-9][0-9]{1,14}$')
);
create table public.booking_deposits (
 booking_id uuid primary key references public.service_bookings(id), amount_snapshot numeric(12,2) not null check(amount_snapshot >= 0),
 deposit_status text not null check(deposit_status in ('NOT_REQUIRED','REQUIRED','INSTRUCTIONS_SHOWN','MARKED_SENT','VERIFIED_MANUALLY','FAILED_OR_DISPUTED','REFUND_PENDING','REFUNDED')),
 instructions_snapshot text, marked_sent_at timestamptz, verified_by uuid references auth.users(id), verified_at timestamptz, version integer not null default 1 check(version > 0)
);
create table public.booking_events (
 id uuid primary key default gen_random_uuid(), booking_id uuid not null references public.service_bookings(id), event_type text not null, from_status text, to_status text,
 actor_user_id uuid references auth.users(id), actor_kind text not null, reason_code text, note text, request_id uuid, created_at timestamptz not null default now()
);
create table public.booking_disputes (
 id uuid primary key default gen_random_uuid(), booking_id uuid not null references public.service_bookings(id), opened_by uuid not null references auth.users(id),
 dispute_status text not null check(dispute_status in ('OPEN','UNDER_REVIEW','RESOLVED','REJECTED')), reason_code text not null, resolution_code text, resolved_by uuid references auth.users(id), resolved_at timestamptz, created_at timestamptz not null default now()
);
alter table private.share_links add constraint share_links_brand_id_key unique(brand_id,id);
create table public.booking_source_attributions (
 booking_id uuid primary key, brand_id uuid not null, first_touch jsonb, last_touch jsonb, share_link_id uuid, campaign_code text,
 attribution_confidence text not null check(attribution_confidence in ('HIGH','MEDIUM','NONE')), attribution_policy_version integer not null references public.attribution_policy_versions(version), commission_eligible boolean not null default false,
 foreign key(brand_id,booking_id) references public.service_bookings(brand_id,id),
 foreign key(brand_id,share_link_id) references private.share_links(brand_id,id)
);
create table public.rebook_source_links (
 id uuid primary key default gen_random_uuid(), new_booking_id uuid references public.service_bookings(id), new_agreement_id uuid,
 source_type text not null check(source_type in ('BOOKING','SAVED_BRAND','SAVED_LOOK','AGREEMENT')), source_id uuid not null,
 check((new_booking_id is not null) <> (new_agreement_id is not null))
);
create index booking_branch_idx on public.service_bookings(brand_id,branch_id,scheduled_start_at);
create index booking_client_idx on public.service_bookings(client_user_id);
create index booking_items_booking_idx on public.booking_items(booking_id);
create index booking_events_booking_idx on public.booking_events(booking_id,created_at);
create function private.guard_booking_snapshots() returns trigger language plpgsql set search_path='' as $$
begin
 if tg_table_name='service_bookings' then
  if (new.booking_origin,new.brand_id,new.branch_id,new.client_user_id,new.created_via,new.policy_id,new.policy_version,new.currency,new.subtotal_snapshot,new.travel_fee_snapshot,new.total_snapshot,new.requires_approval_snapshot,new.customer_relationship,new.external_channel) is distinct from (old.booking_origin,old.brand_id,old.branch_id,old.client_user_id,old.created_via,old.policy_id,old.policy_version,old.currency,old.subtotal_snapshot,old.travel_fee_snapshot,old.total_snapshot,old.requires_approval_snapshot,old.customer_relationship,old.external_channel) then raise exception 'booking origin and snapshots are immutable' using errcode='23514'; end if;
 elsif tg_table_name='booking_items' then
  if (new.booking_id,new.brand_id,new.branch_id,new.branch_service_id,new.quantity,new.service_snapshot,new.unit_price_snapshot,new.duration_snapshot,new.deposit_snapshot) is distinct from (old.booking_id,old.brand_id,old.branch_id,old.branch_service_id,old.quantity,old.service_snapshot,old.unit_price_snapshot,old.duration_snapshot,old.deposit_snapshot) then raise exception 'booking item snapshots are immutable' using errcode='23514'; end if;
 elsif tg_table_name='booking_source_attributions' then
  if (new.booking_id,new.brand_id,new.first_touch,new.last_touch,new.share_link_id,new.campaign_code,new.attribution_confidence,new.attribution_policy_version) is distinct from (old.booking_id,old.brand_id,old.first_touch,old.last_touch,old.share_link_id,old.campaign_code,old.attribution_confidence,old.attribution_policy_version) then raise exception 'attribution snapshots are immutable' using errcode='23514'; end if;
 elsif tg_table_name='booking_deposits' then
  if (new.amount_snapshot,new.instructions_snapshot) is distinct from (old.amount_snapshot,old.instructions_snapshot) then raise exception 'deposit snapshots are immutable' using errcode='23514'; end if; end if; return new;
end $$;
create trigger booking_snapshots_immutable before update on public.service_bookings for each row execute function private.guard_booking_snapshots();
create trigger item_snapshots_immutable before update on public.booking_items for each row execute function private.guard_booking_snapshots();
create trigger attribution_snapshots_immutable before update on public.booking_source_attributions for each row execute function private.guard_booking_snapshots();
create trigger deposit_snapshots_immutable before update on public.booking_deposits for each row execute function private.guard_booking_snapshots();
create trigger booking_events_append_only before update or delete or truncate on public.booking_events for each statement execute function private.reject_audit_event_change();
revoke all on function private.guard_booking_snapshots() from public,anon,authenticated,service_role,edge_command;

create function authz.booking_access(p_booking uuid,p_permission text) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.service_bookings b where b.id=p_booking and ((b.client_user_id=(select auth.uid()) and (select authz.auth_is_active())) or authz.auth_brand_can(b.brand_id,b.branch_id,p_permission)))
$$;
create function authz.booking_brand_access(p_booking uuid,p_permission text) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.service_bookings b where b.id=p_booking and authz.auth_brand_can(b.brand_id,b.branch_id,p_permission))
$$;
create function authz.booking_private_access(p_booking uuid) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.service_bookings b where b.id=p_booking and ((b.client_user_id=(select auth.uid()) and (select authz.auth_is_active())) or (b.location_mode='CLIENT_HOME' and b.booking_status in ('CONFIRMED','COMPLETED') and authz.auth_brand_can(b.brand_id,b.branch_id,'BOOKINGS_MANAGE'))))
$$;
revoke all on function authz.booking_access(uuid,text), authz.booking_brand_access(uuid,text), authz.booking_private_access(uuid) from public,anon,authenticated,service_role,edge_command;
grant execute on function authz.booking_access(uuid,text), authz.booking_brand_access(uuid,text), authz.booking_private_access(uuid) to authenticated;
do $$ declare t text; begin foreach t in array array['service_bookings','booking_items','booking_item_allocations','booking_private_details','booking_deposits','booking_events','booking_disputes','booking_source_attributions','attribution_policy_versions','rebook_source_links'] loop
 execute format('alter table public.%I enable row level security',t);
 execute format('revoke all on public.%I from public,anon,authenticated,service_role,edge_command',t);
 end loop; end $$;
grant select on public.service_bookings,public.booking_items,public.booking_item_allocations,public.booking_private_details,public.booking_deposits,public.booking_disputes,public.booking_source_attributions,public.rebook_source_links to authenticated;
create policy booking_read on public.service_bookings for select to authenticated using (authz.booking_access(id,'BOOKINGS_VIEW'));
create policy item_read on public.booking_items for select to authenticated using (authz.booking_access(booking_id,'BOOKINGS_VIEW'));
create policy allocation_read on public.booking_item_allocations for select to authenticated using (exists(select 1 from public.booking_items i where i.id=booking_item_id and authz.booking_brand_access(i.booking_id,'BOOKINGS_VIEW')));
create policy private_read on public.booking_private_details for select to authenticated using (authz.booking_private_access(booking_id));
create policy deposit_read on public.booking_deposits for select to authenticated using (authz.booking_access(booking_id,'DEPOSITS_VERIFY'));
create policy dispute_read on public.booking_disputes for select to authenticated using (authz.booking_access(booking_id,'BOOKINGS_VIEW'));
create policy attribution_read on public.booking_source_attributions for select to authenticated using (authz.booking_brand_access(booking_id,'BOOKINGS_VIEW'));
create policy rebook_read on public.rebook_source_links for select to authenticated using (new_booking_id is not null and authz.booking_access(new_booking_id,'BOOKINGS_VIEW'));
-- Definer view is deliberately filtered itself; no caller can select the underlying note.
create view public.v_my_booking_events as select e.id,e.booking_id,e.event_type,e.from_status,e.to_status,e.actor_user_id,e.actor_kind,e.reason_code,
 case when authz.booking_brand_access(e.booking_id,'BOOKINGS_VIEW') then e.note else null::text end as note,e.request_id,e.created_at
 from public.booking_events e where authz.booking_access(e.booking_id,'BOOKINGS_VIEW');
create view public.v_my_bookings with (security_invoker=true) as select b.* from public.service_bookings b where b.client_user_id=(select auth.uid());
create view public.v_brand_bookings with (security_invoker=true) as select b.*, null::text as customer_phone from public.service_bookings b where authz.booking_brand_access(b.id,'BOOKINGS_VIEW');
revoke all on public.v_my_booking_events,public.v_my_bookings,public.v_brand_bookings from public,anon,authenticated,service_role,edge_command;
grant select on public.v_my_booking_events,public.v_my_bookings,public.v_brand_bookings to authenticated;
create function private.guard_attribution_policy() returns trigger language plpgsql set search_path='' as $$
begin raise exception 'attribution policy versions are immutable' using errcode='23514'; end $$;
create trigger attribution_policy_immutable before update or delete on public.attribution_policy_versions for each row execute function private.guard_attribution_policy();
revoke all on function private.guard_attribution_policy() from public,anon,authenticated,service_role,edge_command;


