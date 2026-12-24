-- Keep the existing V1 CHECK that forbids enabling paid subscriptions or commission.
alter table public.app_config
  add column id uuid not null default gen_random_uuid() unique,
  add constraint app_config_billing_approval_private
    check (key<>'billing_approved' or (value_type='boolean' and not client_visible));

insert into public.app_config(key,value,value_type,description,client_visible)
values ('billing_approved','false','boolean','OD-13 billing approval recorded by a database operator',false)
on conflict (key) do nothing;

create function private.billing_is_approved() returns boolean
language sql stable set search_path='' as $$
  select exists (select 1 from public.app_config c where c.key='billing_approved' and c.value='true'::jsonb);
$$;

create or replace function command._flag_enabled(flag_key text) returns boolean
language sql stable security definer set search_path='' as $$
  select coalesce((
    select f.enabled and (f.stage<>'BILLING_GATED' or private.billing_is_approved())
    from private.flag_installation i join public.feature_flags f on f.environment=i.environment
    where i.singleton and f.key=flag_key
  ),false);
$$;

create function private.admin_flag_lock(p_flag public.feature_flags,p_installation text,p_billing_approved boolean)
returns text language sql immutable set search_path='' as $$
  select case
    when p_flag.locked_reason is not null then p_flag.locked_reason
    when p_flag.stage='BILLING_GATED' and not p_billing_approved then 'Billing is locked pending OD-13.'
    when p_flag.key='PAID_SUBSCRIPTIONS' then 'Paid subscriptions are unavailable in V1.'
    when p_flag.key='MARKETPLACE_COMMISSION' then 'Commission is unavailable in V1 and requires OD-14.'
    when p_flag.environment is distinct from p_installation then 'This flag belongs to another environment.'
    when p_flag.stage='P1' then 'Requires a P1 release.'
    when p_flag.key<>'model_registration_enabled' or p_flag.stage<>'P0_CONFIG'
      then 'Managed through a reviewed deployment.'
    else null
  end;
$$;

-- Only reviewed, non-secret settings appear in admin results. Numeric bounds
-- preserve the limits of the existing consumers. Rows with a lock are read-only.
create function private.admin_config_policy()
returns table(key text,min_value integer,max_value integer,locked_reason text)
language sql immutable set search_path='' as $$
  values
    ('booking_request_ttl_hours',1,168,null),
    ('hold_ttl_minutes',1,1440,null),
    ('no_show_grace_minutes',15,180,null),
    ('command_idempotency_retention_days',14,180,null),
    ('review_min_sample_for_average',3,50,null),
    ('attribution_ttl_days',1,30,null),
    ('max_image_bytes',1048576,3145728,null),
    ('max_image_edge_px',512,2048,null),
    ('service_completion_dispute_window_hours',null,null,'Dispute policy is managed through a reviewed deployment.'),
    ('collab_review_max_wait_days',null,null,'Review windows are managed through a reviewed deployment.'),
    ('collab_review_blind_days',null,null,'Review windows are managed through a reviewed deployment.'),
    ('collab_dispute_escalation_days',null,null,'Dispute policy is managed through a reviewed deployment.'),
    ('signed_url_ttl_seconds',null,null,'Signed URL lifetime is a security setting.'),
    ('otp_max_per_phone_per_hour',null,null,'OTP quotas are security settings.'),
    ('otp_max_per_device_per_day',null,null,'OTP quotas are security settings.'),
    ('directory_profile_views_per_brand_per_day',null,null,'Abuse limits are managed through a reviewed deployment.'),
    ('invites_per_brand_per_day_new',null,null,'Abuse limits are managed through a reviewed deployment.'),
    ('invites_per_brand_per_day_established',null,null,'Abuse limits are managed through a reviewed deployment.'),
    ('applications_per_model_per_day',null,null,'Abuse limits are managed through a reviewed deployment.'),
    ('reports_per_user_per_day',null,null,'Abuse limits are managed through a reviewed deployment.'),
    ('verification_attempts_per_day',null,null,'Verification limits are safety settings.'),
    ('verification_validity_days',null,null,'Verification validity is a safety setting.'),
    ('trust_min_portfolio_items',null,null,'Trust thresholds are safety settings.'),
    ('trust_min_account_age_days',null,null,'Trust thresholds are safety settings.'),
    ('billing_approved',null,null,'Requires the documented Owner, Finance and Play policy decision in OD-13.'),
    ('trial_duration_days',null,null,'Trial duration requires OD-13 and the billing release.');
$$;

create function command._admin_set_setting(req jsonb,p_scope text) returns jsonb
language plpgsql set search_path='' as $$
declare
  actor uuid := command._require_admin(p_scope,'FLAGS_MANAGE',true);
  p jsonb := req->'payload';
  reason_value text := btrim(p->>'reason_text');
  is_flag boolean := p_scope='admin.setFlag';
  setting_key text := p->>'key';
  requested_value jsonb := p->'value';
  target uuid;
  expected integer;
  rid uuid;
  idem uuid;
  installed_environment text;
  switch_on boolean;
  flag_row public.feature_flags%rowtype;
  config_row public.app_config%rowtype;
  policy record;
  amount numeric;
  before_state jsonb;
  after_state jsonb;
  next_version integer;
  audit_id uuid;
  result jsonb;
begin
  if req->>'command' is distinct from p_scope or jsonb_typeof(p) is distinct from 'object'
    or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or jsonb_typeof(req->'expected_version') is distinct from 'number'
    or req->>'expected_version' !~ '^[1-9][0-9]{0,9}$'
    or jsonb_typeof(p->'reason_text') is distinct from 'string' or char_length(reason_value) not between 1 and 500 then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_SETTING_REQUEST');
  end if;
  if is_flag then
    if jsonb_typeof(req->'aggregate_id') is distinct from 'string'
      or jsonb_typeof(p->'enabled') is distinct from 'boolean' or p-array['enabled','reason_text']<>'{}' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_SETTING_REQUEST');
    end if;
    target := (req->>'aggregate_id')::uuid;
    switch_on := (p->>'enabled')::boolean;
  else
    if req->'aggregate_id' is distinct from 'null'::jsonb or jsonb_typeof(p->'key') is distinct from 'string'
      or setting_key !~ '^[a-z][a-z0-9_]{0,79}$'
      or not (p ? 'value') or p-array['key','value','reason_text']<>'{}' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_SETTING_REQUEST');
    end if;
  end if;
  expected := (req->>'expected_version')::integer;
  rid := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  result := command._idempotency_begin(actor,p_scope,idem,encode(sha256(
    convert_to(jsonb_build_array(target,expected,p)::text,'UTF8')),'hex'));
  if result is not null then return result; end if;

  if is_flag then
    select i.environment into installed_environment from private.flag_installation i where i.singleton for share;
    select * into flag_row from public.feature_flags f where f.id=target for update;
    if not found then perform public.raise_command_error('NOT_FOUND','FLAG_NOT_FOUND'); end if;
    if flag_row.environment is distinct from installed_environment then
      perform public.raise_command_error('FORBIDDEN_SCOPE','FLAG_ENVIRONMENT_MISMATCH');
    end if;
    if flag_row.stage='BILLING_GATED' and switch_on and not private.billing_is_approved() then
      perform public.raise_command_error('ILLEGAL_TRANSITION','OD13_APPROVAL_REQUIRED');
    end if;
    if private.admin_flag_lock(flag_row,installed_environment,private.billing_is_approved()) is not null then
      perform public.raise_command_error('ILLEGAL_TRANSITION','FLAG_LOCKED');
    end if;
    if flag_row.version<>expected then
      perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT');
    end if;
    before_state := jsonb_build_object('key',flag_row.key,'environment',flag_row.environment,
      'enabled',flag_row.enabled,'version',flag_row.version);
    update public.feature_flags f set enabled=switch_on,version=f.version+1,updated_by=actor,updated_at=clock_timestamp()
    where f.id=target returning f.version into next_version;
    after_state := before_state || jsonb_build_object('enabled',switch_on,'version',next_version);
  else
    select * into policy from private.admin_config_policy() limits where limits.key=setting_key;
    if not found then perform public.raise_command_error('NOT_FOUND','CONFIG_NOT_FOUND'); end if;
    if policy.locked_reason is not null then
      perform public.raise_command_error('ILLEGAL_TRANSITION','CONFIG_LOCKED');
    end if;
    select * into config_row from public.app_config c where c.key=setting_key for update;
    if not found then perform public.raise_command_error('NOT_FOUND','CONFIG_NOT_FOUND'); end if;
    if config_row.version<>expected then
      perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT');
    end if;
    if config_row.value_type<>'number' or jsonb_typeof(requested_value) is distinct from 'number' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_CONFIG_VALUE');
    end if;
    amount := (requested_value #>> '{}')::numeric;
    if amount<>trunc(amount) or amount not between policy.min_value and policy.max_value then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_CONFIG_VALUE');
    end if;
    target := config_row.id;
    before_state := jsonb_build_object('key',config_row.key,'value',config_row.value,'version',config_row.version);
    update public.app_config c
      set value=to_jsonb(amount::integer),version=c.version+1,updated_by=actor,updated_at=clock_timestamp()
    where c.id=target returning c.version into next_version;
    after_state := before_state || jsonb_build_object('value',amount::integer,'version',next_version);
  end if;

  audit_id := command._audit(rid,actor,'ADMIN',p_scope,case when is_flag then 'feature_flag' else 'app_config' end,
    target,null,reason_value,before_state,after_state);
  result := jsonb_build_object('request_id',rid,'entity_id',target,'state','UPDATED',
    'version',next_version,'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,p_scope,idem,result);
  return result;
exception when invalid_text_representation or numeric_value_out_of_range then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_SETTING_REQUEST');
  return null;
end;
$$;

create function command.admin_set_flag(req jsonb) returns jsonb
language sql security definer set search_path='' as $$
  select command._admin_set_setting(req,'admin.setFlag');
$$;
create function command.admin_set_config(req jsonb) returns jsonb
language sql security definer set search_path='' as $$
  select command._admin_set_setting(req,'admin.setConfig');
$$;

create function authz._admin_feature_flags()
returns table(id uuid,key text,environment text,enabled boolean,stage text,locked_reason text,version integer)
language sql stable security definer set search_path='' as $$
  select f.id,f.key,f.environment,f.enabled,f.stage,
    private.admin_flag_lock(f,i.environment,(select private.billing_is_approved())),f.version
  from public.feature_flags f left join private.flag_installation i on i.singleton
  where (select authz.auth_admin_can('FLAGS_MANAGE') and authz.auth_is_active());
$$;
create function authz._admin_app_config()
returns table(key text,value jsonb,value_type text,description text,min_value integer,max_value integer,
  locked_reason text,version integer)
language sql stable security definer set search_path='' as $$
  select p.key,c.value,coalesce(c.value_type,'number'),coalesce(c.description,'Trial duration in days'),
    p.min_value,p.max_value,p.locked_reason,c.version
  from private.admin_config_policy() p left join public.app_config c on c.key=p.key
  where (c.key is not null or p.key='trial_duration_days')
    and (select authz.auth_admin_can('FLAGS_MANAGE') and authz.auth_is_active());
$$;

create view public.v_admin_feature_flags with (security_invoker=true) as select * from authz._admin_feature_flags();
create view public.v_admin_app_config with (security_invoker=true) as select * from authz._admin_app_config();

revoke all on function private.billing_is_approved(),private.admin_flag_lock(public.feature_flags,text,boolean),
  private.admin_config_policy(),command._admin_set_setting(jsonb,text),command.admin_set_flag(jsonb),command.admin_set_config(jsonb),
  authz._admin_feature_flags(),authz._admin_app_config() from public,anon,authenticated,service_role,edge_command;
revoke all on public.v_admin_feature_flags,public.v_admin_app_config from public,anon,authenticated,service_role,edge_command;
grant execute on function command.admin_set_flag(jsonb),command.admin_set_config(jsonb) to edge_command;
grant execute on function authz._admin_feature_flags(),authz._admin_app_config() to authenticated;
grant select on public.v_admin_feature_flags,public.v_admin_app_config to authenticated;
