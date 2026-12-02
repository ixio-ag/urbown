-- 0007 – Schutz-Trigger für geschützte Spalten (UB05 2.6, Lehre drivers.one 0094)
-- Grundsatz: ablehnen mit klarer Meldung statt still zurücksetzen. Ausnahme: Service-Rolle, Migrationen und
-- security-definer-Funktionen (private.is_privileged()).

-- Nachschlagen ohne RLS (die Trigger selbst laufen als aufrufende Rolle, damit is_privileged() stimmt)
create or replace function private.network_row(p_network_id uuid)
returns public.networks
language sql
stable
security definer
set search_path = ''
as $$
  select * from public.networks where id = p_network_id
$$;

create or replace function private.other_active_admins(p_network_id uuid, p_exclude uuid)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select count(*) from public.memberships m
  where m.network_id = p_network_id and m.id <> p_exclude and m.role = 'admin' and m.status = 'aktiv'
$$;

revoke all on function private.network_row(uuid), private.other_active_admins(uuid, uuid) from public;
grant execute on function private.network_row(uuid), private.other_active_admins(uuid, uuid) to authenticated, service_role;

-- profiles: is_superadmin, legacy_import, first_login_pending, status, last_login_at nur Superadmin/Service-Rolle
create or replace function private.guard_profiles()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if private.is_privileged() or private.is_superadmin() then
    return new;
  end if;
  if new.id is distinct from old.id
     or new.is_superadmin is distinct from old.is_superadmin
     or new.legacy_import is distinct from old.legacy_import
     or new.first_login_pending is distinct from old.first_login_pending
     or new.status is distinct from old.status
     or new.last_login_at is distinct from old.last_login_at
     or new.created_at is distinct from old.created_at then
    raise exception 'Diese Angaben kann nur urbown.com ändern.' using errcode = '42501', hint = 'protected_column';
  end if;
  return new;
end;
$$;

create trigger profiles_guard
  before update on public.profiles
  for each row execute function private.guard_profiles();

-- networks: Admin des Netzwerks nur Branding und Einstellungen; Kürzel unveränderlich, sobald nicht mehr in Vorbereitung
create or replace function private.guard_networks()
returns trigger
language plpgsql
set search_path = ''
as $f$
begin
  if not (private.is_privileged() or private.is_superadmin()) then
    -- Admin des Netzwerks: erlaubt sind org_name, logo_path, website_url, website_label, cover_path,
    -- require_listing_review, require_admin_2fa
    if new.id is distinct from old.id
       or new.slug is distinct from old.slug
       or new.name is distinct from old.name
       or new.country is distinct from old.country
       or new.currency is distinct from old.currency
       or new.contract is distinct from old.contract
       or new.status is distinct from old.status
       or new.pilot_ends_at is distinct from old.pilot_ends_at
       or new.started_year is distinct from old.started_year
       or new.is_demo is distinct from old.is_demo
       or new.is_template is distinct from old.is_template
       or new.cloned_from is distinct from old.cloned_from
       or new.created_by is distinct from old.created_by
       or new.created_at is distinct from old.created_at then
      raise exception 'Diese Angaben kann nur urbown.com ändern.' using errcode = '42501', hint = 'protected_column';
    end if;
  end if;
  -- gilt für alle: Flyer und Briefe tragen die Kurzadresse
  if new.slug is distinct from old.slug and old.status <> 'in_vorbereitung' then
    raise exception 'Das Kürzel kann nicht mehr geändert werden, weil das Netzwerk schon aktiv war.'
      using errcode = 'P0001', hint = 'slug_locked';
  end if;
  if new.is_template is distinct from old.is_template and not private.is_privileged() then
    raise exception 'Die Vorlage kann nur per Migration geändert werden.' using errcode = '42501', hint = 'protected_column';
  end if;
  return new;
end;
$f$;

create trigger networks_guard
  before update on public.networks
  for each row execute function private.guard_networks();

-- memberships: user_id/network_id unveränderlich; niemand ändert eigene Rolle oder eigenen Status;
-- nie Mitglied der Vorlage; das letzte aktive Admin-Mitglied eines aktiven Netzwerks bleibt.
create or replace function private.guard_memberships()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_network public.networks%rowtype;
begin
  if tg_op = 'INSERT' then
    v_network := private.network_row(new.network_id);
    if v_network.is_template then
      raise exception 'Die Vorlage hat keine Mitglieder.' using errcode = 'P0001', hint = 'template_members';
    end if;
    return new;
  end if;

  if tg_op = 'UPDATE' then
    if new.user_id is distinct from old.user_id or new.network_id is distinct from old.network_id
       or new.created_at is distinct from old.created_at then
      raise exception 'Person und Netzwerk einer Mitgliedschaft sind fest.' using errcode = '42501', hint = 'protected_column';
    end if;
    if not private.is_privileged() and old.user_id = auth.uid()
       and (new.role is distinct from old.role or new.status is distinct from old.status) then
      raise exception 'Die eigene Rolle und den eigenen Status kann niemand selbst ändern.'
        using errcode = '42501', hint = 'own_role';
    end if;
  end if;

  -- letztes aktives Admin-Mitglied eines aktiven Netzwerks (Ändern und Löschen)
  if old.role = 'admin' and old.status = 'aktiv'
     and (tg_op = 'DELETE' or new.role <> 'admin' or new.status <> 'aktiv') then
    v_network := private.network_row(old.network_id);
    if v_network.id is not null and v_network.status = 'aktiv'
       and private.other_active_admins(old.network_id, old.id) = 0 then
      raise exception 'Das Netzwerk braucht mindestens eine aktive Administration.'
        using errcode = 'P0001', hint = 'last_admin';
    end if;
  end if;

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

create trigger memberships_guard
  before insert or update or delete on public.memberships
  for each row execute function private.guard_memberships();

-- Inhalte (Vorlage für alle Inhaltstabellen): beim Anlegen Moderation und Zeitstempel vom Server;
-- network_id, author_id, created_at fest; moderation/hidden_* nur Moderation/Admin/Superadmin;
-- visibility nur Autor:in und Superadmin.
create or replace function private.guard_content()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_mod boolean;
  v_review boolean;
begin
  if private.is_privileged() then
    return new;
  end if;

  if tg_op = 'INSERT' then
    -- Inserate (Typen in tg_argv) gehen zur Prüfung, wenn das Netzwerk das verlangt; sonst sofort live
    v_review := (private.network_row(new.network_id)).require_listing_review;
    new.moderation := case when coalesce(v_review, false) and tg_nargs > 0 and tg_argv[0] = 'listing' then 'wartet' else 'live' end;
    new.hidden_by := null;
    new.hidden_at := null;
    new.deleted_at := null;
    new.created_at := now();
    new.updated_at := now();
    return new;
  end if;

  if new.network_id is distinct from old.network_id
     or new.author_id is distinct from old.author_id
     or new.created_at is distinct from old.created_at then
    raise exception 'Netzwerk, Autor und Erstelldatum eines Inhalts sind fest.' using errcode = '42501', hint = 'protected_column';
  end if;

  v_mod := private.is_network_moderator(old.network_id) or private.is_superadmin();
  if not v_mod and (new.moderation is distinct from old.moderation
                    or new.hidden_by is distinct from old.hidden_by
                    or new.hidden_at is distinct from old.hidden_at) then
    raise exception 'Freigeben und Ausblenden kann nur die Moderation.' using errcode = '42501', hint = 'moderation_only';
  end if;
  if new.visibility is distinct from old.visibility
     and not (old.author_id = auth.uid() or private.is_superadmin()) then
    raise exception 'Die Sichtbarkeit kann nur die Autorin oder der Autor ändern.' using errcode = '42501', hint = 'visibility_author';
  end if;
  return new;
end;
$$;

-- Schutz-Trigger für eine Inhaltstabelle anlegen (wie apply_content_policies; p_kind 'listing' für Inserate)
create or replace function private.apply_content_guard(p_table regclass, p_kind text default null)
returns void
language plpgsql
set search_path = ''
as $$
declare
  n text := replace(coalesce(nullif(split_part(p_table::text, '.', 2), ''), p_table::text), '"', '');
begin
  if p_kind is null then
    execute format('create trigger %I before insert or update on %s for each row execute function private.guard_content()',
      n || '_guard', p_table);
  else
    execute format('create trigger %I before insert or update on %s for each row execute function private.guard_content(%L)',
      n || '_guard', p_table, p_kind);
  end if;
end;
$$;

revoke all on function private.apply_content_guard(regclass, text) from public;

select private.apply_content_guard('public.posts');

-- Weiches Löschen (deleted_at) für alle Inhaltstabellen. Per UPDATE geht es nicht, weil gelöschte Inhalte die
-- Lese-Policy nicht mehr erfüllen. Rechte wie beim Ändern: Autor:in als Mitglied, Moderation/Admin, Superadmin.
create or replace function public.soft_delete_content(p_table text, p_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $f$
declare
  v_tbl regclass;
  v_count int;
begin
  select c.tbl into v_tbl from private.content_tables c
  where c.tbl::text = p_table or c.tbl::text = 'public.' || p_table;
  if v_tbl is null then
    raise exception 'Unbekannter Inhaltstyp.' using errcode = '22023';
  end if;
  execute format(
    'update %s t set deleted_at = now()
     where t.id = $1 and t.deleted_at is null
       and ((t.author_id = auth.uid() and private.is_member(t.network_id))
            or private.is_network_moderator(t.network_id) or private.is_superadmin())', v_tbl)
  using p_id;
  get diagnostics v_count = row_count;
  return v_count > 0;
end;
$f$;

revoke all on function public.soft_delete_content(text, uuid) from public, anon;
grant execute on function public.soft_delete_content(text, uuid) to authenticated;
