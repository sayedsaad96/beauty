-- Project only identifiers and action metadata. Never expose audit snapshots or reasons.
create view public.v_brand_activity with (security_barrier=true) as
select e.id, x.brand_id, m.user_id as actor_user_id, p.display_name as actor_name,
  e.action_code, e.target_type, e.target_id, e.created_at
from public.audit_events e
cross join lateral (
 select case e.target_type
  when 'brand' then (select id from public.brands where id=e.target_id)
  when 'brand_membership' then (select brand_id from public.brand_memberships where id=e.target_id)
  when 'branch' then (select brand_id from public.branches where id=e.target_id)
  when 'service' then (select brand_id from public.services where id=e.target_id)
  when 'branch_service' then (select brand_id from public.branch_services where id=e.target_id)
  when 'policy' then (select brand_id from public.policies where id=e.target_id)
  when 'booking' then (select brand_id from public.service_bookings where id=e.target_id)
 end as brand_id
) x
left join public.brand_memberships m on m.brand_id=x.brand_id and m.user_id=e.actor_user_id
left join public.profiles p on p.user_id=m.user_id
where x.brand_id is not null and authz.auth_brand_role(x.brand_id)='OWNER'
 and (e.action_code like 'brand.%' or e.action_code like 'team.%' or e.action_code like 'member.%'
   or e.action_code like 'branch.%' or e.action_code like 'branchService.%' or e.action_code like 'service.%'
   or e.action_code like 'policy.%' or e.action_code like 'BOOKING_%'
   or e.action_code like 'DEPOSIT_%' or e.action_code like 'REFUND_%');
revoke all on public.v_brand_activity from public, anon, authenticated, service_role, edge_command;
grant select on public.v_brand_activity to authenticated;


