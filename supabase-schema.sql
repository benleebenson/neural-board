-- Neural Board Schema
-- Run this in the Supabase SQL editor to set up auth tables

-- ============================================================
-- nb_users
-- ============================================================
create table if not exists public.nb_users (
  id          uuid primary key default gen_random_uuid(),
  email       text not null,
  credits     integer not null default 10,
  is_admin    boolean not null default false,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- Auto-update updated_at on row change
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger nb_users_updated_at
  before update on public.nb_users
  for each row execute procedure public.set_updated_at();

-- ============================================================
-- nb_events
-- ============================================================
create table if not exists public.nb_events (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.nb_users(id) on delete cascade,
  event_type  text not null check (event_type in ('login', 'render', 'download')),
  metadata    jsonb,
  created_at  timestamptz not null default now()
);

create index nb_events_user_id_idx  on public.nb_events(user_id);
create index nb_events_type_idx     on public.nb_events(event_type);
create index nb_events_created_idx  on public.nb_events(created_at desc);

-- ============================================================
-- Row Level Security
-- ============================================================
alter table public.nb_users  enable row level security;
alter table public.nb_events enable row level security;

-- Users can read and update their own row
create policy "users: read own"
  on public.nb_users for select
  using (auth.uid() = id);

create policy "users: update own"
  on public.nb_users for update
  using (auth.uid() = id);

-- Admins can read all users
create policy "users: admin read all"
  on public.nb_users for select
  using (
    exists (
      select 1 from public.nb_users u
      where u.id = auth.uid() and u.is_admin = true
    )
  );

-- Users can read their own events; admins can read all
create policy "events: read own"
  on public.nb_events for select
  using (auth.uid() = user_id);

create policy "events: admin read all"
  on public.nb_events for select
  using (
    exists (
      select 1 from public.nb_users u
      where u.id = auth.uid() and u.is_admin = true
    )
  );

-- Events are inserted server-side (service role), not by users directly
create policy "events: insert service role only"
  on public.nb_events for insert
  with check (false);

