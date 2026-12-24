do $$
begin
  if current_setting('beauty.seed_environment',true) is distinct from 'local' then
    raise exception 'The review cron smoke test requires a disposable local database';
  end if;
  if not exists (select 1 from public.collaboration_reviews
    where agreement_id='61400000-0000-4000-8000-000000000032' and status='SUBMITTED_HIDDEN') then
    raise exception 'Run the local review Edge test first to submit the unpaired review';
  end if;
end;
$$;

-- Move the synthetic deadline into the past to exercise the real worker
-- without waiting several days.
update private.collaboration_review_gates set blind_until=clock_timestamp()-interval '1 second'
where agreement_id='61400000-0000-4000-8000-000000000032';

select cron.schedule('beauty-m6-14-review-smoke','1 seconds',$worker$
do $job$
begin
  perform set_config('beauty.command_context',jsonb_build_object('principal_kind','system_job',
    'job','jobs.dispatch','scope','jobs.dispatch','transaction_id',pg_current_xact_id()::text)::text,true);
  perform command.sweep_expirations();
end;
$job$;
$worker$);

do $$
begin
  for attempt in 1..15 loop
    if exists (select 1 from public.collaboration_reviews
      where agreement_id='61400000-0000-4000-8000-000000000032' and status='PUBLISHED')
      and exists (select 1 from cron.job_run_details d join cron.job j on j.jobid=d.jobid
        where j.jobname='beauty-m6-14-review-smoke' and d.status='succeeded') then
      raise notice 'AT-39 pg_cron invoked the M3-11 sweep and published the due unpaired review';
      return;
    end if;
    perform pg_sleep(1);
  end loop;
  raise exception 'The scheduled M3-11 sweep did not publish the due unpaired review';
end;
$$;

select cron.unschedule('beauty-m6-14-review-smoke');
