-- 0004 – Audit-Log, Kategorien, Beiträge in Grundform (UB01 4.1, 4.2, 4.4; UB05 2.12)
-- posts nur mit type = 'post' und Text, damit Sichtbarkeit und RLS echt getestet werden; UB11 ergänzt Bild, Video, Status, Umfrage.

create table private.audit_log (
  id bigint generated always as identity primary key,
  actor_id uuid references auth.users (id) on delete set null,
  action text not null,
  target_type text,
  target_id text,
  network_id uuid references public.networks (id) on delete set null,
  ip inet,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index audit_log_network_idx on private.audit_log (network_id, created_at desc);
create index audit_log_actor_idx on private.audit_log (actor_id, created_at desc);

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  network_id uuid not null references public.networks (id) on delete cascade,
  area text not null check (area in ('forum', 'news', 'karte')),
  name text not null check (char_length(btrim(name)) between 1 and 60),
  position int not null default 0,
  created_at timestamptz not null default now(),
  constraint categories_network_area_name_key unique (network_id, area, name)
);

create index categories_network_area_idx on public.categories (network_id, area, position);

-- Inhalte: Standardspalten aus UB01 4 (gelten für alle späteren Inhaltstabellen)
create table public.posts (
  id uuid primary key default gen_random_uuid(),
  network_id uuid not null references public.networks (id) on delete cascade,
  author_id uuid references public.profiles (id) on delete set null,
  group_id uuid check (group_id is null), -- Gruppen kommen mit UB18
  type text not null default 'post' check (type = 'post'),
  text text not null check (char_length(btrim(text)) between 1 and 5000),
  visibility text not null default 'netz' check (visibility in ('netz', 'alle')),
  moderation text not null default 'live' check (moderation in ('live', 'wartet', 'ausgeblendet')),
  hidden_by uuid references public.profiles (id) on delete set null,
  hidden_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index posts_network_created_idx on public.posts (network_id, created_at desc) where deleted_at is null;
create index posts_alle_idx on public.posts (created_at desc) where visibility = 'alle' and moderation = 'live' and deleted_at is null;
create index posts_author_idx on public.posts (author_id);

create trigger posts_set_updated_at
  before update on public.posts
  for each row execute function private.set_updated_at();

alter table public.categories enable row level security;
alter table public.posts enable row level security;
