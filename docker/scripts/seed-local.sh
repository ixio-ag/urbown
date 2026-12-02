#!/bin/sh
# Lokale Testdaten (UB05 Block 3, Teil B3): Netzwerke, Testkonten je Person, Mitgliedschaften, einige Beiträge.
# NUR LOKAL: bricht ab bei NODE_ENV=production, auf einem Server oder ohne lokalen Container urbown-db.
# Passwörter werden zufällig erzeugt und nie angezeigt; sie stehen nur in den gitignorierten Dateien
#   docker/scripts/TEST-ACCOUNTS.md   (für Marc)
#   tests/.test-accounts.json         (für Playwright)
# Läuft mehrfach: entfernt vorher die eigenen Testkonten (@urbown.test) und Testnetzwerke im lokalen Stack.
#   sh docker/scripts/seed-local.sh
set -eu
DIR="$(cd "$(dirname "$0")/.." && pwd)"
. "$DIR/scripts/local-guard.sh"
COMPOSE="$DIR/compose.yml"
if (cd "$DIR" && pwd -W) >/dev/null 2>&1; then COMPOSE="$(cd "$DIR" && pwd -W)/compose.yml"; fi
sql() { MSYS_NO_PATHCONV=1 docker compose -f "$COMPOSE" exec -T db psql -v ON_ERROR_STOP=1 -U supabase_admin -d postgres -qtA "$@"; }
pw() { openssl rand -base64 32 | tr -dc 'A-Za-z0-9' | cut -c1-20; }

ACCOUNTS="$DIR/scripts/TEST-ACCOUNTS.md"
JSON="$DIR/../tests/.test-accounts.json"
umask 077

echo "Alte lokale Testdaten entfernen …"
sql <<'SQL' >/dev/null
-- zuerst die Netzwerke (Mitgliedschaften fallen mit), dann die Konten
delete from public.networks where slug in ('mannheim', 'demo', 'heidelberg', 'gesperrt-test') or slug like 'e2e-%';
delete from auth.users where email like '%@urbown.test';
SQL

echo "Netzwerke anlegen …"
sql <<'SQL' >/dev/null
insert into public.networks (slug, name, country, currency, contract, status, is_demo, pilot_ends_at, started_year, org_name, website_url)
values
  ('mannheim', 'Mannheim', 'DE', 'EUR', 'lizenz', 'aktiv', false, null, 2022, 'Stadt Mannheim, Wirtschaftsförderung', 'https://www.mannheim.de'),
  ('demo', 'Demo', 'DE', 'EUR', 'demo', 'aktiv', true, null, 2026, 'Demo-Netzwerk Innenstadt', 'https://urbown.com'),
  ('heidelberg', 'Heidelberg', 'DE', 'EUR', 'pilot', 'in_vorbereitung', false, current_date + interval '6 months', null, null, null),
  ('gesperrt-test', 'Gesperrt (Test)', 'CH', 'CHF', 'pilot', 'gesperrt', false, null, null, null, null);
select private.copy_network_structure((select id from public.networks where slug = 'vorlage'), id)
from public.networks where slug in ('mannheim', 'demo', 'heidelberg', 'gesperrt-test');
SQL

# Personen: Kürzel | E-Mail | Vorname | Name
PERSONS="superadmin|superadmin@urbown.test|Sara|Superadmin
admin-mannheim|admin.mannheim@urbown.test|Anna|Admin
moderator-mannheim|moderator.mannheim@urbown.test|Mario|Moderator
mitglied-mannheim|mitglied.mannheim@urbown.test|Mia|Mannheim
mitglied-demo|mitglied.demo@urbown.test|Dario|Demo
mitglied-beide|mitglied.beide@urbown.test|Bea|Beide
mitgliedschaft-gesperrt|gesperrt.mitgliedschaft@urbown.test|Gabi|Gesperrt
konto-gesperrt|gesperrt.konto@urbown.test|Konrad|Gesperrt
admin-heidelberg|admin.heidelberg@urbown.test|Heidi|Admin
mitglied-heidelberg|mitglied.heidelberg@urbown.test|Hans|Heidelberg"

{
  echo "# Lokale Testkonten (urbown, nur lokaler Stack)"
  echo
  echo "Erzeugt von \`docker/scripts/seed-local.sh\` am $(date '+%d.%m.%Y %H:%M'). Nie einchecken, nie auf einen Server."
  echo "Login: http://app.localhost:3100"
  echo
  echo "| Person | E-Mail | Passwort |"
  echo "|---|---|---|"
} > "$ACCOUNTS"
printf '{' > "$JSON"

echo "Testkonten anlegen (GoTrue-Admin-API, ohne Mail) …"
FIRST=1
printf '%s\n' "$PERSONS" | while IFS='|' read -r CODE EMAIL VORNAME NAME; do
  P=$(pw)
  ID=$(printf %s "$P" | sh "$DIR/scripts/create-test-account.sh" "$EMAIL" "$VORNAME" "$NAME")
  [ -n "$ID" ] || { echo "Konto $EMAIL nicht angelegt." >&2; exit 1; }
  echo "| $CODE | $EMAIL | $P |" >> "$ACCOUNTS"
  [ "$FIRST" = 1 ] || printf ',' >> "$JSON"
  printf '"%s":{"email":"%s","password":"%s","id":"%s"}' "$CODE" "$EMAIL" "$P" "$ID" >> "$JSON"
  FIRST=0
  echo "  $CODE → $ID"
done
printf '}\n' >> "$JSON"

echo "Rollen, Mitgliedschaften und Beiträge …"
sql <<'SQL' >/dev/null
update public.profiles set is_superadmin = true where id = (select id from auth.users where email = 'superadmin@urbown.test');
update public.profiles set status = 'gesperrt' where id = (select id from auth.users where email = 'gesperrt.konto@urbown.test');
update public.profiles set profile_visibility = 'alle', company = 'Demo Immobilien AG' where id = (select id from auth.users where email = 'mitglied.demo@urbown.test');

insert into public.memberships (user_id, network_id, role, badge, status, last_visit_at)
select u.id, n.id, x.role, x.badge, x.status, x.last_visit::timestamptz
from (values
  ('admin.mannheim@urbown.test', 'mannheim', 'admin', 'mitarbeiter_stadt', 'aktiv', null),
  ('admin.mannheim@urbown.test', 'demo', 'member', 'mitarbeiter_stadt', 'aktiv', null),
  ('moderator.mannheim@urbown.test', 'mannheim', 'moderator', 'gewerbe', 'aktiv', null),
  ('mitglied.mannheim@urbown.test', 'mannheim', 'member', 'eigentuemer', 'aktiv', null),
  ('mitglied.demo@urbown.test', 'demo', 'member', 'eigentuemer', 'aktiv', null),
  ('mitglied.beide@urbown.test', 'mannheim', 'member', 'eigentuemer', 'aktiv', '2026-11-20 10:00+00'),
  ('mitglied.beide@urbown.test', 'demo', 'member', 'partner', 'aktiv', '2026-11-28 10:00+00'),
  ('gesperrt.mitgliedschaft@urbown.test', 'mannheim', 'member', 'eigentuemer', 'gesperrt', null),
  ('gesperrt.konto@urbown.test', 'mannheim', 'member', 'eigentuemer', 'aktiv', null),
  ('admin.heidelberg@urbown.test', 'heidelberg', 'admin', 'mitarbeiter_stadt', 'aktiv', null),
  ('mitglied.heidelberg@urbown.test', 'heidelberg', 'member', 'eigentuemer', 'aktiv', null),
  ('mitglied.mannheim@urbown.test', 'gesperrt-test', 'member', 'eigentuemer', 'aktiv', null)
) as x (email, slug, role, badge, status, last_visit)
join auth.users u on u.email = x.email
join public.networks n on n.slug = x.slug;

insert into public.posts (network_id, author_id, text, visibility, moderation)
select n.id, u.id, x.text, x.vis, x.moderation
from (values
  ('mannheim', 'admin.mannheim@urbown.test', 'Ab Montag ist die Baustelle in den Planken für zwei Wochen nur einspurig befahrbar.', 'netz', 'live'),
  ('mannheim', 'mitglied.mannheim@urbown.test', 'Wer hat Erfahrung mit Zwischennutzung im Erdgeschoss?', 'netz', 'live'),
  ('mannheim', 'admin.mannheim@urbown.test', 'Förderprogramm «Lebendige Zentren»: Infoabend am 15. Januar.', 'alle', 'live'),
  ('demo', 'mitglied.demo@urbown.test', 'Ladenfläche mit Eckschaufenster wird im Februar frei.', 'netz', 'live'),
  ('demo', 'mitglied.demo@urbown.test', 'Stammtisch der Eigentümer am Donnerstag im Café Quadrat.', 'alle', 'live')
) as x (slug, email, text, vis, moderation)
join auth.users u on u.email = x.email
join public.networks n on n.slug = x.slug;
SQL

chmod 600 "$ACCOUNTS" "$JSON" 2>/dev/null || true
echo "Fertig. Zugangsdaten (nicht angezeigt): docker/scripts/TEST-ACCOUNTS.md, tests/.test-accounts.json"
