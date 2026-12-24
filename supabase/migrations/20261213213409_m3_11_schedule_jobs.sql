create extension if not exists pg_net with schema extensions;
create extension if not exists supabase_vault;

-- pg_net holds plaintext headers until a request is sent.
revoke select on net.http_request_queue from public, anon, authenticated, service_role, edge_command;

create function private.enqueue_jobs_dispatch(p_job text) returns bigint
language plpgsql set search_path = '' as $$
declare
  endpoint text;
  secret text;
begin
  if p_job is null or p_job not in ('outbox', 'sweep') then
    raise exception 'Invalid dispatch job' using errcode = '22023';
  end if;
  select decrypted_secret into endpoint from vault.decrypted_secrets where name = 'jobs_dispatch_url';
  select decrypted_secret into secret from vault.decrypted_secrets where name = 'jobs_cron_secret';
  if endpoint is null or secret is null then return null; end if;
  if secret !~ '^[0-9a-f]{64}$' or endpoint !~
    '^(https://[a-zA-Z0-9.-]+(:[0-9]+)?|http://(127\.0\.0\.1|localhost|host\.docker\.internal|kong|supabase_kong_[a-zA-Z0-9_-]+):[0-9]+)/functions/v1/jobs-dispatch$'
  then raise exception 'Invalid jobs dispatch configuration' using errcode = '22023'; end if;
  return net.http_post(
    url := endpoint,
    headers := jsonb_build_object('Content-Type', 'application/json',
      'Authorization', 'Bearer ' || secret, 'X-Beauty-Job', p_job),
    body := '{}'::jsonb,
    timeout_milliseconds := 55000
  );
end $$;
revoke all on function private.enqueue_jobs_dispatch(text)
  from public, anon, authenticated, service_role, edge_command;

select cron.schedule('beauty-outbox-dispatch', '* * * * *',
  $$select private.enqueue_jobs_dispatch('outbox')$$);
select cron.schedule('beauty-expiration-sweep', '* * * * *',
  $$select private.enqueue_jobs_dispatch('sweep')$$);
