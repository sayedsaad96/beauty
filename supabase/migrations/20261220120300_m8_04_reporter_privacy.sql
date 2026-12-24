-- Preserve the moderation projection and gate reporter identifiers separately.
create or replace function authz._admin_content_reports()
returns setof public.content_reports language sql stable security definer set search_path='' as $$
  select r.id,
    case when (select authz.auth_admin_can('SENSITIVE_REVEAL')) then r.reporter_user_id end,
    r.target_type,r.target_id,r.reason_code,r.note,r.report_status,r.moderation_case_id,r.created_at
  from public.content_reports r
  where (select authz.auth_admin_can('MODERATION_DECIDE'));
$$;
