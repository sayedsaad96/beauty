-- A model can discover only the proposal for her own agreement. The version
-- projections continue to apply their existing per-agreement terms permissions.
create function authz._collaboration_pending_amendments()
returns table(amendment_kind text, amendment_id uuid, session_id uuid, session_version integer,
  agreement_id uuid, agreement_version integer, agreement_version_id uuid,
  proposed_starts_at timestamptz, proposed_ends_at timestamptz, model_signed boolean, brand_signed boolean)
language sql stable security definer set search_path = '' as $$
  with pending as (
    select 'AGREEMENT' as kind, p.id as proposal_id, p.agreement_id,
      p.agreement_version_id, p.base_confirmed_version_id,
      null::timestamptz as starts_at, null::timestamptz as ends_at
    from private.collaboration_agreement_amendments p where p.status='AWAITING_APPROVALS'
    union all
    select 'SESSION', p.id, e.agreement_id, e.agreement_version_id, e.base_confirmed_version_id, p.starts_at, p.ends_at
    from private.collaboration_session_amendments p
    join private.collaboration_session_amendment_agreements e on e.amendment_id=p.id
    where p.status='AWAITING_APPROVALS'
  )
  select p.kind,p.proposal_id,s.id,s.version,a.id,a.version,p.agreement_version_id,p.starts_at,p.ends_at,
    exists(select 1 from public.agreement_signatures sig where sig.agreement_version_id=p.agreement_version_id and sig.party='MODEL'),
    exists(select 1 from public.agreement_signatures sig where sig.agreement_version_id=p.agreement_version_id and sig.party='BRAND')
  from pending p
  join public.collaboration_agreements a on a.id=p.agreement_id and a.confirmed_version_id=p.base_confirmed_version_id
  join public.collaboration_sessions s on s.id=a.session_id
  where (select authz.auth_is_active()) and s.session_status='SCHEDULED' and s.starts_at>statement_timestamp()
    and (a.agreement_status='CONFIRMED' or (p.kind='SESSION' and a.agreement_status='DISPUTED'))
    and (a.model_user_id=(select auth.uid())
      or authz.auth_brand_can(s.brand_id,s.branch_id,'COLLAB_CASTING_WRITE')
      or authz.auth_brand_can(s.brand_id,s.branch_id,'SIGN_COLLABORATION'));
$$;

revoke all on function authz._collaboration_pending_amendments()
  from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._collaboration_pending_amendments() to authenticated;

create view public.v_collaboration_pending_amendments with (security_invoker = true) as
select * from authz._collaboration_pending_amendments();
revoke all on public.v_collaboration_pending_amendments from public,anon,authenticated,service_role,edge_command;
grant select on public.v_collaboration_pending_amendments to authenticated;
