-- Keep raw tables behind narrowly granted authz functions and expose filtered invoker views.
create function authz._my_booking_events()
returns table (id uuid, booking_id uuid, event_type text, from_status text, to_status text, actor_user_id uuid, actor_kind text, reason_code text, note text, request_id uuid, created_at timestamptz)
language sql stable security definer set search_path = '' as $projection$
select e.id,e.booking_id,e.event_type,e.from_status,e.to_status,e.actor_user_id,e.actor_kind,e.reason_code,
 case when authz.booking_brand_access(e.booking_id,'BOOKINGS_VIEW') then e.note else null::text end as note,e.request_id,e.created_at
 from public.booking_events e where authz.booking_access(e.booking_id,'BOOKINGS_VIEW');
$projection$;
revoke all on function authz._my_booking_events()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._my_booking_events() to authenticated;

create or replace view public.v_my_booking_events
with (security_invoker = true, security_barrier = true) as
select * from authz._my_booking_events();

create function authz._brand_activity()
returns table (id uuid, brand_id uuid, actor_user_id uuid, actor_name text, action_code text, target_type text, target_id uuid, created_at timestamptz)
language sql stable security definer set search_path = '' as $projection$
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
$projection$;
revoke all on function authz._brand_activity()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._brand_activity() to authenticated;

create or replace view public.v_brand_activity
with (security_invoker = true, security_barrier = true) as
select * from authz._brand_activity();

create function authz._public_service_reviews()
returns table (id uuid, brand_id uuid, branch_id uuid, rating integer, body text, created_at timestamptz, author_name text, reply_body text, replied_at timestamptz)
language sql stable security definer set search_path = '' as $projection$
select r.id,r.brand_id,r.branch_id,r.rating,r.body,r.created_at,
  case when split_part(names.value,' ',1) ~ '^[[:alpha:]ء-ي]{1,32}$' then
    split_part(names.value,' ',1) || case when cardinality(tokens.words)>1
      and tokens.words[cardinality(tokens.words)] ~ '^[[:alpha:]ء-ي]{1,32}$'
      then ' ' || left(tokens.words[cardinality(tokens.words)],1) || '.' else '' end
    else 'عميلة موثّقة' end as author_name,
  a.body as reply_body,a.created_at as replied_at
from public.service_reviews r
join public.public_brand_projection projection on projection.id=r.brand_id
join public.service_bookings b on b.id=r.booking_id and b.review_eligible_at is not null
left join public.profiles p on p.user_id=r.client_user_id and p.account_status='ACTIVE'
left join public.service_review_responses a on a.review_id=r.id
cross join lateral (select regexp_replace(btrim(p.display_name),'[[:space:]]+',' ','g') as value) names
cross join lateral (select string_to_array(names.value,' ') as words) tokens
where r.status='PUBLISHED';
$projection$;
revoke all on function authz._public_service_reviews()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._public_service_reviews() to anon, authenticated;

create or replace view public.v_public_service_reviews
with (security_invoker = true, security_barrier = true) as
select * from authz._public_service_reviews();

-- Preserve the OR semantics of the existing permissive read policies.
alter policy trust_checks_owner_read on public.brand_trust_checks
using (authz.auth_brand_role(brand_id) = 'OWNER' or (select authz.auth_admin_can('MODERATION_DECIDE')));
drop policy trust_checks_staff_read on public.brand_trust_checks;

alter policy rebook_read on public.rebook_source_links using (
  (new_booking_id is not null and authz.booking_access(new_booking_id, 'BOOKINGS_VIEW'))
  or (source_type = 'AGREEMENT' and authz.can_read_collaboration_rebook(new_agreement_id, source_id))
);
drop policy collaboration_rebook_read on public.rebook_source_links;
