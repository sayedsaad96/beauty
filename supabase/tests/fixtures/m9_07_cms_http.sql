do $$
begin
  if current_setting('beauty.seed_environment',true) is distinct from 'local' then
    raise exception 'The editorial fixture requires a disposable local database';
  end if;
end;
$$;

insert into auth.users(id) values
  ('90700000-0000-4000-8000-000000000001'),('90700000-0000-4000-8000-000000000002'),
  ('90700000-0000-4000-8000-000000000003');
insert into public.admin_staff_memberships(user_id,staff_role)
values ('90700000-0000-4000-8000-000000000001','OWNER_SUPERADMIN'),('90700000-0000-4000-8000-000000000002','TRUST_SAFETY');
insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,content_hash,status)
values ('90700000-0000-4000-8000-000000000010','PLATFORM','90700000-0000-4000-8000-000000000001',
  'private-media','m9-07-cover/full','m9-07-cover/thumb','image/webp',10,1,1,repeat('a',64),'READY');
insert into storage.objects(bucket_id,name) values ('public-platform','cms/'||repeat('a',64)||'.webp');
insert into private.platform_media_publications(asset_id,public_path,rights_attested_by,rights_attestation,audit_event_id)
values ('90700000-0000-4000-8000-000000000010','cms/'||repeat('a',64)||'.webp',
  '90700000-0000-4000-8000-000000000001','Synthetic testing rights',
  command._audit(gen_random_uuid(),'90700000-0000-4000-8000-000000000001','ADMIN','admin.platformMedia.publish',
    'media_asset','90700000-0000-4000-8000-000000000010',null,'Synthetic testing rights',null,null));
