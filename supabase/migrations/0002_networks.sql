-- 0002 – Netzwerke und reservierte Kürzel (UB01 4.1, UB05 2.1, 2.12)
-- Netzwerke sind Mandanten in einer Datenbank. Kürzel: a–z, 0–9, «-», 3–40 Zeichen, kein doppelter Bindestrich,
-- nicht in private.reserved_slugs (Ausnahme: das Vorlage-Netzwerk «vorlage» selbst).

create schema if not exists private;
revoke all on schema private from public;

-- updated_at automatisch setzen (für alle Tabellen mit dieser Spalte)
create or replace function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create table private.reserved_slugs (
  slug text primary key,
  reason text not null
);

insert into private.reserved_slugs (slug, reason)
select s, 'Route' from unnest(array[
  'auswahl', 'kein-netzwerk', 'superadmin', 'anmelden', 'abmelden', 'auth', 'api', 'admin', 'login', 'konto',
  'hilfe', 'offline', 'datenschutz', 'impressum', 'agb', 'downloads', 'static', 'assets', '_next'
]) as s
union all
select s, 'DNS-Name' from unnest(array[
  'www', 'app', 'staging', 'staging-app', 'mail', 'smtp', 'imap', 'pop', 'mx', 'send', 'bounce',
  'autoconfig', 'autodiscover', 'lists', 'webmail', 'ftp'
]) as s
union all
select s, 'System' from unnest(array['vorlage', 'kurztest', 'test', 'null', 'undefined']) as s
on conflict (slug) do nothing;

create table public.networks (
  id uuid primary key default gen_random_uuid(),
  slug text not null,
  name text not null check (char_length(btrim(name)) between 1 and 80),
  country text not null check (country in ('DE', 'CH')),
  currency text not null check (currency in ('EUR', 'CHF')),
  contract text not null default 'pilot' check (contract in ('pilot', 'lizenz', 'demo')),
  status text not null default 'in_vorbereitung' check (status in ('in_vorbereitung', 'aktiv', 'gesperrt')),
  pilot_ends_at date,
  started_year int check (started_year between 1990 and 2100),
  org_name text check (char_length(org_name) <= 160),
  logo_path text,
  website_url text check (website_url ~ '^https://[^\s]+$' and char_length(website_url) <= 500),
  website_label text not null default 'Zur Website' check (char_length(btrim(website_label)) between 1 and 30),
  cover_path text,
  require_listing_review boolean not null default true,
  require_admin_2fa boolean not null default false,
  is_demo boolean not null default false,
  is_template boolean not null default false,
  cloned_from uuid references public.networks (id) on delete set null,
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint networks_slug_key unique (slug),
  constraint networks_slug_format check (char_length(slug) between 3 and 40 and slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  constraint networks_template_status check (not is_template or status = 'in_vorbereitung')
);

comment on table public.networks is 'Netzwerk je Stadt (Mandant). Kennzahlen per View, nicht gespeichert.';

create trigger networks_set_updated_at
  before update on public.networks
  for each row execute function private.set_updated_at();

-- Reservierte Kürzel ablehnen (klare Meldung für das Formular «Neue Stadt anlegen»)
create or replace function private.networks_check_reserved_slug()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (select 1 from private.reserved_slugs r where r.slug = new.slug)
     and not (new.is_template and new.slug = 'vorlage') then
    raise exception 'Dieses Kürzel ist reserviert.' using errcode = 'P0001', hint = 'slug_reserved';
  end if;
  return new;
end;
$$;

create trigger networks_reserved_slug
  before insert or update of slug, is_template on public.networks
  for each row execute function private.networks_check_reserved_slug();

alter table public.networks enable row level security;
