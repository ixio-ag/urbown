-- 0012 – Superadmin «Netzwerke» (UB05 2.8–2.10): Kürzel prüfen, Netzwerk anlegen und klonen, Status ändern
-- Anlegen/Klonen laufen über die Edge Functions create-network und clone-network (Service-Rolle). Die Datenbank-Arbeit
-- je Vorgang steckt in EINER Funktion (eine Transaktion). Konten legt die Edge Function über die GoTrue-Admin-API an.

-- Kürzel prüfen: frei | vergeben | reserviert | ungueltig. check_slug_service für die Edge Functions (Service-Rolle),
-- check_network_slug für die Live-Prüfung im Formular (nur Superadmin).
create or replace function public.check_slug_service(p_slug text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when p_slug is null or char_length(p_slug) not between 3 and 40 or p_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then 'ungueltig'
    when exists (select 1 from private.reserved_slugs r where r.slug = p_slug) then 'reserviert'
    when exists (select 1 from public.networks n where n.slug = p_slug) then 'vergeben'
    else 'frei'
  end
$$;

create or replace function public.check_network_slug(p_slug text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not private.is_superadmin() then
    raise exception 'Kein Zugriff.' using errcode = '42501';
  end if;
  return public.check_slug_service(p_slug);
end;
$$;

revoke all on function public.check_slug_service(text) from public, anon, authenticated;
grant execute on function public.check_slug_service(text) to service_role;
revoke all on function public.check_network_slug(text) from public, anon;
grant execute on function public.check_network_slug(text) to authenticated;

-- Konto-ID zu einer E-Mail (nur Service-Rolle, für create-network)
create or replace function public.admin_find_user_id(p_email text)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select u.id from auth.users u where lower(u.email) = lower(btrim(p_email)) limit 1
$$;

-- Ist die Person Superadmin? (nur Service-Rolle, Prüfung in den Edge Functions)
create or replace function public.admin_is_superadmin(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.profiles p where p.id = p_user and p.is_superadmin and p.status = 'aktiv')
$$;

-- Neue Stadt anlegen (2.8): Netzwerk in Vorbereitung, Struktur aus der Vorlage, Admin-Mitgliedschaft, Audit-Log
create or replace function public.admin_create_network(
  p_actor uuid,
  p_name text,
  p_slug text,
  p_country text,
  p_currency text,
  p_contract text,
  p_pilot boolean,
  p_org_name text,
  p_started_year int,
  p_admin_user uuid,
  p_admin_is_new boolean
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_template uuid;
begin
  if not public.admin_is_superadmin(p_actor) then
    raise exception 'Kein Zugriff.' using errcode = '42501';
  end if;
  if p_contract not in ('pilot', 'lizenz') then
    raise exception 'Vertrag «demo» nur über «Klonen».' using errcode = '22023';
  end if;
  if exists (select 1 from public.networks where slug = p_slug) then
    raise exception 'Dieses Kürzel ist schon vergeben.' using errcode = '23505', hint = 'slug_taken';
  end if;

  insert into public.networks (slug, name, country, currency, contract, status, pilot_ends_at, org_name, started_year, created_by)
  values (p_slug, btrim(p_name), p_country, p_currency, p_contract, 'in_vorbereitung',
          case when p_pilot then (current_date + interval '6 months')::date end,
          nullif(btrim(coalesce(p_org_name, '')), ''), p_started_year, p_actor)
  returning id into v_id;

  select id into v_template from public.networks where slug = 'vorlage' and is_template;
  perform private.copy_network_structure(v_template, v_id);

  if p_admin_is_new then
    update public.profiles set first_login_pending = true where id = p_admin_user;
  end if;
  insert into public.memberships (user_id, network_id, role, badge, status)
  values (p_admin_user, v_id, 'admin', 'mitarbeiter_stadt', 'aktiv');

  insert into private.audit_log (actor_id, action, target_type, target_id, network_id, details)
  values (p_actor, 'netzwerk_angelegt', 'network', v_id::text, v_id,
          jsonb_build_object('slug', p_slug, 'contract', p_contract, 'admin_user', p_admin_user, 'admin_neu', p_admin_is_new));
  return v_id;
end;
$$;

-- Netzwerk klonen (2.9): Struktur und Einstellungen, auf Wunsch Organisation/Website (Dateien kopiert die Edge Function).
-- Keine Personendaten.
create or replace function public.admin_clone_network(
  p_actor uuid,
  p_source uuid,
  p_name text,
  p_slug text,
  p_contract text,
  p_with_branding boolean
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  s public.networks%rowtype;
begin
  if not public.admin_is_superadmin(p_actor) then
    raise exception 'Kein Zugriff.' using errcode = '42501';
  end if;
  select * into s from public.networks where id = p_source;
  if not found or s.is_template then
    raise exception 'Quelle nicht gefunden.' using errcode = '22023';
  end if;
  if p_contract not in ('pilot', 'lizenz', 'demo') then
    raise exception 'Ungültiger Vertrag.' using errcode = '22023';
  end if;
  if exists (select 1 from public.networks where slug = p_slug) then
    raise exception 'Dieses Kürzel ist schon vergeben.' using errcode = '23505', hint = 'slug_taken';
  end if;

  insert into public.networks (slug, name, country, currency, contract, status, is_demo, cloned_from, created_by,
                               org_name, website_url, website_label)
  values (p_slug, btrim(p_name), s.country, s.currency, p_contract, 'in_vorbereitung', p_contract = 'demo', s.id, p_actor,
          case when p_with_branding then s.org_name end,
          case when p_with_branding then s.website_url end,
          case when p_with_branding then s.website_label else 'Zur Website' end)
  returning id into v_id;

  perform private.copy_network_structure(s.id, v_id);

  insert into private.audit_log (actor_id, action, target_type, target_id, network_id, details)
  values (p_actor, 'netzwerk_geklont', 'network', v_id::text, v_id,
          jsonb_build_object('slug', p_slug, 'quelle', s.slug, 'branding', p_with_branding));
  return v_id;
end;
$$;

revoke all on function public.admin_find_user_id(text), public.admin_is_superadmin(uuid),
  public.admin_create_network(uuid, text, text, text, text, text, boolean, text, int, uuid, boolean),
  public.admin_clone_network(uuid, uuid, text, text, text, boolean)
from public, anon, authenticated;
grant execute on function public.admin_find_user_id(text), public.admin_is_superadmin(uuid),
  public.admin_create_network(uuid, text, text, text, text, text, boolean, text, int, uuid, boolean),
  public.admin_clone_network(uuid, uuid, text, text, text, boolean)
to service_role;

-- Status ändern (Superadmin, mit Audit-Log)
create or replace function public.set_network_status(p_network_id uuid, p_status text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old text;
begin
  if not private.is_superadmin() then
    raise exception 'Kein Zugriff.' using errcode = '42501';
  end if;
  if p_status not in ('in_vorbereitung', 'aktiv', 'gesperrt') then
    raise exception 'Ungültiger Status.' using errcode = '22023';
  end if;
  select status into v_old from public.networks where id = p_network_id and not is_template for update;
  if v_old is null then
    raise exception 'Netzwerk nicht gefunden.' using errcode = '22023';
  end if;
  if v_old = p_status then
    return false;
  end if;
  update public.networks set status = p_status where id = p_network_id;
  insert into private.audit_log (actor_id, action, target_type, target_id, network_id, details)
  values (auth.uid(), 'netzwerk_status', 'network', p_network_id::text, p_network_id,
          jsonb_build_object('alt', v_old, 'neu', p_status));
  return true;
end;
$$;

revoke all on function public.set_network_status(uuid, text) from public, anon;
grant execute on function public.set_network_status(uuid, text) to authenticated;
