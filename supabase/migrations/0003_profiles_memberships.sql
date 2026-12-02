-- 0003 – Personen und Mitgliedschaften (UB01 3.4, 4.1; UB05 2.5, 2.12)
-- profiles ist 1:1 zu auth.users und wird per Trigger angelegt. E-Mail und Passwort liegen nur in GoTrue.

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  first_name text not null default '' check (char_length(first_name) <= 80),
  last_name text not null default '' check (char_length(last_name) <= 80),
  company text not null default 'Privat' check (char_length(company) <= 160),
  location_note text check (char_length(location_note) <= 160),
  avatar_path text,
  phone text check (char_length(phone) <= 40),
  website text check (char_length(website) <= 500),
  profile_visibility text not null default 'netz' check (profile_visibility in ('netz', 'alle')),
  dm_from text not null default 'netz' check (dm_from in ('netz', 'alle')),
  is_superadmin boolean not null default false,
  legacy_import boolean not null default false,
  first_login_pending boolean not null default false,
  status text not null default 'aktiv' check (status in ('aktiv', 'gesperrt')),
  last_login_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function private.set_updated_at();

-- Neues Auth-Konto → Profil (Vorname/Name aus den Metadaten, falls vorhanden)
create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, first_name, last_name, company)
  values (
    new.id,
    left(coalesce(new.raw_user_meta_data ->> 'first_name', ''), 80),
    left(coalesce(new.raw_user_meta_data ->> 'last_name', ''), 80),
    left(coalesce(nullif(new.raw_user_meta_data ->> 'company', ''), 'Privat'), 160)
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

create table public.memberships (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  network_id uuid not null references public.networks (id) on delete cascade,
  role text not null default 'member' check (role in ('admin', 'moderator', 'member')),
  badge text not null default 'eigentuemer' check (badge in ('eigentuemer', 'mitarbeiter_stadt', 'gewerbe', 'partner')),
  status text not null default 'aktiv' check (status in ('aktiv', 'gesperrt')),
  joined_at timestamptz not null default now(),
  last_visit_at timestamptz,
  prev_visit_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint memberships_user_network_key unique (user_id, network_id)
);

create index memberships_user_active_idx on public.memberships (user_id) where status = 'aktiv';
create index memberships_network_role_idx on public.memberships (network_id, role);

create trigger memberships_set_updated_at
  before update on public.memberships
  for each row execute function private.set_updated_at();

alter table public.profiles enable row level security;
alter table public.memberships enable row level security;
