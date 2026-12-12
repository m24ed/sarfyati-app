-- Prepare the scheduler INACTIVE. Activate only after credentials, production
-- locks and disposable end-to-end acceptance are verified.
create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;

-- Vault supplies a randomly generated worker credential to the scheduler.
-- Neither Flutter nor anonymous callers can read or validate this secret.
do $$
begin
  if not exists (select 1 from vault.secrets where name = 'account_deletion_worker') then
    perform vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'account_deletion_worker');
  end if;
end;
$$;

create or replace function public.verify_account_deletion_worker(candidate text)
returns boolean language sql security definer
set search_path = ''
as $$
  select candidate is not null and length(candidate) = 64 and exists (
    select 1 from vault.decrypted_secrets
    where name = 'account_deletion_worker'
      and extensions.digest(candidate, 'sha256') = extensions.digest(decrypted_secret, 'sha256')
  );
$$;
revoke all on function public.verify_account_deletion_worker(text) from public, anon, authenticated;
grant execute on function public.verify_account_deletion_worker(text) to service_role;

select cron.schedule('account-deletion-retry', '* * * * *', $$
  select net.http_post(
    url := 'https://ovlxszhpbtzfxbocogya.supabase.co/functions/v1/account-deletion',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'apikey', 'sb_publishable_unI8bWuTMgpkDBSC3Qi8ug_uFJNYezc',
      'Authorization', 'Bearer ' || (
        select decrypted_secret from vault.decrypted_secrets where name = 'account_deletion_worker'
      )
    ),
    body := '{"action":"tick"}'::jsonb,
    timeout_milliseconds := 30000
  );
$$);

select cron.alter_job(
  (select jobid from cron.job where jobname = 'account-deletion-retry'),
  active := false
);
