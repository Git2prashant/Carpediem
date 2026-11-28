-- Stilltime cloud session store. Every row belongs to the authenticated owner.
create table if not exists public.focus_sessions (
  user_id uuid not null references auth.users (id) on delete cascade,
  session_id text not null,
  name text not null default 'Focus session',
  focus_date date not null,
  duration_seconds integer not null check (duration_seconds > 0),
  ended_at timestamptz not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, session_id)
);

alter table public.focus_sessions enable row level security;

revoke all on table public.focus_sessions from anon;
grant select, insert, update, delete on table public.focus_sessions to authenticated;

drop policy if exists "Users can read their focus sessions" on public.focus_sessions;
create policy "Users can read their focus sessions"
  on public.focus_sessions for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users can add their focus sessions" on public.focus_sessions;
create policy "Users can add their focus sessions"
  on public.focus_sessions for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can update their focus sessions" on public.focus_sessions;
create policy "Users can update their focus sessions"
  on public.focus_sessions for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can delete their focus sessions" on public.focus_sessions;
create policy "Users can delete their focus sessions"
  on public.focus_sessions for delete to authenticated
  using ((select auth.uid()) = user_id);
