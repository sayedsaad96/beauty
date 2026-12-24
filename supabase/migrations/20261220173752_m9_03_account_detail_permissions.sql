-- Account search and both history tabs honor their separate staff grants.
create or replace function authz._admin_account_detail(p_user_id uuid)
returns jsonb language sql stable security definer set search_path='' as $$
  select jsonb_build_object(
    'account',to_jsonb(p)-array['name_norm','area_search'],
    'restrictions',coalesce((
      select jsonb_agg(to_jsonb(r) order by r.starts_at desc,r.id) from (
        select id,scope,reason_code,starts_at,ends_at from public.account_restrictions
        where subject_type='USER' and subject_id=p.id order by starts_at desc,id limit 50
      ) r
    ),'[]'),
    'brands',coalesce((
      select jsonb_agg(jsonb_build_object(
        'id',b.id,'name',b.name,'status',b.brand_status,'trust_status',b.trust_status,'member_role',m.member_role,
        'branches',(select count(*) from public.branches branch where branch.brand_id=b.id and branch.status='ACTIVE'),
        'services',(select count(*) from public.services s where s.brand_id=b.id and s.is_active),
        'benefit_source',entitlement.value->>'source','benefit_expires_at',entitlement.value->'expires_at'
      ) order by b.name,b.id)
      from public.brand_memberships m join public.brands b on b.id=m.brand_id
      cross join lateral (select command._effective_entitlement(b.id) as value) entitlement
      where m.user_id=p.id and m.status='ACTIVE'
    ),'[]'),
    'model',(
      select jsonb_build_object('status',m.status,'eligibility',m.eligibility_state,'directory_visible',m.directory_visible,
        'verification_status',(
          select case when v.result='PASSED' and v.expires_at<=statement_timestamp() then 'EXPIRED' else v.result::text end
          from public.verification_checks v where v.subject_user_id=p.id and v.reference_media_version=m.profile_photo_version
          order by v.created_at desc,v.id desc limit 1
        ))
      from public.model_profiles m where m.user_id=p.id
    ),
    'booking_counts',coalesce((
      select jsonb_object_agg(b.booking_status,b.total) from (
        select booking_status,count(*) as total from public.service_bookings
        where client_user_id=p.id or created_by_user_id=p.id group by booking_status
      ) b
    ),'{}'),
    'collaboration_counts',coalesce((
      select jsonb_object_agg(a.agreement_status,a.total) from (
        select agreement_status,count(*) as total from public.collaboration_agreements c
        where c.model_user_id=p.id or c.brand_id in (
          select m.brand_id from public.brand_memberships m where m.user_id=p.id and m.status='ACTIVE' and m.member_role='OWNER'
        ) group by agreement_status
      ) a
    ),'{}'),
    'moderation',coalesce((
      select jsonb_agg(to_jsonb(c) order by c.created_at desc,c.id) from (
        select id,case_code,category,severity,case_status,decision_code,appeal_of_case_id,created_at,decided_at
        from public.moderation_cases where subject_user_id=p.id
          and (select authz.auth_admin_can('MODERATION_DECIDE'))
        order by created_at desc,id limit 50
      ) c
    ),'[]'),
    'audit',coalesce((
      select jsonb_agg(to_jsonb(a) order by a.created_at desc,a.id) from (
        select e.id,e.action_code,e.target_type,e.target_id,e.reason_code,e.created_at from public.audit_events e
        where (select authz.auth_admin_can('AUDIT_READ'))
          and ((e.target_type='account' and e.target_id=p.id) or exists (
          select 1 from public.account_restrictions r where r.subject_type='USER' and r.subject_id=p.id
            and e.target_type='account_restriction' and r.id=e.target_id
        ))
        order by e.created_at desc,e.id limit 50
      ) a
    ),'[]')
  )
  from private.admin_account_projection p
  where p.id=p_user_id and (select authz.auth_admin_can('ACCOUNT_RESTRICT'));
$$;
