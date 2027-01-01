-- NeuroScript AI initial Supabase schema
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  education_level text,
  grade_or_semester text,
  preferred_language text not null default 'English',
  learning_goals text,
  explanation_style text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.learning_preferences (
  user_id uuid primary key references auth.users(id) on delete cascade,
  subjects text[] not null default '{}',
  learning_goals text,
  explanation_style text,
  updated_at timestamptz not null default now()
);

create table if not exists public.accessibility_settings (
  user_id uuid primary key references auth.users(id) on delete cascade,
  text_scale double precision not null default 1.0,
  line_height double precision not null default 1.55,
  letter_spacing double precision not null default 0.0,
  reduced_motion boolean not null default false,
  high_contrast boolean not null default false,
  reading_ruler boolean not null default false,
  focus_mode boolean not null default false,
  updated_at timestamptz not null default now()
);

create table if not exists public.notes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null default '',
  content text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.chat_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.chat_messages (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.chat_sessions(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null,
  content text not null,
  created_at timestamptz not null default now(),
  deleted_at timestamptz
);

-- RLS
alter table public.profiles enable row level security;
alter table public.learning_preferences enable row level security;
alter table public.accessibility_settings enable row level security;
alter table public.notes enable row level security;
alter table public.chat_sessions enable row level security;
alter table public.chat_messages enable row level security;

-- profiles policies
drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own" on public.profiles for select using (auth.uid() = id);
drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own" on public.profiles for insert with check (auth.uid() = id);
drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own" on public.profiles for update using (auth.uid() = id) with check (auth.uid() = id);
drop policy if exists "profiles_delete_own" on public.profiles;
create policy "profiles_delete_own" on public.profiles for delete using (auth.uid() = id);

-- learning_preferences
drop policy if exists "lp_select_own" on public.learning_preferences;
create policy "lp_select_own" on public.learning_preferences for select using (auth.uid() = user_id);
drop policy if exists "lp_insert_own" on public.learning_preferences;
create policy "lp_insert_own" on public.learning_preferences for insert with check (auth.uid() = user_id);
drop policy if exists "lp_update_own" on public.learning_preferences;
create policy "lp_update_own" on public.learning_preferences for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "lp_delete_own" on public.learning_preferences;
create policy "lp_delete_own" on public.learning_preferences for delete using (auth.uid() = user_id);

-- accessibility_settings
drop policy if exists "as_select_own" on public.accessibility_settings;
create policy "as_select_own" on public.accessibility_settings for select using (auth.uid() = user_id);
drop policy if exists "as_insert_own" on public.accessibility_settings;
create policy "as_insert_own" on public.accessibility_settings for insert with check (auth.uid() = user_id);
drop policy if exists "as_update_own" on public.accessibility_settings;
create policy "as_update_own" on public.accessibility_settings for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "as_delete_own" on public.accessibility_settings;
create policy "as_delete_own" on public.accessibility_settings for delete using (auth.uid() = user_id);

-- notes
drop policy if exists "notes_select_own" on public.notes;
create policy "notes_select_own" on public.notes for select using (auth.uid() = user_id);
drop policy if exists "notes_insert_own" on public.notes;
create policy "notes_insert_own" on public.notes for insert with check (auth.uid() = user_id);
drop policy if exists "notes_update_own" on public.notes;
create policy "notes_update_own" on public.notes for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "notes_delete_own" on public.notes;
create policy "notes_delete_own" on public.notes for delete using (auth.uid() = user_id);

-- chat_sessions
drop policy if exists "cs_select_own" on public.chat_sessions;
create policy "cs_select_own" on public.chat_sessions for select using (auth.uid() = user_id);
drop policy if exists "cs_insert_own" on public.chat_sessions;
create policy "cs_insert_own" on public.chat_sessions for insert with check (auth.uid() = user_id);
drop policy if exists "cs_update_own" on public.chat_sessions;
create policy "cs_update_own" on public.chat_sessions for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "cs_delete_own" on public.chat_sessions;
create policy "cs_delete_own" on public.chat_sessions for delete using (auth.uid() = user_id);

-- chat_messages
drop policy if exists "cm_select_own" on public.chat_messages;
create policy "cm_select_own" on public.chat_messages for select using (auth.uid() = user_id);
drop policy if exists "cm_insert_own" on public.chat_messages;
create policy "cm_insert_own" on public.chat_messages for insert with check (auth.uid() = user_id);
drop policy if exists "cm_update_own" on public.chat_messages;
create policy "cm_update_own" on public.chat_messages for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "cm_delete_own" on public.chat_messages;
create policy "cm_delete_own" on public.chat_messages for delete using (auth.uid() = user_id);

-- storage bucket for profile avatars
insert into storage.buckets (id, name, public)
values ('profile-avatars', 'profile-avatars', false)
on conflict (id) do nothing;

-- storage policies
drop policy if exists "avatars_select_own" on storage.objects;
create policy "avatars_select_own" on storage.objects for select using (bucket_id = 'profile-avatars' and auth.uid()::text = (storage.foldername(name))[1]);
drop policy if exists "avatars_insert_own" on storage.objects;
create policy "avatars_insert_own" on storage.objects for insert with check (bucket_id = 'profile-avatars' and auth.uid()::text = (storage.foldername(name))[1]);
drop policy if exists "avatars_update_own" on storage.objects;
create policy "avatars_update_own" on storage.objects for update using (bucket_id = 'profile-avatars' and auth.uid()::text = (storage.foldername(name))[1]);
drop policy if exists "avatars_delete_own" on storage.objects;
create policy "avatars_delete_own" on storage.objects for delete using (bucket_id = 'profile-avatars' and auth.uid()::text = (storage.foldername(name))[1]);
