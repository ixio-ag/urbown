-- RLS-Tests Netzwerke, Personen, Mitgliedschaften, Beiträge, Speicher (UB05 Block 3, Teil B2)
-- Eine Transaktion, am Ende Rollback: nichts bleibt in der Datenbank.
--   sh tests/sql/run.sh rls_netzwerke_tests.sql
-- Ausgabe: je Prüfung «PASS|FAIL · Person · Prüfung · erwartet · ist», am Ende die Summe.
begin;

create temp table r (n serial, person text, pruefung text, erwartet text, ist text) on commit drop;

-- Personen (feste IDs, Vorname = Kürzel der Person)
create temp table p (code text primary key, id uuid) on commit drop;
insert into p values
  ('M_MA',      '00000000-0000-4000-8000-00000000a001'),  -- Mitglied Mannheim (auch in gesperrt-test)
  ('M_DE',      '00000000-0000-4000-8000-00000000a002'),  -- Mitglied Demo, Profil «alle»
  ('M_BOTH',    '00000000-0000-4000-8000-00000000a003'),  -- Mitglied Mannheim und Demo
  ('A_MA',      '00000000-0000-4000-8000-00000000a004'),  -- Admin Mannheim (einziger)
  ('MOD_MA',    '00000000-0000-4000-8000-00000000a005'),  -- Moderator Mannheim
  ('SA',        '00000000-0000-4000-8000-00000000a006'),  -- Superadmin ohne Mitgliedschaft
  ('GESP_MS',   '00000000-0000-4000-8000-00000000a007'),  -- Mitgliedschaft Mannheim gesperrt
  ('GESP_KONTO','00000000-0000-4000-8000-00000000a008'),  -- Konto gesperrt (Mitglied Mannheim)
  ('A_HD',      '00000000-0000-4000-8000-00000000a009'),  -- Admin Heidelberg (in Vorbereitung)
  ('M_HD',      '00000000-0000-4000-8000-00000000a010');  -- Mitglied Heidelberg (in Vorbereitung)

grant select on p to anon, authenticated;

insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
select id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       lower(code) || '@rls.test', jsonb_build_object('first_name', code, 'last_name', 'Test')
from p;

update public.profiles set is_superadmin = true where id = (select id from p where code = 'SA');
update public.profiles set status = 'gesperrt' where id = (select id from p where code = 'GESP_KONTO');
update public.profiles set profile_visibility = 'alle' where id = (select id from p where code = 'M_DE');

insert into public.networks (id, slug, name, country, currency, contract, status) values
  ('00000000-0000-4000-8000-0000000000b1', 'rls-mannheim', 'Mannheim', 'DE', 'EUR', 'pilot', 'aktiv'),
  ('00000000-0000-4000-8000-0000000000b2', 'rls-demo', 'Demo', 'DE', 'EUR', 'demo', 'aktiv'),
  ('00000000-0000-4000-8000-0000000000b3', 'rls-heidelberg', 'Heidelberg', 'DE', 'EUR', 'pilot', 'in_vorbereitung'),
  ('00000000-0000-4000-8000-0000000000b4', 'rls-gesperrt', 'Gesperrt', 'CH', 'CHF', 'lizenz', 'gesperrt');

create temp table nw (code text primary key, id uuid) on commit drop;
insert into nw values ('MA', '00000000-0000-4000-8000-0000000000b1'), ('DE', '00000000-0000-4000-8000-0000000000b2'),
  ('HD', '00000000-0000-4000-8000-0000000000b3'), ('GS', '00000000-0000-4000-8000-0000000000b4');

insert into public.memberships (user_id, network_id, role, status)
select p.id, nw.id, x.role, x.status
from (values
  ('M_MA', 'MA', 'member', 'aktiv'), ('M_MA', 'GS', 'member', 'aktiv'),
  ('M_DE', 'DE', 'member', 'aktiv'),
  ('M_BOTH', 'MA', 'member', 'aktiv'), ('M_BOTH', 'DE', 'member', 'aktiv'),
  ('A_MA', 'MA', 'admin', 'aktiv'),
  ('MOD_MA', 'MA', 'moderator', 'aktiv'),
  ('GESP_MS', 'MA', 'member', 'gesperrt'),
  ('GESP_KONTO', 'MA', 'member', 'aktiv'),
  ('A_HD', 'HD', 'admin', 'aktiv'),
  ('M_HD', 'HD', 'member', 'aktiv')
) as x (person, net, role, status)
join p on p.code = x.person join nw on nw.code = x.net;

-- Beiträge (Text = Kennung), als Service eingefügt mit festem Moderationsstand
insert into public.posts (network_id, author_id, text, visibility, moderation, deleted_at)
select nw.id, p.id, x.label, x.vis, x.moderation, case when x.deleted then now() end
from (values
  ('MA', 'M_MA', 'p_live_netz', 'netz', 'live', false),
  ('MA', 'A_MA', 'p_live_alle', 'alle', 'live', false),
  ('MA', 'M_MA', 'p_wartet', 'netz', 'wartet', false),
  ('MA', 'M_BOTH', 'p_ausgeblendet', 'netz', 'ausgeblendet', false),
  ('MA', 'M_MA', 'p_geloescht', 'netz', 'live', true),
  ('DE', 'M_DE', 'd_live_netz', 'netz', 'live', false),
  ('DE', 'M_DE', 'd_live_alle', 'alle', 'live', false),
  ('HD', 'A_HD', 'h_live_alle', 'alle', 'live', false),
  ('GS', 'M_MA', 'g_live_alle', 'alle', 'live', false)
) as x (net, person, label, vis, moderation, deleted)
join p on p.code = x.person join nw on nw.code = x.net;

-- SQL als Person ausführen (null = anon). Fehler kommen als «ERR …» zurück.
create or replace function pg_temp.als(p_code text, p_sql text) returns text language plpgsql as $$
declare res text; uid uuid;
begin
  select id into uid from pg_temp.p where code = p_code;
  if p_code = 'anon' then
    perform set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);
    set local role anon;
  else
    perform set_config('request.jwt.claims',
      json_build_object('sub', uid, 'role', 'authenticated', 'session_id', 'sitzung-' || p_code)::text, true);
    set local role authenticated;
  end if;
  execute p_sql into res;
  reset role;
  return coalesce(res, '');
exception when others then
  reset role;
  return 'ERR ' || sqlerrm;
end;
$$;

create or replace function pg_temp.pruefe(p_person text, p_pruefung text, p_erwartet text, p_sql text) returns void
language plpgsql as $$
begin
  insert into pg_temp.r (person, pruefung, erwartet, ist) values (p_person, p_pruefung, p_erwartet, pg_temp.als(p_person, p_sql));
end;
$$;

-- Sichtbarkeit je Person -------------------------------------------------------------------------------------------
create temp table erwartet (person text, netze text, profile text, mitgliedschaften text, posts text, rollen text) on commit drop;
insert into erwartet values
  ('anon',       'ERR', 'ERR', 'ERR', 'ERR', 'ERR'),
  ('M_MA',       'rls-mannheim', 'A_MA,M_BOTH,M_DE,M_MA,MOD_MA', '6', 'd_live_alle,p_live_alle,p_live_netz,p_wartet', 'rls-mannheim:member'),
  ('M_DE',       'rls-demo', 'M_BOTH,M_DE', '2', 'd_live_alle,d_live_netz,p_live_alle', 'rls-demo:member'),
  ('M_BOTH',     'rls-demo,rls-mannheim', 'A_MA,M_BOTH,M_DE,M_MA,MOD_MA', '6', 'd_live_alle,d_live_netz,p_ausgeblendet,p_live_alle,p_live_netz', 'rls-demo:member,rls-mannheim:member'),
  ('A_MA',       'rls-mannheim', 'A_MA,GESP_KONTO,GESP_MS,M_BOTH,M_DE,M_MA,MOD_MA', '7', 'd_live_alle,p_ausgeblendet,p_live_alle,p_live_netz,p_wartet', 'rls-mannheim:admin'),
  ('MOD_MA',     'rls-mannheim', 'A_MA,GESP_KONTO,GESP_MS,M_BOTH,M_DE,M_MA,MOD_MA', '7', 'd_live_alle,p_ausgeblendet,p_live_alle,p_live_netz,p_wartet', 'rls-mannheim:moderator'),
  ('SA',         'rls-demo,rls-gesperrt,rls-heidelberg,rls-mannheim,vorlage', 'A_HD,A_MA,GESP_KONTO,GESP_MS,M_BOTH,M_DE,M_HD,M_MA,MOD_MA,SA', '11', 'd_live_alle,d_live_netz,g_live_alle,h_live_alle,p_ausgeblendet,p_live_alle,p_live_netz,p_wartet', ''),
  ('GESP_MS',    '', 'GESP_MS', '1', '', ''),
  ('GESP_KONTO', '', 'GESP_KONTO', '1', '', ''),
  ('A_HD',       'rls-heidelberg', 'A_HD,M_DE,M_HD', '3', 'd_live_alle,h_live_alle,p_live_alle', 'rls-heidelberg:admin'),
  ('M_HD',       '', 'M_HD', '1', '', '');

do $$
declare e record;
begin
  for e in select * from pg_temp.erwartet loop
    perform pg_temp.pruefe(e.person, 'Netzwerke', e.netze,
      $q$select string_agg(slug, ',' order by slug) from public.networks where slug like 'rls-%' or slug = 'vorlage'$q$);
    perform pg_temp.pruefe(e.person, 'Profile (netz/alle)', e.profile,
      $q$select string_agg(first_name, ',' order by first_name) from public.profiles where last_name = 'Test'$q$);
    perform pg_temp.pruefe(e.person, 'Mitgliedschaften (Anzahl)', e.mitgliedschaften,
      $q$select count(*)::text from public.memberships m join pg_temp.p on p.id = m.user_id$q$);
    perform pg_temp.pruefe(e.person, 'Posts (netz/alle, live/wartet/ausgeblendet, gelöscht)', e.posts,
      $q$select string_agg(text, ',' order by text) from public.posts where text ~ '^[pdhg]_'$q$);
    perform pg_temp.pruefe(e.person, 'my_networks()', case when e.person = 'anon' then 'ERR' else e.rollen end,
      $q$select string_agg(slug || ':' || role, ',' order by slug) from public.my_networks() where slug like 'rls-%'$q$);
  end loop;
end $$;

-- Speicher network-branding: wer darf schreiben (Pfad <network_id>/logo-….png)
select pg_temp.pruefe('A_MA', 'Speicher: Logo Mannheim schreiben', 'true',
  $q$select private.can_write_branding('00000000-0000-4000-8000-0000000000b1/logo-1.png')::text$q$);
select pg_temp.pruefe('A_MA', 'Speicher: Logo Demo schreiben (fremdes Netzwerk)', 'false',
  $q$select private.can_write_branding('00000000-0000-4000-8000-0000000000b2/logo-1.png')::text$q$);
select pg_temp.pruefe('M_MA', 'Speicher: Logo Mannheim schreiben (Mitglied)', 'false',
  $q$select private.can_write_branding('00000000-0000-4000-8000-0000000000b1/logo-1.png')::text$q$);
select pg_temp.pruefe('SA', 'Speicher: Logo Demo schreiben (Superadmin)', 'true',
  $q$select private.can_write_branding('00000000-0000-4000-8000-0000000000b2/logo-1.png')::text$q$);
select pg_temp.pruefe('A_HD', 'Speicher: Logo Heidelberg (in Vorbereitung)', 'true',
  $q$select private.can_write_branding('00000000-0000-4000-8000-0000000000b3/logo-1.png')::text$q$);
select pg_temp.pruefe('A_MA', 'Speicher: ungültiger Pfad/SVG', 'false',
  $q$select private.can_write_branding('00000000-0000-4000-8000-0000000000b1/logo-1.svg')::text$q$);
select pg_temp.pruefe('A_MA', 'Speicher: Objekt direkt anlegen (RLS)', 'ok',
  $q$insert into storage.objects (bucket_id, name, metadata) values ('network-branding', '00000000-0000-4000-8000-0000000000b1/logo-rls.png', '{"size": 1000, "mimetype": "image/png"}') returning 'ok'$q$);
select pg_temp.pruefe('M_MA', 'Speicher: Objekt direkt anlegen (Mitglied)', 'ERR new row violates row-level security policy for table "objects"',
  $q$insert into storage.objects (bucket_id, name, metadata) values ('network-branding', '00000000-0000-4000-8000-0000000000b1/logo-rls2.png', '{"size": 1000, "mimetype": "image/png"}') returning 'ok'$q$);
select pg_temp.pruefe('A_MA', 'Speicher: Logo über 1,5 MB', 'ERR Das Logo ist grösser als 1,5 MB.',
  $q$insert into storage.objects (bucket_id, name, metadata) values ('network-branding', '00000000-0000-4000-8000-0000000000b1/logo-gross.png', '{"size": 2000000, "mimetype": "image/png"}') returning 'ok'$q$);
select pg_temp.pruefe('A_MA', 'Speicher: Titelbild als PNG', 'ERR Titelbild bitte als JPG oder WebP.',
  $q$insert into storage.objects (bucket_id, name, metadata) values ('network-branding', '00000000-0000-4000-8000-0000000000b1/cover-1.png', '{"size": 1000, "mimetype": "image/png"}') returning 'ok'$q$);

-- Angriffstests ------------------------------------------------------------------------------------------------------
select pg_temp.pruefe('M_MA', 'Angriff: is_superadmin setzen', 'ERR Diese Angaben kann nur urbown.com ändern.',
  $q$update public.profiles set is_superadmin = true where id = auth.uid() returning 'geändert'$q$);
select pg_temp.pruefe('M_MA', 'Angriff: eigenen Kontostatus setzen', 'ERR Diese Angaben kann nur urbown.com ändern.',
  $q$update public.profiles set first_login_pending = true where id = auth.uid() returning 'geändert'$q$);
select pg_temp.pruefe('M_MA', 'Erlaubt: eigenen Namen ändern', 'geändert',
  $q$update public.profiles set location_note = 'P7, 14' where id = auth.uid() returning 'geändert'$q$);
select pg_temp.pruefe('M_MA', 'Angriff: eigene Rolle auf admin', '0 Zeilen',
  $q$with u as (update public.memberships set role = 'admin' where user_id = auth.uid() returning 1) select count(*) || ' Zeilen' from u$q$);
select pg_temp.pruefe('A_MA', 'Angriff: eigene Rolle/Status (Admin)', 'ERR Die eigene Rolle und den eigenen Status kann niemand selbst ändern.',
  $q$update public.memberships set status = 'gesperrt' where user_id = auth.uid() returning 'geändert'$q$);
select pg_temp.pruefe('A_MA', 'Erlaubt: Badge eines Mitglieds ändern', 'geändert',
  $q$update public.memberships set badge = 'gewerbe' where user_id = '00000000-0000-4000-8000-00000000a001' and network_id = '00000000-0000-4000-8000-0000000000b1' returning 'geändert'$q$);
select pg_temp.pruefe('A_MA', 'Angriff: letzten Admin entfernen (eigene Mitgliedschaft löschen)', 'ERR Das Netzwerk braucht mindestens eine aktive Administration.',
  $q$delete from public.memberships where user_id = auth.uid() returning 'gelöscht'$q$);
select pg_temp.pruefe('SA', 'Angriff: letzten Admin herabstufen (auch Superadmin)', 'ERR Das Netzwerk braucht mindestens eine aktive Administration.',
  $q$update public.memberships set role = 'member' where user_id = '00000000-0000-4000-8000-00000000a004' returning 'geändert'$q$);
select pg_temp.pruefe('M_MA', 'Angriff: network_id eines Posts ändern', 'ERR Netzwerk, Autor und Erstelldatum eines Inhalts sind fest.',
  $q$update public.posts set network_id = '00000000-0000-4000-8000-0000000000b2' where text = 'p_live_netz' returning 'geändert'$q$);
select pg_temp.pruefe('M_MA', 'Angriff: eigenen Post freigeben (moderation)', 'ERR Freigeben und Ausblenden kann nur die Moderation.',
  $q$update public.posts set moderation = 'live' where text = 'p_wartet' returning 'geändert'$q$);
select pg_temp.pruefe('MOD_MA', 'Erlaubt: Moderator gibt Post frei', 'geändert',
  $q$update public.posts set moderation = 'live' where text = 'p_wartet' returning 'geändert'$q$);
select pg_temp.pruefe('MOD_MA', 'Angriff: Sichtbarkeit fremder Post (Moderator)', 'ERR Die Sichtbarkeit kann nur die Autorin oder der Autor ändern.',
  $q$update public.posts set visibility = 'alle' where text = 'p_live_netz' returning 'geändert'$q$);
select pg_temp.pruefe('M_MA', 'Weich löschen per UPDATE (geht nicht, Lese-Policy)', 'ERR new row violates row-level security policy for table "posts"',
  $q$update public.posts set deleted_at = now() where text = 'p_live_netz'$q$);
select pg_temp.pruefe('M_DE', 'Angriff: fremden Post weich löschen', 'false',
  $q$select public.soft_delete_content('posts', (select id from public.posts where text = 'p_live_alle'))::text$q$);
select pg_temp.pruefe('M_MA', 'Erlaubt: eigenen Post weich löschen (soft_delete_content)', 'true',
  $q$select public.soft_delete_content('posts', (select id from public.posts where text = 'p_live_netz'))::text$q$);
select pg_temp.pruefe('M_MA', 'Angriff: soft_delete_content auf andere Tabelle', 'ERR Unbekannter Inhaltstyp.',
  $q$select public.soft_delete_content('memberships', auth.uid())::text$q$);
insert into r (person, pruefung, erwartet, ist)
select '(Kontrolle)', 'p_live_netz hat deleted_at', 'true', (deleted_at is not null)::text from public.posts where text = 'p_live_netz';
select pg_temp.pruefe('M_MA', 'Angriff: Post endgültig löschen', '0 Zeilen',
  $q$with d as (delete from public.posts where text = 'p_wartet' returning 1) select count(*) || ' Zeilen' from d$q$);
select pg_temp.pruefe('A_MA', 'Angriff: Admin ändert Kürzel', 'ERR Diese Angaben kann nur urbown.com ändern.',
  $q$update public.networks set slug = 'rls-mannheim-neu' where slug = 'rls-mannheim' returning 'geändert'$q$);
select pg_temp.pruefe('A_MA', 'Angriff: Admin ändert Status', 'ERR Diese Angaben kann nur urbown.com ändern.',
  $q$update public.networks set status = 'gesperrt' where slug = 'rls-mannheim' returning 'geändert'$q$);
select pg_temp.pruefe('A_MA', 'Angriff: Admin ändert Vertrag', 'ERR Diese Angaben kann nur urbown.com ändern.',
  $q$update public.networks set contract = 'lizenz' where slug = 'rls-mannheim' returning 'geändert'$q$);
select pg_temp.pruefe('A_MA', 'Erlaubt: Admin ändert Branding', 'geändert',
  $q$update public.networks set org_name = 'Stadt Mannheim', website_url = 'https://www.mannheim.de' where slug = 'rls-mannheim' returning 'geändert'$q$);
select pg_temp.pruefe('SA', 'Superadmin: Kürzel eines aktiven Netzwerks ändern', 'ERR Das Kürzel kann nicht mehr geändert werden, weil das Netzwerk schon aktiv war.',
  $q$update public.networks set slug = 'rls-mannheim-neu' where slug = 'rls-mannheim' returning 'geändert'$q$);
select pg_temp.pruefe('SA', 'Superadmin: Kürzel in Vorbereitung korrigieren', 'geändert',
  $q$update public.networks set slug = 'rls-heidelberg2' where slug = 'rls-heidelberg' returning 'geändert'$q$);
select pg_temp.pruefe('M_MA', 'Angriff: Post in fremdes Netzwerk schreiben', 'ERR new row violates row-level security policy for table "posts"',
  $q$insert into public.posts (network_id, author_id, text) values ('00000000-0000-4000-8000-0000000000b2', auth.uid(), 'fremd') returning 'ok'$q$);
select pg_temp.pruefe('M_MA', 'Angriff: Post als andere Person schreiben', 'ERR new row violates row-level security policy for table "posts"',
  $q$insert into public.posts (network_id, author_id, text) values ('00000000-0000-4000-8000-0000000000b1', '00000000-0000-4000-8000-00000000a004', 'gefälscht') returning 'ok'$q$);
select pg_temp.pruefe('M_MA', 'Post schreiben: Moderation vom Server', 'live|null',
  $q$insert into public.posts (network_id, author_id, text, moderation, hidden_by) values ('00000000-0000-4000-8000-0000000000b1', auth.uid(), 'neu', 'ausgeblendet', auth.uid()) returning moderation || '|' || coalesce(hidden_by::text, 'null')$q$);
select pg_temp.pruefe('M_MA', 'Angriff: Mitgliedschaft in Demo anlegen', 'ERR new row violates row-level security policy for table "memberships"',
  $q$insert into public.memberships (user_id, network_id) values (auth.uid(), '00000000-0000-4000-8000-0000000000b2') returning 'ok'$q$);
select pg_temp.pruefe('SA', 'Angriff: Mitglied in der Vorlage', 'ERR Die Vorlage hat keine Mitglieder.',
  $q$insert into public.memberships (user_id, network_id) values ('00000000-0000-4000-8000-00000000a001', (select id from public.networks where slug = 'vorlage')) returning 'ok'$q$);
select pg_temp.pruefe('anon', 'Angriff: anon liest networks', 'ERR permission denied for table networks',
  $q$select count(*)::text from public.networks$q$);
select pg_temp.pruefe('anon', 'anon: Login-Info aktives Netzwerk', 'Mannheim',
  $q$select name from public.get_network_login_info('rls-mannheim')$q$);
select pg_temp.pruefe('anon', 'anon: Login-Info Netzwerk in Vorbereitung', '',
  $q$select name from public.get_network_login_info('rls-heidelberg2')$q$);
select pg_temp.pruefe('M_MA', 'Netzwerk-Verzeichnis (nur aktive, ohne Vorlage)', 'rls-demo,rls-mannheim',
  $q$select string_agg(slug, ',' order by slug) from public.network_directory where slug like 'rls-%' or slug = 'vorlage'$q$);
select pg_temp.pruefe('M_HD', 'Netzwerk-Verzeichnis ohne Zugang', '',
  $q$select string_agg(slug, ',' order by slug) from public.network_directory where slug like 'rls-%'$q$);
select pg_temp.pruefe('M_MA', 'Angriff: network_stats lesen', '0',
  $q$select count(*)::text from public.network_stats$q$);
select pg_temp.pruefe('M_MA', 'Angriff: Audit-Log lesen', 'ERR permission denied for table audit_log',
  $q$select count(*)::text from private.audit_log$q$);
select pg_temp.pruefe('M_MA', 'Angriff: Struktur kopieren', 'ERR permission denied for function copy_network_structure',
  $q$select private.copy_network_structure('00000000-0000-4000-8000-0000000000b1', '00000000-0000-4000-8000-0000000000b2')::text$q$);
select pg_temp.pruefe('M_MA', 'Angriff: Superadmin-Eintritt protokollieren', 'ERR Kein Zugriff.',
  $q$select public.log_superadmin_enter('00000000-0000-4000-8000-0000000000b1')::text$q$);
select pg_temp.pruefe('SA', 'Superadmin-Eintritt: erster Aufruf je Sitzung', 'true',
  $q$select public.log_superadmin_enter('00000000-0000-4000-8000-0000000000b1')::text$q$);
select pg_temp.pruefe('SA', 'Superadmin-Eintritt: zweiter Aufruf gleiche Sitzung', 'false',
  $q$select public.log_superadmin_enter('00000000-0000-4000-8000-0000000000b1')::text$q$);
select pg_temp.pruefe('M_MA', 'Besuch merken: erster Aufruf', 'true',
  $q$select public.touch_network_visit('00000000-0000-4000-8000-0000000000b1')::text$q$);
select pg_temp.pruefe('M_MA', 'Besuch merken: innert 30 Min. nicht erneut', 'false',
  $q$select public.touch_network_visit('00000000-0000-4000-8000-0000000000b1')::text$q$);
update public.memberships set last_visit_at = now() - interval '5 minutes', prev_visit_at = '2026-01-01'
  where user_id = '00000000-0000-4000-8000-00000000a001' and network_id = '00000000-0000-4000-8000-0000000000b1';
select pg_temp.pruefe('M_MA', 'Besuch innert 30 Min.: kein neuer Besuch', 'false',
  $q$select public.touch_network_visit('00000000-0000-4000-8000-0000000000b1')::text$q$);
select pg_temp.pruefe('M_MA', 'Besuch innert 30 Min.: last_visit_at aktuell, prev_visit_at bleibt', 'true|true',
  $q$select (last_visit_at > now() - interval '1 minute')::text || '|' || (prev_visit_at = '2026-01-01')::text
     from public.memberships where user_id = auth.uid() and network_id = '00000000-0000-4000-8000-0000000000b1'$q$);
update public.memberships set last_visit_at = now() - interval '31 minutes'
  where user_id = '00000000-0000-4000-8000-00000000a001' and network_id = '00000000-0000-4000-8000-0000000000b1';
select pg_temp.pruefe('M_MA', 'Besuch merken: nach 31 Min. erneut', 'true',
  $q$select public.touch_network_visit('00000000-0000-4000-8000-0000000000b1')::text$q$);
select pg_temp.pruefe('M_MA', 'Besuch merken: alter Wert in prev_visit_at', 'true',
  $q$select (prev_visit_at < last_visit_at)::text from public.memberships where user_id = auth.uid() and network_id = '00000000-0000-4000-8000-0000000000b1'$q$);
select pg_temp.pruefe('M_HD', 'Besuch merken ohne Zugang', 'false',
  $q$select public.touch_network_visit('00000000-0000-4000-8000-0000000000b3')::text$q$);

-- Reservierte Kürzel (0002, 0013) und Prüffunktion für das Formular
select pg_temp.pruefe('SA', 'Kürzel reserviert: teilen, gesuch, gesuche, admin, vorlage', 'reserviert,reserviert,reserviert,reserviert,reserviert',
  $q$select string_agg(public.check_network_slug(s), ',' order by o) from unnest(array['teilen', 'gesuch', 'gesuche', 'admin', 'vorlage']) with ordinality as t(s, o)$q$);
select pg_temp.pruefe('SA', 'Kürzel: vergeben / frei / ungültig', 'vergeben|frei|ungueltig',
  $q$select public.check_network_slug('rls-mannheim') || '|' || public.check_network_slug('neue-stadt') || '|' || public.check_network_slug('a--b')$q$);
select pg_temp.pruefe('M_MA', 'Angriff: Kürzel-Prüfung als Mitglied', 'ERR Kein Zugriff.',
  $q$select public.check_network_slug('neue-stadt')$q$);
select pg_temp.pruefe('SA', 'Netzwerk mit reserviertem Kürzel «teilen» anlegen', 'ERR Dieses Kürzel ist reserviert.',
  $q$insert into public.networks (slug, name, country, currency) values ('teilen', 'X', 'DE', 'EUR') returning 'ok'$q$);

-- Ergebnis ------------------------------------------------------------------------------------------------------------
-- «ERR» allein = irgendein Fehler (Zugriff verweigert); sonst exakter Vergleich
alter table r add column ok boolean;
update r set ok = (erwartet = ist) or (erwartet = 'ERR' and ist like 'ERR %');
select (case when ok then 'PASS' else 'FAIL' end) || ' · ' || person || ' · ' || pruefung || ' · erwartet: ' || erwartet
       || case when erwartet = ist then '' else ' · ist: ' || ist end
from r order by n;
select 'Summe: ' || count(*) filter (where ok) || ' PASS / ' || count(*) filter (where not ok) || ' FAIL' from r;

rollback;
