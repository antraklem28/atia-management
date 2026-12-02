-- ATIA Supabase foundation: member profiles and private training documentation storage.
-- Run this file in Supabase Dashboard > SQL Editor.

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  role text not null default 'member' check (role in ('admin', 'member')),
  dojang text,
  created_at timestamptz not null default now()
);

create table if not exists public.training_photos (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text not null default '',
  dojang text not null default '',
  storage_path text not null unique,
  uploaded_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

create index if not exists training_photos_dojang_created_idx
  on public.training_photos (dojang, created_at desc);

-- Create a member profile automatically for each Supabase Auth account.
create or replace function public.create_atia_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    'member'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists atia_auth_user_created on auth.users;
create trigger atia_auth_user_created
after insert on auth.users
for each row execute function public.create_atia_profile();

-- SECURITY DEFINER avoids recursive profile RLS checks when checking the admin role.
create or replace function public.atia_is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role = 'admin'
  );
$$;

revoke all on function public.atia_is_admin() from public;
grant execute on function public.atia_is_admin() to authenticated;

alter table public.profiles enable row level security;
alter table public.training_photos enable row level security;

grant select, insert, update, delete on public.profiles to authenticated;
grant select, insert, update, delete on public.training_photos to authenticated;

drop policy if exists "profiles read self or admin" on public.profiles;
create policy "profiles read self or admin" on public.profiles
for select to authenticated
using (id = (select auth.uid()) or (select public.atia_is_admin()));

drop policy if exists "profiles insert self as member" on public.profiles;
create policy "profiles insert self as member" on public.profiles
for insert to authenticated
with check (id = (select auth.uid()) and role = 'member');

drop policy if exists "profiles admin manage" on public.profiles;
create policy "profiles admin manage" on public.profiles
for all to authenticated
using ((select public.atia_is_admin()))
with check ((select public.atia_is_admin()));

drop policy if exists "authenticated read training photos" on public.training_photos;
create policy "authenticated read training photos" on public.training_photos
for select to authenticated
using (true);

drop policy if exists "admins manage training photos" on public.training_photos;
create policy "admins manage training photos" on public.training_photos
for all to authenticated
using ((select public.atia_is_admin()))
with check ((select public.atia_is_admin()));

-- Create a private bucket. Images are served through authenticated/signed URLs.
insert into storage.buckets (id, name, public)
values ('atia-training-docs', 'atia-training-docs', false)
on conflict (id) do nothing;

drop policy if exists "authenticated read ATIA training docs" on storage.objects;
create policy "authenticated read ATIA training docs" on storage.objects
for select to authenticated
using (bucket_id = 'atia-training-docs');

drop policy if exists "admins upload ATIA training docs" on storage.objects;
create policy "admins upload ATIA training docs" on storage.objects
for insert to authenticated
with check (bucket_id = 'atia-training-docs' and (select public.atia_is_admin()));

drop policy if exists "admins update ATIA training docs" on storage.objects;
create policy "admins update ATIA training docs" on storage.objects
for update to authenticated
using (bucket_id = 'atia-training-docs' and (select public.atia_is_admin()))
with check (bucket_id = 'atia-training-docs' and (select public.atia_is_admin()));

drop policy if exists "admins delete ATIA training docs" on storage.objects;
create policy "admins delete ATIA training docs" on storage.objects
for delete to authenticated
using (bucket_id = 'atia-training-docs' and (select public.atia_is_admin()));
