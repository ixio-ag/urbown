-- 0005 – Hilfsfunktionen für RLS (UB05 2.5, 2.6)
-- Alle: stable, security definer, set search_path = ''. In Policies als (select private.fn(...)) aufrufen.
-- Schema private wird von PostgREST nicht ausgeliefert; die API-Rollen brauchen nur USAGE und EXECUTE,
-- damit Policies die Funktionen aufrufen können. Tabellen in private bleiben ohne Rechte.
-- Block 3: is_superadmin() ohne 2FA-Prüfung. UB06 ergänzt aal2, bevor die App auf den Server kommt.

grant usage on schema private to anon, authenticated, service_role;

-- Statement läuft nicht als API-Rolle (Service-Rolle, Migration, security-definer-Funktion): Schutz-Trigger greifen nicht
create or replace function private.is_privileged()
returns boolean
language sql
stable
set search_path = ''
as $$
  select current_user not in ('anon', 'authenticated')
$$;

create or replace function private.is_superadmin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.is_superadmin and p.status = 'aktiv'
  )
$$;

-- Zugängliche Mitgliedschaft (2.5): Mitgliedschaft und Konto aktiv, nie Vorlage;
-- Netzwerk «aktiv» – oder «in_vorbereitung» mit Rolle admin. Optional nur bestimmte Rollen.
create or replace function private.has_network_role(p_network_id uuid, p_roles text[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.memberships m
    join public.networks n on n.id = m.network_id
    join public.profiles p on p.id = m.user_id
    where m.user_id = auth.uid()
      and m.network_id = p_network_id
      and m.status = 'aktiv'
      and p.status = 'aktiv'
      and not n.is_template
      and (n.status = 'aktiv' or (n.status = 'in_vorbereitung' and m.role = 'admin'))
      and m.role = any (p_roles)
  )
$$;

create or replace function private.is_member(p_network_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.has_network_role(p_network_id, array['admin', 'moderator', 'member'])
$$;

create or replace function private.is_network_admin(p_network_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.has_network_role(p_network_id, array['admin'])
$$;

create or replace function private.is_network_moderator(p_network_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.has_network_role(p_network_id, array['admin', 'moderator'])
$$;

-- Konto aktiv und mindestens eine zugängliche Mitgliedschaft
create or replace function private.is_urbown_member()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.memberships m
    join public.networks n on n.id = m.network_id
    join public.profiles p on p.id = m.user_id
    where m.user_id = auth.uid()
      and m.status = 'aktiv'
      and p.status = 'aktiv'
      and not n.is_template
      and (n.status = 'aktiv' or (n.status = 'in_vorbereitung' and m.role = 'admin'))
  )
$$;

-- Profil einer Person ist aktiv bzw. für alle urbown-Mitglieder freigegeben (ohne RLS nachschlagen)
create or replace function private.profile_active(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $f$
  select exists (select 1 from public.profiles p where p.id = p_user_id and p.status = 'aktiv')
$f$;

create or replace function private.profile_public(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $f$
  select exists (select 1 from public.profiles p where p.id = p_user_id and p.status = 'aktiv' and p.profile_visibility = 'alle')
$f$;

create or replace function private.network_active(p_network_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $f$
  select exists (select 1 from public.networks n where n.id = p_network_id and n.status = 'aktiv' and not n.is_template)
$f$;

-- Beide sind in mindestens einem gemeinsamen zugänglichen Netzwerk. Gesperrte Mitgliedschaften und gesperrte Konten
-- der anderen Person sehen nur Admins/Moderatoren dieses Netzwerks (zum Entsperren).
create or replace function private.shares_network(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.memberships other
    where other.user_id = p_user_id
      and private.is_member(other.network_id)
      and ((other.status = 'aktiv' and private.profile_active(other.user_id))
           or private.is_network_moderator(other.network_id))
  )
$$;

-- Lese-Regel für alle Inhaltstabellen (2.6):
-- nicht gelöscht und ((a) Mitglied und (live oder eigene oder Moderation) oder (b) urbown-weit, live, aus aktivem
-- Netzwerk, Person ist urbown-Mitglied oder (c) Superadmin)
create or replace function private.can_read_content(
  p_network_id uuid,
  p_visibility text,
  p_moderation text,
  p_author_id uuid,
  p_deleted_at timestamptz
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_deleted_at is null and (
    (private.is_member(p_network_id)
      and (p_moderation = 'live' or p_author_id = auth.uid() or private.is_network_moderator(p_network_id)))
    or (p_visibility = 'alle' and p_moderation = 'live' and private.is_urbown_member()
      and private.network_active(p_network_id))
    or private.is_superadmin()
  )
$$;

revoke all on all functions in schema private from public;
grant execute on function
  private.is_privileged(),
  private.is_superadmin(),
  private.has_network_role(uuid, text[]),
  private.is_member(uuid),
  private.is_network_admin(uuid),
  private.is_network_moderator(uuid),
  private.is_urbown_member(),
  private.shares_network(uuid),
  private.profile_active(uuid),
  private.profile_public(uuid),
  private.network_active(uuid),
  private.can_read_content(uuid, text, text, uuid, timestamptz)
to anon, authenticated, service_role;
