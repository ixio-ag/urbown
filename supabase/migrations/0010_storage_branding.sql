-- 0010 – Speicherbereich network-branding (UB05 2.10, Lehre drivers.one 0084)
-- Öffentlich lesbar (Logo und Name erscheinen schon auf dem Login). Pfad: <network_id>/logo-….<ext> bzw. cover-….<ext>.
-- Logo: PNG, JPG, WebP, max. 1,5 MB. Titelbild: JPG, WebP, max. 5 MB. Kein SVG (Skripte in SVG-Dateien).
-- Schreiben: Admin des Netzwerks und Superadmin.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('network-branding', 'network-branding', true, 5242880, array['image/png', 'image/jpeg', 'image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- Netzwerk-ID aus dem Pfad (erste Ebene), null bei ungültigem Pfad
create or replace function private.branding_network_id(p_name text)
returns uuid
language sql
immutable
set search_path = ''
as $$
  select case
    when split_part(p_name, '/', 1) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      then split_part(p_name, '/', 1)::uuid
  end
$$;

create or replace function private.can_write_branding(p_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.branding_network_id(p_name) is not null
    and split_part(p_name, '/', 2) ~ '^(logo|cover)-[a-z0-9-]{1,60}\.(png|jpg|jpeg|webp)$'
    and split_part(p_name, '/', 3) = ''
    and (private.is_network_admin(private.branding_network_id(p_name)) or private.is_superadmin())
$$;

revoke all on function private.branding_network_id(text), private.can_write_branding(text) from public;
grant execute on function private.branding_network_id(text), private.can_write_branding(text) to authenticated, service_role;

-- Lesen: der Bucket ist öffentlich; die Policy braucht der Upload mit upsert (Storage-API liest die Zeile zurück)
create policy network_branding_select on storage.objects
  for select to authenticated
  using (bucket_id = 'network-branding');

create policy network_branding_insert on storage.objects
  for insert to authenticated
  with check (bucket_id = 'network-branding' and (select private.can_write_branding(name)));

create policy network_branding_update on storage.objects
  for update to authenticated
  using (bucket_id = 'network-branding' and (select private.can_write_branding(name)))
  with check (bucket_id = 'network-branding' and (select private.can_write_branding(name)));

create policy network_branding_delete on storage.objects
  for delete to authenticated
  using (bucket_id = 'network-branding' and (select private.can_write_branding(name)));

-- Grösse und Typ je Art in der Datenbank (der Bucket erlaubt höchstens 5 MB und PNG/JPG/WebP)
create or replace function private.guard_branding_object()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_kind text := split_part(split_part(new.name, '/', 2), '-', 1);
  v_size bigint := nullif(new.metadata ->> 'size', '')::bigint;
  v_mime text := new.metadata ->> 'mimetype';
begin
  if new.bucket_id <> 'network-branding' then
    return new;
  end if;
  if v_kind = 'logo' then
    if v_size is not null and v_size > 1572864 then
      raise exception 'Das Logo ist grösser als 1,5 MB.' using errcode = 'P0001', hint = 'logo_too_large';
    end if;
    if v_mime is not null and v_mime not in ('image/png', 'image/jpeg', 'image/webp') then
      raise exception 'Logo bitte als PNG, JPG oder WebP.' using errcode = 'P0001', hint = 'logo_type';
    end if;
  elsif v_kind = 'cover' then
    if v_size is not null and v_size > 5242880 then
      raise exception 'Das Titelbild ist grösser als 5 MB.' using errcode = 'P0001', hint = 'cover_too_large';
    end if;
    if v_mime is not null and v_mime not in ('image/jpeg', 'image/webp') then
      raise exception 'Titelbild bitte als JPG oder WebP.' using errcode = 'P0001', hint = 'cover_type';
    end if;
  end if;
  return new;
end;
$$;

create trigger network_branding_guard
  before insert or update on storage.objects
  for each row execute function private.guard_branding_object();
