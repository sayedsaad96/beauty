alter table public.brand_customers add column version integer not null default 1 check (version>0);
grant select(version) on public.brand_customers to authenticated;

create or replace view public.v_brand_customers with (security_invoker=true) as
select c.id,c.brand_id,c.display_name,authz.crm_customer_phone(c.brand_id,c.id) as phone_e164,
  c.phone_source,c.linked_user_id,c.collection_purpose,c.created_via,c.erased_at,c.created_at,c.version
from public.brand_customers c;

-- Serialize a new booking against erasure of its customer record.
create function private.require_live_booking_customer()
returns trigger language plpgsql security definer set search_path='' as $$
declare customer_erased_at timestamptz;
begin
  if new.brand_customer_id is not null then
    select c.erased_at into customer_erased_at from public.brand_customers c
    where c.id=new.brand_customer_id and c.brand_id=new.brand_id for share;
    if customer_erased_at is not null then
      perform public.raise_command_error('FORBIDDEN_SCOPE','CUSTOMER_NOT_AUTHORIZED');
    end if;
  end if;
  return new;
end;
$$;
revoke all on function private.require_live_booking_customer() from public,anon,authenticated,service_role,edge_command;
create trigger booking_customer_not_erased before insert or update of brand_customer_id on public.service_bookings
for each row execute function private.require_live_booking_customer();

create function command.crm_customer_command(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  scope text := req->>'command';
  actor uuid;
  p jsonb := req->'payload';
  brand uuid;
  customer_id uuid;
  branch uuid;
  req_id uuid;
  idem uuid;
  expected integer;
  customer public.brand_customers%rowtype;
  result jsonb;
  audit_id uuid;
  state text;
  output_id uuid;
  allowed text[];
begin
  allowed := case scope
    when 'crm.upsertCustomer' then array['brand_id','display_name','phone_e164']
    when 'crm.addNote' then array['brand_id','branch_id','body']
    when 'crm.eraseCustomer' then array['brand_id']
    when 'crm.recordConsent' then array['brand_id','consent_type','granted']
    else null end;
  if allowed is null then perform public.raise_command_error('FORBIDDEN_SCOPE','CRM_COMMAND_NOT_ALLOWED'); end if;
  actor := command._require_authenticated_actor(scope);
  if not (req ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'])
    or jsonb_typeof(p) is distinct from 'object' or p-allowed <> '{}'::jsonb
    or jsonb_typeof(p->'brand_id') is distinct from 'string'
    or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CRM_REQUEST');
  end if;
  brand := (p->>'brand_id')::uuid;
  customer_id := (req->>'aggregate_id')::uuid;
  req_id := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;

  if customer_id is not null then
    if jsonb_typeof(req->'expected_version') is distinct from 'number'
      or coalesce(req->>'expected_version','') !~ '^[1-9][0-9]{0,9}$' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_CRM_VERSION');
    end if;
    expected := (req->>'expected_version')::integer;
  elsif scope<>'crm.upsertCustomer' or req->'expected_version'<>'null'::jsonb then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_CRM_REQUEST');
  end if;

  case scope
  when 'crm.upsertCustomer' then
    if jsonb_typeof(p->'display_name') is distinct from 'string'
      or char_length(btrim(p->>'display_name')) not between 1 and 100
      or (p ? 'phone_e164' and p->'phone_e164'<>'null'::jsonb
        and (jsonb_typeof(p->'phone_e164')<>'string' or p->>'phone_e164' !~ '^\+[1-9][0-9]{1,14}$')) then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_CRM_CUSTOMER');
    end if;
  when 'crm.addNote' then
    if jsonb_typeof(p->'body') is distinct from 'string' or char_length(btrim(p->>'body')) not between 1 and 500
      or jsonb_typeof(p->'branch_id') is distinct from 'string' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_CRM_NOTE');
    end if;
    branch := (p->>'branch_id')::uuid;
  when 'crm.recordConsent' then
    if coalesce(p->>'consent_type','') not in ('CONTACT_FOR_BOOKING','REMINDERS')
      or jsonb_typeof(p->'granted') is distinct from 'boolean' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_CRM_CONSENT');
    end if;
  else
    null;
  end case;

  perform 1 from public.profiles where user_id=actor for no key update;
  perform command._assert_active_actor(actor);
  perform 1 from public.brand_memberships m where m.brand_id=brand and m.user_id=actor
    and m.member_role='OWNER' and m.status='ACTIVE' for share;
  if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','CRM_OWNER_REQUIRED'); end if;

  result := command._idempotency_begin(actor,scope,idem,
    encode(sha256(convert_to(jsonb_build_array(customer_id,expected,p)::text,'UTF8')),'hex'));
  if result is not null then return result; end if;
  perform command._rate_limit(scope || ':' || actor::text,60,60);

  if customer_id is not null then
    select * into customer from public.brand_customers c where c.id=customer_id and c.brand_id=brand for update;
    if not found or customer.erased_at is not null then
      perform public.raise_command_error('NOT_FOUND','CRM_CUSTOMER_NOT_FOUND');
    end if;
    if customer.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','CRM_CUSTOMER_VERSION_CHANGED'); end if;
  end if;

  case scope
    when 'crm.upsertCustomer' then
      if customer_id is null then
        insert into public.brand_customers(brand_id,display_name,phone_e164,phone_source,created_via)
        values (brand,btrim(p->>'display_name'),p->>'phone_e164',
          case when p->>'phone_e164' is not null then 'ENTERED_BY_BRAND' end,'BUSINESS_APP')
        returning * into customer;
      else
        if customer.created_via<>'BUSINESS_APP' then
          perform public.raise_command_error('FORBIDDEN_SCOPE','CRM_LINKED_IDENTITY_READ_ONLY');
        end if;
        update public.brand_customers c set display_name=btrim(p->>'display_name'),
          phone_e164=case when p ? 'phone_e164' then p->>'phone_e164' else c.phone_e164 end,
          phone_source=case when p ? 'phone_e164' then
            case when p->>'phone_e164' is not null then 'ENTERED_BY_BRAND' end else c.phone_source end,
          version=c.version+1 where c.id=customer_id returning * into customer;
      end if;
      state := 'SAVED';
      output_id := customer.id;
    when 'crm.addNote' then
      if not exists(select 1 from public.branches b where b.id=branch and b.brand_id=brand and b.status='ACTIVE') then
        perform public.raise_command_error('NOT_FOUND','CRM_BRANCH_NOT_FOUND');
      end if;
      insert into public.brand_customer_notes(brand_id,brand_customer_id,branch_id,body,created_by)
      values (brand,customer_id,branch,btrim(p->>'body'),actor) returning id into output_id;
      state := 'NOTE_ADDED';
    when 'crm.recordConsent' then
      insert into public.customer_consents(brand_id,brand_customer_id,consent_type,granted,recorded_by)
      values (brand,customer_id,p->>'consent_type',(p->>'granted')::boolean,actor) returning id into output_id;
      state := 'CONSENT_RECORDED';
    when 'crm.eraseCustomer' then
      update public.brand_customers c set display_name='عميلة محذوفة',phone_e164=null,
        phone_source=null,linked_user_id=null,erased_at=clock_timestamp(),version=c.version+1
      where c.id=customer_id returning * into customer;
      delete from public.brand_customer_notes n where n.brand_id=brand and n.brand_customer_id=customer_id;
      update public.booking_private_details d set contact_phone_e164=null
      from public.service_bookings b
      where b.id=d.booking_id and b.brand_id=brand and b.brand_customer_id=customer_id
        and d.contact_phone_e164 is not null;
      state := 'ERASED';
      output_id := customer.id;
  end case;

  audit_id := command._audit(req_id,actor,'USER',scope,'brand_customer',customer.id,
    null,null,null,jsonb_build_object('state',state,'version',customer.version));
  result := jsonb_build_object('request_id',req_id,'entity_id',output_id,'state',state,
    'version',customer.version,'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_CRM_REQUEST');
  return null;
end;
$$;
revoke all on function command.crm_customer_command(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.crm_customer_command(jsonb) to edge_command;
