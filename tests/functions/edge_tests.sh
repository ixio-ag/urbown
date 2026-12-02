#!/bin/sh
# Tests der Edge Functions create-network und clone-network gegen den LOKALEN Stack (UB05 Teil E5).
# Liest Schlüssel aus docker/.env und Testkonten aus tests/.test-accounts.json, zeigt keine Werte an.
# Angelegte Netzwerke heissen e2e-…; das Skript räumt sie am Anfang und am Ende ab.
#   sh tests/functions/edge_tests.sh
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
DIR="$HERE/../../docker"
. "$DIR/scripts/local-guard.sh"
COMPOSE="$DIR/compose.yml"
if (cd "$DIR" && pwd -W) >/dev/null 2>&1; then COMPOSE="$(cd "$DIR" && pwd -W)/compose.yml"; fi
get() { awk -v k="$1" 'index($0, k "=") == 1 { print substr($0, length(k) + 2); exit }' "$DIR/.env"; }
ANON=$(get ANON_KEY); PORT=$(get KONG_HTTP_PORT); PORT=${PORT:-8100}
API="http://127.0.0.1:$PORT"
ACC="$HERE/../.test-accounts.json"
sql() { MSYS_NO_PATHCONV=1 docker compose -f "$COMPOSE" exec -T db psql -U supabase_admin -d postgres -qtAc "$1"; }
field() { node -e 'const a=JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"));process.stdout.write(a[process.argv[2]][process.argv[3]])' "$ACC" "$1" "$2"; }

token() { # Zugriffstoken einer Person (Passwort-Anmeldung bei GoTrue)
  BODY=$(printf '{"email":"%s","password":"%s"}' "$(field "$1" email)" "$(field "$1" password)")
  printf %s "$BODY" | curl -sS -X POST "$API/auth/v1/token?grant_type=password" -H "apikey: $ANON" -H "Content-Type: application/json" --data-binary @- \
    | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>process.stdout.write(JSON.parse(s).access_token||""))'
}
call() { # $1 Funktion, $2 Token (leer = ohne), $3 JSON → «Status Antwort»
  if [ -n "$2" ]; then AUTH="Authorization: Bearer $2"; else AUTH="X-Ohne: Anmeldung"; fi
  curl -sS -X POST "$API/functions/v1/$1" -H "apikey: $ANON" -H "$AUTH" -H "Content-Type: application/json" -d "$3" -w '\n%{http_code}' \
    | awk 'NR==1{b=$0} NR==2{print $0 " " b}'
}
PASS=0; FAIL=0
check() { # $1 Beschreibung, $2 erwartet (Anfang), $3 ist
  case "$3" in "$2"*) PASS=$((PASS+1)); echo "PASS · $1 · $3" | cut -c1-200 ;; *) FAIL=$((FAIL+1)); echo "FAIL · $1 · erwartet: $2 · ist: $3" | cut -c1-260 ;; esac
}

sql "delete from public.networks where slug like 'e2e-%'; delete from auth.users where email like 'e2e-%@urbown.test';" >/dev/null
mails() { curl -s http://127.0.0.1:8125/api/v1/messages?limit=1 | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>process.stdout.write(String(JSON.parse(s).total)))'; }
MAILS_BEFORE=$(mails)
SA=$(token superadmin); MEMBER=$(token mitglied-mannheim); ADMIN=$(token admin-mannheim)
[ -n "$SA" ] && [ -n "$MEMBER" ] || { echo "Anmeldung der Testkonten fehlgeschlagen (seed-local.sh gelaufen?)" >&2; exit 1; }

NEW='{"name":"Teststadt","slug":"e2e-teststadt","country":"DE","contract":"pilot","adminEmail":"e2e-admin@urbown.test","pilot":true}'
check "ohne Anmeldung → 401" "401" "$(call create-network "" "$NEW")"
check "Mitglied → 403" "403" "$(call create-network "$MEMBER" "$NEW")"
check "Admin eines Netzwerks → 403" "403" "$(call create-network "$ADMIN" "$NEW")"
check "Kürzel reserviert" '409 {"error":"Dieses Kürzel ist reserviert.","field":"slug"}' "$(call create-network "$SA" '{"name":"X","slug":"admin","country":"DE","contract":"pilot","adminEmail":"e2e-x@urbown.test"}')"
check "Kürzel vergeben" '409 {"error":"Dieses Kürzel ist schon vergeben.","field":"slug"}' "$(call create-network "$SA" '{"name":"X","slug":"mannheim","country":"DE","contract":"pilot","adminEmail":"e2e-x@urbown.test"}')"
check "Kürzel ungültig" '400 {"error":"Kürzel: 3–40 Zeichen' "$(call create-network "$SA" '{"name":"X","slug":"ab--c","country":"DE","contract":"pilot","adminEmail":"e2e-x@urbown.test"}')"
check "Vertrag demo nur über Klonen" '400' "$(call create-network "$SA" '{"name":"X","slug":"e2e-x","country":"DE","contract":"demo","adminEmail":"e2e-x@urbown.test"}')"
check "Superadmin legt an → 201" "201" "$(call create-network "$SA" "$NEW")"
check "Netzwerk in Vorbereitung, Pilot-Ende +6 Monate, angelegt von Superadmin" "in_vorbereitung|true|true" \
  "$(sql "select status || '|' || (pilot_ends_at = (current_date + interval '6 months')::date) || '|' || (created_by = (select id from auth.users where email = 'superadmin@urbown.test')) from networks where slug = 'e2e-teststadt'")"
check "Kategorien aus der Vorlage (15)" "15" "$(sql "select count(*) from categories c join networks n on n.id = c.network_id where n.slug = 'e2e-teststadt'")"
check "Admin-Konto neu, erster Login ausstehend, Rolle admin, Badge Mitarbeiter Stadt" "true|admin|mitarbeiter_stadt" \
  "$(sql "select p.first_login_pending || '|' || m.role || '|' || m.badge from memberships m join profiles p on p.id = m.user_id join networks n on n.id = m.network_id where n.slug = 'e2e-teststadt'")"
# GoTrue legt intern einen zufälligen Hash an; ein Passwort kennt niemand – Anmeldung per Passwort scheitert
nopw() { printf '{"email":"e2e-admin@urbown.test","password":"%s"}' "$1" | curl -s -o /dev/null -w '%{http_code}' -X POST "$API/auth/v1/token?grant_type=password" -H "apikey: $ANON" -H "Content-Type: application/json" --data-binary @-; }
check "Konto ohne bekanntes Passwort (leer → 400)" "400" "$(nopw '')"
check "Konto ohne bekanntes Passwort (geraten → 400)" "400" "$(nopw 'Passwort1234')"
check "Audit-Log-Eintrag netzwerk_angelegt" "1" \
  "$(sql "select count(*) from private.audit_log a join networks n on n.id = a.network_id where n.slug = 'e2e-teststadt' and a.action = 'netzwerk_angelegt'")"
check "bestehende E-Mail → Mitgliedschaft für vorhandenes Konto, kein neues Konto" "201" \
  "$(call create-network "$SA" '{"name":"Zweitstadt","slug":"e2e-zweitstadt","country":"CH","contract":"lizenz","adminEmail":"mitglied.demo@urbown.test"}')"
check "  … Währung CHF aus Land, kein Pilot-Ende, first_login_pending bleibt false" "CHF||f" \
  "$(sql "select n.currency || '|' || coalesce(n.pilot_ends_at::text, '') || '|' || p.first_login_pending from networks n join memberships m on m.network_id = n.id join profiles p on p.id = m.user_id where n.slug = 'e2e-zweitstadt'")"

CLONE=$(printf '{"sourceId":"%s","name":"Demo-Klon","slug":"e2e-klon","contract":"demo","withBranding":true}' "$(sql "select id from networks where slug = 'mannheim'")")
check "Klonen als Mitglied → 403" "403" "$(call clone-network "$MEMBER" "$CLONE")"
check "Klonen als Superadmin → 201" "201" "$(call clone-network "$SA" "$CLONE")"
check "Klon ohne Personendaten (Mitglieder|Posts = 0|0), Kategorien 15, cloned_from Mannheim, Demo" "0|0|15|true|true" \
  "$(sql "select (select count(*) from memberships m where m.network_id = n.id) || '|' || (select count(*) from posts p where p.network_id = n.id) || '|' || (select count(*) from categories c where c.network_id = n.id) || '|' || (n.cloned_from = (select id from networks where slug = 'mannheim')) || '|' || n.is_demo from networks n where n.slug = 'e2e-klon'")"
check "Klon übernimmt Organisation und Website" "Stadt Mannheim, Wirtschaftsförderung|https://www.mannheim.de" \
  "$(sql "select org_name || '|' || website_url from networks where slug = 'e2e-klon'")"

check "keine Mail verschickt (Mailpit: Anzahl vorher = nachher)" "$MAILS_BEFORE|" "$(mails)|"
# aufräumen (lokal): Testnetzwerke und das neu angelegte Admin-Konto
sql "delete from public.networks where slug like 'e2e-%'; delete from auth.users where email like 'e2e-%@urbown.test';" >/dev/null
echo "Summe: $PASS PASS / $FAIL FAIL"
[ "$FAIL" = 0 ]
