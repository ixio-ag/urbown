-- 0009 – RPCs der App (UB05 2.3, 2.4): zugängliche Netzwerke, Besuch merken, Superadmin-Eintritt protokollieren

-- Zugängliche Netzwerke der angemeldeten Person mit Rolle, Badge und letztem Besuch (für Weiterleitung, Auswahl, Wechsel)
create or replace function public.my_networks()
returns table (
  id uuid,
  slug text,
  name text,
  status text,
  logo_path text,
  role text,
  badge text,
  last_visit_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select n.id, n.slug, n.name, n.status, n.logo_path, m.role, m.badge, m.last_visit_at
  from public.memberships m
  join public.networks n on n.id = m.network_id
  join public.profiles p on p.id = m.user_id
  where m.user_id = auth.uid()
    and m.status = 'aktiv'
    and p.status = 'aktiv'
    and not n.is_template
    and (n.status = 'aktiv' or (n.status = 'in_vorbereitung' and m.role = 'admin'))
  order by m.last_visit_at desc nulls last, n.name
$$;

-- Besuch merken (2.3, 2.4): last_visit_at bei jedem Betreten aktuell (Ziel «zuletzt besucht»). Ein neuer Besuch beginnt
-- frühestens 30 Minuten nach dem letzten: nur dann wandert der alte Wert nach prev_visit_at (Grundlage «neu seit Ihrem
-- letzten Besuch», UB11). true = neuer Besuch begonnen.
create or replace function public.touch_network_visit(p_network_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $f$
declare
  v_last timestamptz;
  v_new boolean;
begin
  if not private.is_member(p_network_id) then
    return false;
  end if;
  select m.last_visit_at into v_last
  from public.memberships m
  where m.user_id = auth.uid() and m.network_id = p_network_id
  for update;
  v_new := v_last is null or v_last < now() - interval '30 minutes';
  update public.memberships m
  set prev_visit_at = case when v_new then v_last else m.prev_visit_at end,
      last_visit_at = now()
  where m.user_id = auth.uid() and m.network_id = p_network_id;
  return v_new;
end;
$f$;

-- Superadmin betritt ein Netzwerk ohne eigene Mitgliedschaft: ein Eintrag je Sitzung und Netzwerk
create or replace function public.log_superadmin_enter(p_network_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_session text := coalesce(auth.jwt() ->> 'session_id', '');
begin
  if not private.is_superadmin() then
    raise exception 'Kein Zugriff.' using errcode = '42501';
  end if;
  if not exists (select 1 from public.networks where id = p_network_id) then
    return false;
  end if;
  if exists (
    select 1 from private.audit_log a
    where a.action = 'superadmin_betreten' and a.actor_id = auth.uid() and a.network_id = p_network_id
      and a.details ->> 'session_id' = v_session
  ) then
    return false;
  end if;
  insert into private.audit_log (actor_id, action, target_type, target_id, network_id, details)
  values (auth.uid(), 'superadmin_betreten', 'network', p_network_id::text, p_network_id,
          jsonb_build_object('session_id', v_session));
  return true;
end;
$$;

revoke all on function public.my_networks(), public.touch_network_visit(uuid), public.log_superadmin_enter(uuid) from public, anon;
grant execute on function public.my_networks(), public.touch_network_visit(uuid), public.log_superadmin_enter(uuid) to authenticated;
