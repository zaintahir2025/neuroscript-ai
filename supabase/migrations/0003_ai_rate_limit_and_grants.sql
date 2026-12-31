-- NeuroScript AI migration 0003
-- Durable per-user rate limiting for the approved Supabase Edge Function
-- `ai-chat`. This protects the Gemini quota on the Supabase Free Plan.
--
-- NOT APPLIED by the build agent. Apply with `supabase db push` after
-- `supabase login`, together with migrations 0001 and 0002.

create table if not exists public.ai_rate_limits (
  user_id uuid not null references auth.users(id) on delete cascade,
  window_start timestamptz not null,
  count integer not null default 0,
  primary key (user_id, window_start)
);

alter table public.ai_rate_limits enable row level security;
-- No client policies: only the security-definer function below reads/writes it.
revoke all on public.ai_rate_limits from anon, authenticated;

create or replace function public.consume_ai_rate_limit(
  p_limit integer default 20,
  p_window_seconds integer default 300
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  win timestamptz;
  current_count integer;
  safe_window integer;
  safe_limit integer;
begin
  if uid is null then
    return false;
  end if;
  safe_window := greatest(coalesce(p_window_seconds, 300), 60);
  safe_limit := greatest(coalesce(p_limit, 20), 1);
  win := to_timestamp(floor(extract(epoch from now()) / safe_window) * safe_window);

  insert into public.ai_rate_limits (user_id, window_start, count)
  values (uid, win, 1)
  on conflict (user_id, window_start)
  do update set count = public.ai_rate_limits.count + 1
  returning count into current_count;

  -- Best-effort cleanup of old windows for this user.
  delete from public.ai_rate_limits
   where user_id = uid
     and window_start < now() - interval '1 day';

  return current_count <= safe_limit;
end;
$$;

revoke all on function public.consume_ai_rate_limit(integer, integer)
  from public, anon;
grant execute on function public.consume_ai_rate_limit(integer, integer)
  to authenticated;

-- Indexes for the cascade cleanup and per-user lookups.
create index if not exists ai_rate_limits_user_window_idx
  on public.ai_rate_limits (user_id, window_start);
