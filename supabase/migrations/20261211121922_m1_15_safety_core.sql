create type public.moderation_category as enum (
  'FIRST_CASTING_REVIEW', 'BRAND_TRUST_REVIEW', 'REPORT', 'RIGHTS',
  'IMPERSONATION', 'PRIVACY', 'HOME_VISIT_SAFETY', 'APPEAL', 'OWNERSHIP_RECOVERY'
);
create type public.severity as enum ('CRITICAL', 'HIGH', 'MEDIUM', 'NORMAL');
create type public.moderation_case_status as enum (
  'OPEN', 'IN_REVIEW', 'CHANGES_REQUESTED', 'PENDING_SECOND_REVIEW', 'DECIDED', 'CLOSED'
);
create type public.report_status as enum ('SUBMITTED', 'LINKED_TO_CASE', 'CLOSED');

create table public.moderation_cases (
  id uuid primary key default gen_random_uuid(),
  case_code text not null unique check (btrim(case_code) <> ''),
  category public.moderation_category not null,
  severity public.severity not null,
  target_type text not null check (target_type in ('USER','BRAND','MODEL_PROFILE','PORTFOLIO_ITEM','CASTING','SERVICE_REVIEW','COLLAB_REVIEW','BOOKING','SESSION','AGREEMENT')),
  target_id uuid not null,
  subject_user_id uuid references auth.users(id) on delete set null,
  case_status public.moderation_case_status not null default 'OPEN',
  decision_code text,
  decision_reason text,
  assigned_to uuid references auth.users(id) on delete set null,
  decided_by uuid references auth.users(id) on delete set null,
  decided_at timestamptz,
  second_reviewer_id uuid references auth.users(id) on delete set null,
  appeal_of_case_id uuid references public.moderation_cases(id),
  version integer not null default 1 check (version > 0),
  created_at timestamptz not null default now()
);
create index moderation_cases_subject_idx on public.moderation_cases(subject_user_id) where subject_user_id is not null;
create table public.content_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_user_id uuid not null references auth.users(id),
  target_type text not null check (target_type in ('USER','BRAND','MODEL_PROFILE','PORTFOLIO_ITEM','CASTING','SERVICE_REVIEW','COLLAB_REVIEW','BOOKING','SESSION','AGREEMENT')),
  target_id uuid not null,
  reason_code text not null check (btrim(reason_code) <> ''),
  note text,
  report_status public.report_status not null default 'SUBMITTED',
  moderation_case_id uuid references public.moderation_cases(id),
  created_at timestamptz not null default now()
);
create index content_reports_reporter_idx on public.content_reports(reporter_user_id);
create index content_reports_case_idx on public.content_reports(moderation_case_id) where moderation_case_id is not null;

alter table public.content_reports enable row level security;
alter table public.moderation_cases enable row level security;
revoke all on public.content_reports, public.moderation_cases from public, anon, authenticated, service_role, edge_command;

-- Each function returns a narrow projection and performs its own authorization;
-- views use invoker security, and neither clients nor staff get raw table grants.
create function authz._my_reports()
returns table (id uuid, report_status public.report_status, created_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select r.id, r.report_status, r.created_at from public.content_reports r
  where r.reporter_user_id = (select auth.uid());
$$;
create function authz._my_moderation_decisions()
returns table (id uuid, case_code text, decision_code text, decision_reason text, decided_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select c.id, c.case_code, c.decision_code, c.decision_reason, c.decided_at
  from public.moderation_cases c
  where c.subject_user_id = (select auth.uid())
    and c.case_status in ('DECIDED', 'CLOSED') and c.decision_code is not null;
$$;
create function authz._admin_content_reports()
returns setof public.content_reports language sql stable security definer set search_path = '' as $$
  select r.* from public.content_reports r where (select authz.auth_admin_can('MODERATION_DECIDE'));
$$;
create function authz._admin_moderation_cases()
returns setof public.moderation_cases language sql stable security definer set search_path = '' as $$
  select c.* from public.moderation_cases c where (select authz.auth_admin_can('MODERATION_DECIDE'));
$$;
revoke all on function authz._my_reports(), authz._my_moderation_decisions(), authz._admin_content_reports(), authz._admin_moderation_cases() from public, anon, authenticated, service_role, edge_command;
grant execute on function authz._my_reports(), authz._my_moderation_decisions(), authz._admin_content_reports(), authz._admin_moderation_cases() to authenticated;
create view public.v_my_reports with (security_invoker = true) as select * from authz._my_reports();
create view public.v_my_moderation_decisions with (security_invoker = true) as select * from authz._my_moderation_decisions();
create view public.v_admin_content_reports with (security_invoker = true) as select * from authz._admin_content_reports();
create view public.v_admin_moderation_cases with (security_invoker = true) as select * from authz._admin_moderation_cases();
revoke all on public.v_my_reports, public.v_my_moderation_decisions, public.v_admin_content_reports, public.v_admin_moderation_cases from public, anon, authenticated, service_role, edge_command;
grant select on public.v_my_reports, public.v_my_moderation_decisions, public.v_admin_content_reports, public.v_admin_moderation_cases to authenticated;
create policy content_reports_admin_read on public.content_reports for select to authenticated
  using ((select authz.auth_admin_can('MODERATION_DECIDE')));
create policy moderation_cases_admin_read on public.moderation_cases for select to authenticated
  using ((select authz.auth_admin_can('MODERATION_DECIDE')));
