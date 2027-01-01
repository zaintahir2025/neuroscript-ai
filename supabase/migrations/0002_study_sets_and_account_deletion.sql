-- NeuroScript AI migration 0002
-- Adds saved study sets, explicit grants, strict owner checks and a
-- security-definer account deletion function.
--
-- This migration must be applied to the hosted Supabase project before the
-- app's cloud sync and in-app account deletion can work. It is NOT applied by
-- the repository build.

create extension if not exists pgcrypto;

-- Saved interactive study sets: flashcards, quizzes and mind maps.
create table if not exists public.study_sets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  type text not null check (type in ('flashcards', 'quiz', 'mindmap')),
  title text not null default '',
  payload jsonb not null default '{}'::jsonb,
  source text not null default 'assistant',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

alter table public.study_sets enable row level security;

drop policy if exists "study_sets_select_own" on public.study_sets;
create policy "study_sets_select_own" on public.study_sets
  for select using (auth.uid() = user_id);
drop policy if exists "study_sets_insert_own" on public.study_sets;
create policy "study_sets_insert_own" on public.study_sets
  for insert with check (auth.uid() = user_id);
drop policy if exists "study_sets_update_own" on public.study_sets;
create policy "study_sets_update_own" on public.study_sets
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "study_sets_delete_own" on public.study_sets;
create policy "study_sets_delete_own" on public.study_sets
  for delete using (auth.uid() = user_id);

create index if not exists study_sets_user_updated_idx
  on public.study_sets (user_id, updated_at);
create index if not exists notes_user_updated_idx
  on public.notes (user_id, updated_at);
create index if not exists chat_sessions_user_updated_idx
  on public.chat_sessions (user_id, updated_at);
create index if not exists chat_messages_user_created_idx
  on public.chat_messages (user_id, created_at);
create index if not exists chat_messages_session_idx
  on public.chat_messages (session_id);

-- Keep chat_messages consistent with the parent session owner.
drop policy if exists "cm_insert_own" on public.chat_messages;
create policy "cm_insert_own" on public.chat_messages
  for insert with check (
    auth.uid() = user_id
    and exists (
      select 1 from public.chat_sessions s
      where s.id = chat_messages.session_id
        and s.user_id = auth.uid()
        and s.deleted_at is null
    )
  );
drop policy if exists "cm_update_own" on public.chat_messages;
create policy "cm_update_own" on public.chat_messages
  for update using (
    auth.uid() = user_id
    and exists (
      select 1 from public.chat_sessions s
      where s.id = chat_messages.session_id
        and s.user_id = auth.uid()
    )
  ) with check (auth.uid() = user_id);

-- Basic size guards so a client cannot store unbounded rows.
alter table public.notes
  drop constraint if exists notes_content_size;
alter table public.notes
  add constraint notes_content_size check (char_length(content) <= 200000);

alter table public.profiles
  drop constraint if exists profiles_display_name_size;
alter table public.profiles
  add constraint profiles_display_name_size
  check (char_length(display_name) <= 80);

alter table public.study_sets
  drop constraint if exists study_sets_payload_size;
alter table public.study_sets
  add constraint study_sets_payload_size
  check (pg_column_size(payload) <= 200000);

-- Explicit grants: signed-in users only; anonymous visitors get no table
-- access. RLS still scopes every row to auth.uid().
revoke all on public.profiles, public.learning_preferences,
  public.accessibility_settings, public.notes, public.chat_sessions,
  public.chat_messages, public.study_sets from anon;
grant select, insert, update, delete on public.profiles,
  public.learning_preferences, public.accessibility_settings, public.notes,
  public.chat_sessions, public.chat_messages, public.study_sets
  to authenticated;

-- Full account deletion. Runs as the function owner so it can remove the
-- auth user; it only ever deletes auth.uid(). Linked rows and storage objects
-- for this user are removed in the same transaction.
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

  delete from storage.objects
   where bucket_id = 'profile-avatars'
     and (storage.foldername(name))[1] = uid::text;

  delete from auth.users where id = uid;
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
