-- NeuroScript AI migration 0004
-- Fixes delete_my_account(): hosted Supabase blocks direct deletes on
-- storage.objects ("Direct deletion from storage tables is not allowed").
-- Remove that statement and let the security-definer function delete only the
-- auth user; linked public rows are removed by cascade. Avatar files must be
-- removed through the Storage API by the client before calling this function.
--
-- Applied to the hosted project after migration 0002. Fresh installs get the
-- same definition from 0002.

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'Not signed in';
  end if;

  delete from auth.users where id = uid;
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
