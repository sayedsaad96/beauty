begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;

create function pg_temp.save_request(kind text, target uuid, desired boolean, key uuid default gen_random_uuid())
returns jsonb language sql as $$
  select jsonb_build_object('command', 'portfolio.save', 'request_id', gen_random_uuid(),
    'idempotency_key', key, 'aggregate_id', null, 'expected_version', null,
    'payload', jsonb_build_object('target_type', kind, 'target_id', target, 'saved', desired));
$$;

insert into auth.users (id) values
  ('40700000-0000-4000-8000-000000000001'),
  ('40700000-0000-4000-8000-000000000002');
insert into public.brands (id, brand_type, name, slug, brand_status) values
  ('40700000-0000-4000-8000-000000000011', 'BEAUTY_CENTER', 'Saves Public', 'saves-public', 'PUBLISHED'),
  ('40700000-0000-4000-8000-000000000012', 'BEAUTY_CENTER', 'Saves Draft', 'saves-draft', 'DRAFT');
insert into public.media_assets (id, owner_type, owner_id, bucket, path_full, path_thumb, mime, bytes, width, height, status)
values ('40700000-0000-4000-8000-000000000021', 'BRAND', '40700000-0000-4000-8000-000000000011',
  'private-media', 'save/private/full', 'save/private/thumb', 'image/webp', 10, 10, 10, 'READY');
insert into public.portfolio_items (id, brand_id, media_asset_id, title, publish_status)
values ('40700000-0000-4000-8000-000000000031', '40700000-0000-4000-8000-000000000011',
  '40700000-0000-4000-8000-000000000021', 'Saved Look', 'DRAFT');
insert into public.rights_evidence (id, portfolio_item_id, kind, declaration_doc_version,
  all_subjects_consented, photographer_rights_declared)
values ('40700000-0000-4000-8000-000000000041', '40700000-0000-4000-8000-000000000031',
  'SELF_DECLARATION', 'v1', true, true);
update public.portfolio_items set rights_evidence_id = '40700000-0000-4000-8000-000000000041',
  publish_status = 'PUBLISHED', public_path = '40700000-0000-4000-8000-000000000061'
where id = '40700000-0000-4000-8000-000000000031';

select ok(not has_table_privilege('anon', 'public.v_my_saves', 'select'), 'guests cannot list saves');
select ok(not has_table_privilege('authenticated', 'public.user_saves', 'insert')
  and not has_table_privilege('authenticated', 'public.user_saves', 'delete'), 'clients must write through the command');
select ok(has_function_privilege('edge_command', 'command.save_item_tx(jsonb)', 'execute')
  and not has_function_privilege('authenticated', 'command.save_item_tx(jsonb)', 'execute')
  and not has_function_privilege('service_role', 'command.save_item_tx(jsonb)', 'execute'),
  'only the Edge command role can execute the gateway');
select throws_like($$select command.save_item_tx('{}')$$, '%COMMAND_CONTEXT%', 'SQL requires a verified command context');

select set_config('beauty.command_context', jsonb_build_object('principal_kind', 'authenticated',
  'actor_id', '40700000-0000-4000-8000-000000000001', 'aal', 'aal1',
  'scope', 'portfolio.save', 'transaction_id', pg_current_xact_id()::text)::text, true);
select throws_ok($$select command.save_item_tx(pg_temp.save_request('MODEL_PROFILE',
  '40700000-0000-4000-8000-000000000002', true))$$, 'P0001', 'INVALID_SAVE_REQUEST', 'only brands and looks are valid types');
select throws_ok($$select command.save_item_tx(pg_temp.save_request('LOOK',
  '40700000-0000-4000-8000-000000000002', true))$$, 'P0001', 'SAVE_TARGET_NOT_FOUND',
  'an account identifier supplied as a look does not resolve');
select throws_ok($$select command.save_item_tx(pg_temp.save_request('BRAND',
  '40700000-0000-4000-8000-000000000012', true))$$, 'P0001', 'SAVE_TARGET_NOT_FOUND', 'draft brands cannot be saved');

create temporary table save_response as
select command.save_item_tx(pg_temp.save_request('BRAND', '40700000-0000-4000-8000-000000000011',
  true, '40700000-0000-4000-8000-000000000051')) as response;
select is((select response->>'state' from save_response), 'SAVED', 'AT-51 public brand is saved');
select is(command.save_item_tx(pg_temp.save_request('BRAND', '40700000-0000-4000-8000-000000000011',
  true, '40700000-0000-4000-8000-000000000051')), (select response from save_response), 'retry replays the response and audit ID');
select throws_ok($$select command.save_item_tx(pg_temp.save_request('BRAND',
  '40700000-0000-4000-8000-000000000011', false, '40700000-0000-4000-8000-000000000051'))$$,
  'P0001', 'IDEMPOTENCY_KEY_REUSED', 'a retry key cannot change the desired state');
select is(command.save_item_tx(pg_temp.save_request('BRAND',
  '40700000-0000-4000-8000-000000000011', true))->>'state', 'SAVED', 'saving again with a fresh key succeeds');
select is(command.save_item_tx(pg_temp.save_request('LOOK',
  '40700000-0000-4000-8000-000000000031', true))->>'state', 'SAVED', 'visible look is saved');

set local role authenticated;
set local request.jwt.claim.sub = '40700000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_my_saves), 2::bigint, 'owner sees only one record per target');
select is((select look_public_path from public.v_my_saves where target_type = 'LOOK'),
  '40700000-0000-4000-8000-000000000061', 'available look exposes its public media path');
select is((select brand_name from public.v_my_saves where target_type = 'BRAND'),
  'Saves Public', 'available brand uses its public projection');
set local request.jwt.claim.sub = '40700000-0000-4000-8000-000000000002';
select is((select count(*) from public.v_my_saves), 0::bigint, 'another account cannot see the saved list');
select is((select count(*) from public.user_saves), 0::bigint, 'base table also enforces ownership');
reset role;

update public.rights_evidence set all_subjects_consented = false where id = '40700000-0000-4000-8000-000000000041';
select throws_ok($$select command.save_item_tx(pg_temp.save_request('LOOK',
  '40700000-0000-4000-8000-000000000031', true))$$, 'P0001', 'SAVE_TARGET_NOT_FOUND', 'rights withdrawal blocks a new save');
update public.brands set brand_status = 'PAUSED' where id = '40700000-0000-4000-8000-000000000011';
set local role authenticated;
set local request.jwt.claim.sub = '40700000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_my_saves where not available), 2::bigint, 'unavailable targets keep removable entries');
select is((select count(*) from public.v_my_saves where brand_id is not null or brand_slug is not null
  or brand_type is not null or brand_name is not null or logo_public_path is not null
  or look_title is not null or look_public_path is not null or linked_services is not null or bookable_now is not null),
  0::bigint, 'unavailable targets expose no content or media fields');
reset role;

select is(command.save_item_tx(pg_temp.save_request('LOOK',
  '40700000-0000-4000-8000-000000000031', false))->>'state', 'UNSAVED', 'a hidden look can be removed');
select is(command.save_item_tx(pg_temp.save_request('LOOK',
  '40700000-0000-4000-8000-000000000031', false))->>'state', 'UNSAVED', 'repeated removal is a successful no-op');
select is((select count(*) from public.user_saves), 1::bigint, 'removal deletes only the requested save');
update public.profiles set account_status = 'DELETION_PENDING' where user_id = '40700000-0000-4000-8000-000000000001';
set local role authenticated;
select is((select count(*) from public.v_my_saves), 0::bigint, 'inactive account cannot read saves');
reset role;
select throws_ok($$select command.save_item_tx(pg_temp.save_request('BRAND',
  '40700000-0000-4000-8000-000000000011', false))$$, 'P0001', 'ACTOR_INACTIVE', 'inactive account cannot mutate saves');

select * from finish();
rollback;
