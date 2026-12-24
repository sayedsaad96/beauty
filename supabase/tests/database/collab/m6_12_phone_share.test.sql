begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions,public,pg_catalog;
set local beauty.seed_environment = 'local';
select no_plan();
grant execute on all functions in schema extensions to authenticated;
\ir ../../fixtures/m6_05_castings_http.sql
\ir ../../fixtures/m6_12_phone_share_http.sql

create function pg_temp.agreement(n integer) returns uuid language sql immutable as $$
  select ('61200000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid;
$$;
create function pg_temp.identity(who text) returns uuid language sql immutable as $$
  select case who when 'owner' then '60300000-0000-4000-8000-000000000001'::uuid
    when 'outside' then '60300000-0000-4000-8000-000000000002'::uuid
    when 'manager' then '60300000-0000-4000-8000-000000000004'::uuid
    when 'model' then '60500000-0000-4000-8000-000000000001'::uuid
    when 'other_model' then '60500000-0000-4000-8000-000000000002'::uuid end;
$$;
create function pg_temp.request(scope text,agreement_id uuid,payload jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('command',scope,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
    'aggregate_id',a.id,'expected_version',a.version,'payload',payload)
  from public.collaboration_agreements a where a.id=agreement_id;
$$;
create function pg_temp.invoke(who text,scope text,req jsonb) returns jsonb language plpgsql as $$
declare error_code text;
begin
  perform set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated',
    'actor_id',pg_temp.identity(who),'aal','aal1','scope',scope,
    'transaction_id',pg_current_xact_id()::text)::text,true);
  case scope
    when 'collab.grantPhoneShare' then return command.collab_grant_phone_share(req);
    when 'collab.revokePhoneShare' then return command.collab_revoke_phone_share(req);
    when 'collab.revealContact' then return command.collab_reveal_contact(req);
  end case;
exception when sqlstate 'P0001' then
  get stacked diagnostics error_code=pg_exception_detail;
  return jsonb_build_object('error',jsonb_build_object('code',error_code,'message',sqlerrm));
end;
$$;
create function pg_temp.call_phone(who text,scope text,n integer default 31) returns jsonb language sql as $$
  select pg_temp.invoke(who,scope,pg_temp.request(scope,pg_temp.agreement(n)));
$$;

select ok(has_function_privilege('edge_command','command.collab_reveal_contact(jsonb)','execute')
  and not has_function_privilege('authenticated','command.collab_reveal_contact(jsonb)','execute')
  and not has_function_privilege('anon','command.collab_grant_phone_share(jsonb)','execute')
  and not has_table_privilege('authenticated','public.phone_share_consents','select'),
  'phone sharing is accessible only through the authorized Edge commands');
select ok(pg_temp.call_phone('model','collab.grantPhoneShare',33) ? 'error',
  'before confirmation a model cannot grant contact consent');
select ok(pg_temp.call_phone('owner','collab.revealContact',33) ? 'error',
  'before confirmation a brand cannot reveal a contact');
select ok(pg_temp.call_phone('owner','collab.revealContact') ? 'error','confirmed agreement still requires explicit consent');
select is(pg_temp.invoke('model','collab.grantPhoneShare',pg_temp.request('collab.grantPhoneShare',
  pg_temp.agreement(31),'{"party_user_id":"60300000-0000-4000-8000-000000000001"}')) #>> '{error,code}',
  'VALIDATION_ERROR','caller cannot choose whose phone to share');
select ok(pg_temp.call_phone('other_model','collab.grantPhoneShare') ? 'error',
  'another model in the same session cannot alter consent');

create temp table original_grant as select pg_temp.request('collab.grantPhoneShare',pg_temp.agreement(31)) body;
select is((select pg_temp.invoke('model','collab.grantPhoneShare',body)->>'state' from original_grant),
  'GRANTED','model consents to sharing her verified phone');
select ok(pg_temp.call_phone('model','collab.revealContact') ? 'error',
  'a model sharing her own phone cannot reveal the brand contact');
select ok(pg_temp.call_phone('outside','collab.revealContact') ? 'error','a different brand cannot reveal the model contact');
select ok(pg_temp.call_phone('manager','collab.revealContact') ? 'error','a contact grant on another branch is insufficient');
select ok(pg_temp.call_phone('owner','collab.revealContact',32) ? 'error','one model consent never crosses to another agreement');

insert into public.branch_permissions(membership_id,branch_id,permission)
select id,'60300000-0000-4000-8000-000000000021','COLLAB_CONTACT_VIEW' from public.brand_memberships
where user_id=pg_temp.identity('manager');
select is((pg_temp.call_phone('manager','collab.revealContact')->>'next_action')::jsonb->>'phone_e164',
  '+12025550181','a brand member with the correct branch contact permission can reveal the model number');
select ok(pg_temp.call_phone('manager','collab.grantPhoneShare') ? 'error',
  'contact permission does not let a manager consent for the confirming brand signer');
select is(pg_temp.call_phone('owner','collab.grantPhoneShare')->>'state','GRANTED',
  'the brand signer can share her own verified phone');
select is((pg_temp.call_phone('model','collab.revealContact')->>'next_action')::jsonb->>'phone_e164',
  '+12025550131','model can now reveal the consenting brand signer number');
select is((pg_temp.call_phone('model','collab.revealContact')->>'next_action')::jsonb->>'whatsapp_url',
  'https://wa.me/12025550131','WhatsApp data points to an exact number and contains no automatic send');

create temp table old_reveal as select pg_temp.request('collab.revealContact',pg_temp.agreement(31)) body;
select is((select pg_temp.invoke('owner','collab.revealContact',body)->>'state' from old_reveal),'REVEALED',
  'owner can reveal while the model consent remains active');
select is(pg_temp.call_phone('model','collab.revokePhoneShare')->>'state','REVOKED','model revokes only her own consent');
select ok((select pg_temp.invoke('owner','collab.revealContact',body) ? 'error' from old_reveal),
  'an identical reveal request cannot replay a phone after consent was revoked');
select is(pg_temp.call_phone('model','collab.revealContact')->>'state',
  'REVEALED','revoking model consent leaves the brand direction intact');

select is(pg_temp.call_phone('model','collab.grantPhoneShare')->>'state','GRANTED','model can grant again explicitly');
update auth.users set phone='+12025550183',phone_confirmed_at=clock_timestamp() where id=pg_temp.identity('model');
select ok(pg_temp.call_phone('owner','collab.revealContact') ? 'error',
  'a previous consent cannot disclose a newly verified number');
set local role authenticated;
set local request.jwt.claim.sub = '60500000-0000-4000-8000-000000000001';
select ok((select revoked_at is not null from public.v_phone_share_consents
  where agreement_id='61200000-0000-4000-8000-000000000031' and party_user_id=auth.uid()),
  'the consent view shows the previous phone consent as revoked');
reset role;
select pg_temp.invoke('model','collab.grantPhoneShare',body) from original_grant;
select ok(pg_temp.call_phone('owner','collab.revealContact') ? 'error',
  'replaying a pre-change grant cannot share a new number');
select is(pg_temp.call_phone('model','collab.grantPhoneShare')->>'state','GRANTED','fresh consent shares the current number');
select is((pg_temp.call_phone('owner','collab.revealContact')->>'next_action')::jsonb->>'phone_e164',
  '+12025550183','fresh consent exposes only the current verified number');
select is(pg_temp.call_phone('owner','collab.revokePhoneShare')->>'state','REVOKED',
  'the brand signer can revoke her own consent');
select ok(pg_temp.call_phone('model','collab.revealContact') ? 'error',
  'the model loses access to the brand phone when the signer revokes consent');
select is(pg_temp.call_phone('owner','collab.revealContact')->>'state','REVEALED',
  'revoking the brand consent leaves the model direction intact');
update public.collaboration_agreements set agreement_status='DISPUTED' where id=pg_temp.agreement(31);
select ok(pg_temp.call_phone('owner','collab.revealContact') ? 'error','disputed agreement blocks phone reveal');
update public.collaboration_agreements set agreement_status='CONFIRMED' where id=pg_temp.agreement(31);
delete from public.branch_permissions
where permission='COLLAB_CONTACT_VIEW' and branch_id='60300000-0000-4000-8000-000000000021';
select ok(pg_temp.call_phone('manager','collab.revealContact') ? 'error','permission removal is effective on the next request');

select ok((select count(*) from public.audit_events where action_code='collab.revealContact') >= 5,
  'successful reveals are individually audited');
select ok(not exists(select 1 from public.audit_events where action_code like 'collab.%'
  and to_jsonb(audit_events)::text ~ '120255501(31|81|82|83)|wa\.me'),
  'audit entries exclude phone numbers and contact links');
select ok(not exists(select 1 from private.command_idempotency where command like 'collab.%'
  and response::text ~ '120255501(31|81|82|83)|wa\.me'),
  'idempotency history stores no revealed contact');
select ok(not exists (select 1 from information_schema.columns where table_schema='public'
  and table_name like 'v_%' and (table_name like '%agreement%' or table_name like '%casting%' or table_name like '%phone_share%')
  and column_name in ('phone','phone_e164','whatsapp_e164','whatsapp_url')),
  'collaboration projections contain no counterparty phone columns');

select * from finish();
rollback;
