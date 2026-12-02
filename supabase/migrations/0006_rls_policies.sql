-- 0006 – Policies für networks, profiles, memberships, categories, posts (UB05 2.6)
-- Inhaltstabellen erhalten ihre Policies über private.apply_content_policies('tabelle') (Vorlage für UB11–UB21).
-- Geschützte Spalten sichern die Schutz-Trigger in 0007, nicht die Policies.

-- networks -----------------------------------------------------------------------------------------------------------
create policy networks_select on public.networks
  for select to authenticated
  using ((select private.is_member(id)) or (select private.is_superadmin()));

-- Ändern: Admin des Netzwerks (nur Branding/Einstellungen, Trigger 0007) und Superadmin.
-- Anlegen, Klonen, Löschen nur über Funktionen bzw. die Edge Function (Service-Rolle).
create policy networks_update on public.networks
  for update to authenticated
  using ((select private.is_network_admin(id)) or (select private.is_superadmin()))
  with check ((select private.is_network_admin(id)) or (select private.is_superadmin()));

-- profiles -----------------------------------------------------------------------------------------------------------
create policy profiles_select on public.profiles
  for select to authenticated
  using (
    id = (select auth.uid())
    or (select private.shares_network(id))
    or (profile_visibility = 'alle' and status = 'aktiv' and (select private.is_urbown_member()))
    or (select private.is_superadmin())
  );

create policy profiles_update on public.profiles
  for update to authenticated
  using (id = (select auth.uid()) or (select private.is_superadmin()))
  with check (id = (select auth.uid()) or (select private.is_superadmin()));

-- memberships --------------------------------------------------------------------------------------------------------
create policy memberships_select on public.memberships
  for select to authenticated
  using (
    user_id = (select auth.uid())
    or ((select private.is_member(network_id))
        and ((status = 'aktiv' and (select private.profile_active(user_id)))
             or (select private.is_network_moderator(network_id))))
    or (status = 'aktiv' and (select private.profile_public(user_id)) and (select private.is_urbown_member())
        and (select private.network_active(network_id)))
    or (select private.is_superadmin())
  );

-- Anlegen: Superadmin (ab UB07 zusätzlich die Annahme einer freigegebenen Einladung, per Funktion)
create policy memberships_insert on public.memberships
  for insert to authenticated
  with check ((select private.is_superadmin()));

create policy memberships_update on public.memberships
  for update to authenticated
  using ((select private.is_network_admin(network_id)) or (select private.is_superadmin()))
  with check ((select private.is_network_admin(network_id)) or (select private.is_superadmin()));

create policy memberships_delete on public.memberships
  for delete to authenticated
  using ((select private.is_network_admin(network_id)) or (select private.is_superadmin()));

-- categories ---------------------------------------------------------------------------------------------------------
create policy categories_select on public.categories
  for select to authenticated
  using ((select private.is_member(network_id)) or (select private.is_superadmin()));

create policy categories_write on public.categories
  for all to authenticated
  using ((select private.is_network_admin(network_id)) or (select private.is_superadmin()))
  with check ((select private.is_network_admin(network_id)) or (select private.is_superadmin()));

-- Inhalte: Policies für eine Tabelle mit den Standardspalten anlegen -------------------------------------------------
-- Liste der Inhaltstabellen (für weiches Löschen und spätere Module)
create table private.content_tables (
  tbl regclass primary key
);

create or replace function private.apply_content_policies(p_table regclass)
returns void
language plpgsql
set search_path = ''
as $$
declare
  t text := p_table::text;
  n text := replace(split_part(p_table::text, '.', 2), '"', '');
begin
  if n = '' then
    n := replace(p_table::text, '"', '');
  end if;
  insert into private.content_tables (tbl) values (p_table) on conflict do nothing;
  execute format('alter table %s enable row level security', t);

  execute format($p$
    create policy %I on %s for select to authenticated
    using ((select private.can_read_content(network_id, visibility, moderation, author_id, deleted_at)))
  $p$, n || '_select', t);

  execute format($p$
    create policy %I on %s for insert to authenticated
    with check (author_id = (select auth.uid()) and (select private.is_member(network_id)))
  $p$, n || '_insert', t);

  -- Ändern (inkl. weiches Löschen über deleted_at): Autor:in als Mitglied, Moderation/Admin, Superadmin.
  -- Welche Spalten wer ändern darf, prüft private.guard_content() (0007).
  execute format($p$
    create policy %I on %s for update to authenticated
    using ((author_id = (select auth.uid()) and (select private.is_member(network_id)))
           or (select private.is_network_moderator(network_id)) or (select private.is_superadmin()))
    with check ((author_id = (select auth.uid()) and (select private.is_member(network_id)))
           or (select private.is_network_moderator(network_id)) or (select private.is_superadmin()))
  $p$, n || '_update', t);

  -- Endgültig löschen nur Superadmin (und Aufräum-Jobs mit der Service-Rolle)
  execute format($p$
    create policy %I on %s for delete to authenticated
    using ((select private.is_superadmin()))
  $p$, n || '_delete', t);
end;
$$;

revoke all on function private.apply_content_policies(regclass) from public;

select private.apply_content_policies('public.posts');

-- Netzwerk-Verzeichnis für urbown-Mitglieder (Herkunft urbown-weiter Beiträge): nur aktive Netzwerke, nie Vorlage.
-- Läuft mit den Rechten des Eigentümers (umgeht RLS von networks); die Bedingung steht in der View selbst.
create view public.network_directory
with (security_barrier = true)
as
select n.id, n.slug, n.name, n.org_name, n.logo_path
from public.networks n
where n.status = 'aktiv'
  and not n.is_template
  and ((select private.is_urbown_member()) or (select private.is_superadmin()));

-- Kennzahlen je Netzwerk für den Superadmin (UB05 2.8: Spalte «Mitglieder»)
create view public.network_stats
with (security_barrier = true)
as
select
  n.id as network_id,
  count(m.id) filter (where m.status = 'aktiv') as members,
  count(m.id) filter (where m.status = 'aktiv' and m.role = 'admin') as admins,
  count(m.id) filter (where m.last_visit_at > now() - interval '30 days') as active_30d
from public.networks n
left join public.memberships m on m.network_id = n.id
where (select private.is_superadmin())
group by n.id;

revoke all on public.network_directory, public.network_stats from anon, public;
grant select on public.network_directory, public.network_stats to authenticated;

-- Login mit Kurzadresse: Name und Logo eines aktiven Netzwerks, auch ohne Anmeldung (verrät keine Mitgliedschaft)
create or replace function public.get_network_login_info(p_slug text)
returns table (name text, org_name text, logo_path text)
language sql
stable
security definer
set search_path = ''
as $$
  select n.name, n.org_name, n.logo_path
  from public.networks n
  where n.slug = lower(p_slug) and n.status = 'aktiv' and not n.is_template
$$;

revoke all on function public.get_network_login_info(text) from public;
grant execute on function public.get_network_login_info(text) to anon, authenticated;

-- Tabellenrechte: anon sieht keine Tabelle direkt
revoke all on public.networks, public.profiles, public.memberships, public.categories, public.posts from anon;
