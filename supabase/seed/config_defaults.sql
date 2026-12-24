do $$
begin
  if coalesce(current_setting('beauty.seed_environment', true), '') not in ('local', 'dev', 'staging', 'prod') then
    raise exception 'beauty.seed_environment must be local, dev, staging, or prod';
  end if;
end
$$;

-- Insert-only seeds preserve operator edits on subsequent runs.
insert into public.service_categories (slug, name_ar, icon_key, sort) values
  ('bridal', 'زفاف وعرائس', 'bridal', 1),
  ('evening-engagement', 'سواريه وخطوبة', 'evening', 2),
  ('editorial', 'تصوير تحريري', 'editorial', 3),
  ('hair', 'شعر وتصفيف', 'hair', 4),
  ('skin-care', 'عناية بالبشرة', 'skin_care', 5)
on conflict (slug) do nothing;

-- Values are tunable pilot defaults (OD-10). Only UX values are client-visible.
insert into public.app_config (key, value, value_type, description, client_visible) values
  ('booking_request_ttl_hours', '24', 'number', 'Booking request lifetime in hours', false),
  ('hold_ttl_minutes', '60', 'number', 'Temporary hold lifetime in minutes', false),
  ('no_show_grace_minutes', '30', 'number', 'Minutes after scheduled start before a no-show can be marked', false),
  ('command_idempotency_retention_days', '30', 'number', 'Days to retain completed command idempotency outcomes', false),
  ('service_completion_dispute_window_hours', '72', 'number', 'Service completion dispute window in hours', false),
  ('collab_review_max_wait_days', '14', 'number', 'Maximum collaboration review wait in days', false),
  ('collab_review_blind_days', '7', 'number', 'Collaboration blind review window in days', false),
  ('collab_dispute_escalation_days', '30', 'number', 'Collaboration dispute escalation in days', false),
  ('attribution_ttl_days', '7', 'number', 'Attribution lifetime in days', false),
  ('review_min_sample_for_average', '3', 'number', 'Minimum reviews to display an average', true),
  ('signed_url_ttl_seconds', '300', 'number', 'Signed URL lifetime in seconds', false),
  ('otp_max_per_phone_per_hour', '5', 'number', 'OTP requests per phone per hour', false),
  ('otp_max_per_device_per_day', '10', 'number', 'OTP requests per device per day', false),
  ('directory_profile_views_per_brand_per_day', '200', 'number', 'Daily directory profile views per brand', false),
  ('invites_per_brand_per_day_new', '10', 'number', 'Daily invites per new brand', false),
  ('invites_per_brand_per_day_established', '40', 'number', 'Daily invites per established brand', false),
  ('applications_per_model_per_day', '20', 'number', 'Daily applications per model', false),
  ('reports_per_user_per_day', '20', 'number', 'Daily reports per user', false),
  ('verification_attempts_per_day', '3', 'number', 'Daily verification attempts', false),
  ('verification_validity_days', '365', 'number', 'Verification validity in days', false),
  ('max_image_bytes', '3145728', 'number', 'Maximum image size in bytes (3 MiB)', true),
  ('max_image_edge_px', '2048', 'number', 'Maximum image edge in pixels', true)
on conflict (key) do nothing;

-- Local uses the dev flag namespace; each invocation seeds only its own environment.
insert into public.feature_flags (key, environment, enabled, stage, locked_reason, client_visible)
select seed.key,
  case current_setting('beauty.seed_environment', true) when 'local' then 'dev' else current_setting('beauty.seed_environment', true) end,
  seed.enabled, seed.stage, seed.locked_reason, seed.client_visible
from (values
  ('PAID_SUBSCRIPTIONS', false, 'BILLING_GATED', null, true),
  ('MARKETPLACE_COMMISSION', false, 'BILLING_GATED', null, false),
  ('PORTFOLIO_VIDEO', false, 'P1', null, true),
  ('editorial_collections_rail', false, 'P1', null, true),
  ('first_casting_review_required', true, 'P0_CONFIG', 'First and high-risk casting review is mandatory.', false),
  ('collaborations_enabled', true, 'P0_CONFIG', null, true),
  ('model_registration_enabled', true, 'P0_CONFIG', null, true)
) as seed(key, enabled, stage, locked_reason, client_visible)
on conflict (key, environment) do nothing;

insert into public.eligibility_policies (version, rules, status, legal_ref)
values (1, '{"min_registration_age":18,"contract_age_rule":"UNRESOLVED_18_20_BLOCKED"}', 'APPROVED', 'OD-01 pending')
on conflict (version) do nothing;
