-- Use the booking and address RLS policies for the home-visit card.
create view public.v_home_visit_card with (security_invoker=true) as
select b.id as booking_id,b.brand_id,b.branch_id,b.booking_status,b.client_area_id as area_id,
  b.scheduled_start_at,b.scheduled_end_at,p.address_text,p.address_notes
from public.service_bookings b
left join public.booking_private_details p on p.booking_id=b.id
where b.location_mode='CLIENT_HOME'
  and authz.booking_brand_access(b.id,'BOOKINGS_VIEW');

revoke all on public.v_home_visit_card from public,anon,authenticated,service_role,edge_command;
grant select on public.v_home_visit_card to authenticated;
