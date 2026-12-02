-- Cloud state for the ATIA dashboard.
-- Run after supabase/schema.sql in Supabase SQL Editor.

create table if not exists public.app_state (
  id text primary key,
  state jsonb not null default '{}'::jsonb,
  updated_by uuid references auth.users(id),
  updated_at timestamptz not null default now()
);

alter table public.app_state enable row level security;

grant select, insert, update on public.app_state to authenticated;

create or replace function public.atia_touch_app_state()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.updated_by := auth.uid();
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists atia_app_state_touch on public.app_state;
create trigger atia_app_state_touch
before insert or update on public.app_state
for each row execute function public.atia_touch_app_state();

drop policy if exists "authenticated read shared ATIA state" on public.app_state;
create policy "authenticated read shared ATIA state" on public.app_state
for select to authenticated
using (true);

drop policy if exists "admins write shared ATIA state" on public.app_state;
create policy "admins write shared ATIA state" on public.app_state
for insert to authenticated
with check ((select public.atia_is_admin()));

drop policy if exists "admins update shared ATIA state" on public.app_state;
create policy "admins update shared ATIA state" on public.app_state
for update to authenticated
using ((select public.atia_is_admin()))
with check ((select public.atia_is_admin()));
