-- 0008 – Vorlage-Netzwerk und Kopierfunktion (UB05 2.7, 2.9)
-- Die Vorlage hat nie Mitglieder und ist nie zugänglich (ausser im Superadmin). Kopiert wird nie etwas mit Personenbezug.

insert into public.networks (slug, name, country, currency, contract, status, is_template, website_label,
                             require_listing_review, require_admin_2fa)
values ('vorlage', 'Vorlage', 'DE', 'EUR', 'pilot', 'in_vorbereitung', true, 'Zur Website', true, false)
on conflict (slug) do nothing;

insert into public.categories (network_id, area, name, position)
select n.id, c.area, c.name, c.position
from public.networks n
cross join (values
  ('forum', 'Leerstand', 1), ('forum', 'Verkehr', 2), ('forum', 'Sauberkeit & Sicherheit', 3),
  ('forum', 'Veranstaltungen', 4), ('forum', 'Allgemein', 5),
  ('news', 'Allgemein', 1), ('news', 'Förderung', 2), ('news', 'Zahlen', 3),
  ('news', 'Recht & Steuern', 4), ('news', 'Stadtentwicklung', 5),
  ('karte', 'Idee', 1), ('karte', 'Problemstelle', 2), ('karte', 'Baustelle', 3),
  ('karte', 'Leerstand', 4), ('karte', 'Treffpunkt', 5)
) as c (area, name, position)
where n.slug = 'vorlage'
on conflict (network_id, area, name) do nothing;

-- Kopierschritte je Modul (erweiterbar: UB17 Ordner, UB19 Karten-Themen usw. tragen sich hier ein)
create table private.network_structure_steps (
  name text primary key,
  fn regprocedure not null,
  position int not null
);

create or replace function private.copy_categories(p_source uuid, p_target uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.categories (network_id, area, name, position)
  select p_target, c.area, c.name, c.position
  from public.categories c
  where c.network_id = p_source
  on conflict (network_id, area, name) do nothing
$$;

create or replace function private.copy_settings(p_source uuid, p_target uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.networks t
  set require_listing_review = s.require_listing_review,
      require_admin_2fa = s.require_admin_2fa,
      website_label = s.website_label
  from public.networks s
  where s.id = p_source and t.id = p_target
$$;

insert into private.network_structure_steps (name, fn, position) values
  ('kategorien', 'private.copy_categories(uuid, uuid)', 10),
  ('einstellungen', 'private.copy_settings(uuid, uuid)', 20)
on conflict (name) do nothing;

create or replace function private.copy_network_structure(p_source uuid, p_target uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  step record;
begin
  if p_source = p_target then
    raise exception 'Quelle und Ziel sind gleich.';
  end if;
  for step in select s.fn from private.network_structure_steps s order by s.position loop
    execute format('select %s($1, $2)', step.fn::regproc) using p_source, p_target;
  end loop;
end;
$$;

revoke all on function private.copy_categories(uuid, uuid), private.copy_settings(uuid, uuid),
  private.copy_network_structure(uuid, uuid) from public, anon, authenticated;
grant execute on function private.copy_network_structure(uuid, uuid) to service_role;
