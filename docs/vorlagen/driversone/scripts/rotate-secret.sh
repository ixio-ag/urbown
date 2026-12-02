#!/bin/sh
# Rotates one project secret on the server (docs/schluesselwechsel.md).
#
#   sh scripts/rotate-secret.sh NAME [--show] [--no-restart]
#
# Run from the docker/ folder. Generated secrets are never printed unless
# --show is given; --show writes the new value to the terminal (/dev/tty) only,
# for Proton Pass or a provider console. Secrets from a provider (Stripe,
# Resend, ...) are read without echo. Before any change .env is copied to
# .env.bak-<time> (mode 600); delete it once everything is checked.
#
# Supported:
#   generated here: INTERNAL_FUNCTIONS_SECRET, AUTH_EMAIL_HOOK_SECRET,
#                   REVENUECAT_WEBHOOK_SECRET, DASHBOARD_PASSWORD
#   from a provider: STRIPE_SECRET_KEY, STRIPE_WEBHOOK_SECRET, RESEND_API_KEY,
#                   ANTHROPIC_API_KEY, TURNSTILE_SECRET_KEY,
#                   VINCARIO_API_KEY, VINCARIO_API_SECRET
# Supabase core keys (JWT_SECRET, ANON_KEY, ...) and POSTGRES_PASSWORD: use
# docker/utils/ (see docs/schluesselwechsel.md), not this script.
#
# Environment: ENV_FILE (default ./.env), WEB_ENV (default
# ../web/.env.production; the Next.js server needs INTERNAL_FUNCTIONS_SECRET),
# API (default http://localhost:${KONG_HTTP_PORT:-8000}).
set -eu

NAME="${1:-}"
SHOW=0
RESTART=1
shift || true
for arg in "$@"; do
  case "$arg" in
    --show) SHOW=1 ;;
    --no-restart) RESTART=0 ;;
    *) echo "Unbekannte Option: $arg" >&2; exit 2 ;;
  esac
done

ENV_FILE="${ENV_FILE:-./.env}"
WEB_ENV="${WEB_ENV:-../web/.env.production}"
[ -f "$ENV_FILE" ] || { echo "Keine $ENV_FILE gefunden (im Ordner docker/ starten)." >&2; exit 2; }

get() { # value of $1 in file $2 (quotes stripped); never printed by callers
  awk -v k="$1" 'index($0, k "=") == 1 { v = substr($0, length(k) + 2); gsub(/^"|"$/, "", v); print v; exit }' "$2"
}
put() { # set $1 to $VALUE in file $2, keeping every other line as it is
  [ -f "$2" ] || { echo "Datei fehlt: $2" >&2; exit 3; }
  grep -q "^$1=" "$2" || { echo "$1 steht nicht in $2." >&2; exit 3; }
  tmp="$2.tmp.$$"
  K="$1" awk 'BEGIN { k = ENVIRON["K"]; v = ENVIRON["VALUE"] }
    index($0, k "=") == 1 { print k "=" v; next } { print }' "$2" > "$tmp"
  chmod --reference="$2" "$tmp" 2>/dev/null || chmod 600 "$tmp"
  mv "$tmp" "$2"
}
fp() { # short fingerprint to compare values without showing them
  printf %s "$1" | sha256sum | cut -c1-12
}
rand_hex() { openssl rand -hex 32; }
rand_alnum() { openssl rand -base64 48 | tr -dc 'A-Za-z0-9' | cut -c1-32; }
db_sql() { docker compose exec -T db psql -U postgres -v ON_ERROR_STOP=1 -qAt -c "$1"; }
recreate() {
  if [ "$RESTART" = 1 ]; then
    echo "Container neu erstellen (liest .env neu): $*"
    docker compose up -d --force-recreate --no-deps "$@" >/dev/null
  else
    echo "Kein Neustart (--no-restart). Danach nötig: docker compose up -d --force-recreate --no-deps $*"
  fi
}
API="${API:-http://localhost:$(get KONG_HTTP_PORT "$ENV_FILE" | grep . || echo 8000)}"
status_of() { # HTTP status of a POST with header $2 to function $1
  curl -s -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -H "$2" -d '{}' "$API/functions/v1/$1"
}
wait_functions() {
  [ "$RESTART" = 1 ] || return 0
  i=0
  while [ $i -lt 30 ]; do
    [ "$(curl -s -o /dev/null -w '%{http_code}' "$API/functions/v1/hello")" != 000 ] && return 0
    i=$((i + 1)); sleep 2
  done
}
# After a recreate the database (pg_net) keeps the old container address in
# its DNS cache for up to ~60 s; auth mails and cron jobs fail meanwhile.
# Wait until a call from the database reaches the functions again.
wait_pgnet() {
  [ "$RESTART" = 1 ] || return 0
  i=0
  while [ $i -lt 12 ]; do
    id=$(db_sql "select net.http_get('http://functions:9000/hello')")
    sleep 5
    [ -n "$(db_sql "select status_code from net._http_response where id = $id and status_code is not null")" ] && { echo "OK      Datenbank erreicht die Functions wieder (nach $(( (i + 1) * 5 )) s)"; return 0; }
    i=$((i + 1))
  done
  echo "FEHLER  Datenbank erreicht die Functions nach 60 s nicht (pg_net)"; FAILED=1
}
check() { # $1 label, $2 ok(0/1)
  if [ "$2" = 1 ]; then echo "OK      $1"; else echo "FEHLER  $1"; FAILED=1; fi
}

case "$NAME" in
  INTERNAL_FUNCTIONS_SECRET) VALUE=$(rand_hex); KIND=generated ;;
  AUTH_EMAIL_HOOK_SECRET) VALUE="v1,whsec_$(openssl rand -base64 32)"; KIND=generated ;;
  REVENUECAT_WEBHOOK_SECRET) VALUE=$(rand_hex); KIND=generated ;;
  DASHBOARD_PASSWORD) VALUE=$(rand_alnum); KIND=generated ;;
  STRIPE_SECRET_KEY|STRIPE_WEBHOOK_SECRET|RESEND_API_KEY|ANTHROPIC_API_KEY|TURNSTILE_SECRET_KEY|VINCARIO_API_KEY|VINCARIO_API_SECRET)
    KIND=provider
    printf 'Neuen Wert für %s einfügen (wird nicht angezeigt): ' "$NAME" >&2
    if [ -t 0 ]; then stty -echo; IFS= read -r VALUE; stty echo; echo >&2; else IFS= read -r VALUE; fi
    [ -n "$VALUE" ] || { echo "Leer, abgebrochen." >&2; exit 2; }
    ;;
  ""|-h|--help) sed -n '2,25p' "$0"; exit 0 ;;
  *) echo "Nicht unterstützt: $NAME (siehe docs/schluesselwechsel.md)." >&2; exit 2 ;;
esac
export VALUE

grep -q "^$NAME=" "$ENV_FILE" || { echo "$NAME steht nicht in $ENV_FILE." >&2; exit 2; }
# docker compose expands $ in .env values; a key containing $ would arrive changed.
case "$VALUE" in *'$'*|*' '*|*'"'*) echo "Wert enthält \$, Leerzeichen oder Anführungszeichen, abgebrochen." >&2; exit 2 ;; esac
OLD=$(get "$NAME" "$ENV_FILE")
[ "$VALUE" != "$OLD" ] || { echo "Neuer Wert ist gleich dem alten, abgebrochen." >&2; exit 2; }
BACKUP="$ENV_FILE.bak-$(date +%Y%m%d-%H%M%S)"
cp "$ENV_FILE" "$BACKUP"; chmod 600 "$BACKUP"
echo "Sicherung: $BACKUP (enthält den alten Wert, nach der Prüfung löschen)"
put "$NAME" "$ENV_FILE"
echo "$NAME in $ENV_FILE ersetzt (alt $(fp "$OLD"), neu $(fp "$VALUE"))."
FAILED=0

case "$NAME" in
  INTERNAL_FUNCTIONS_SECRET)
    if [ -f "$WEB_ENV" ]; then
      cp "$WEB_ENV" "$WEB_ENV.bak-$(date +%Y%m%d-%H%M%S)"; chmod 600 "$WEB_ENV".bak-*
      put "$NAME" "$WEB_ENV"; echo "$NAME in $WEB_ENV ersetzt."
    else
      echo "WARNUNG: $WEB_ENV fehlt. Den Wert dort von Hand setzen (WEB_ENV=… angeben)." >&2; FAILED=1
    fi
    db_sql "update private.hook_secrets set value = '$(printf %s "$VALUE" | sed "s/'/''/g")' where name = 'internal_functions_secret'"
    recreate functions
    wait_functions
    wait_pgnet
    check "Datenbank (private.hook_secrets) = .env" "$([ "$(db_sql "select value from private.hook_secrets where name='internal_functions_secret'" | sha256sum)" = "$(printf '%s\n' "$VALUE" | sha256sum)" ] && echo 1 || echo 0)"
    [ -f "$WEB_ENV" ] && check "Web-Env = .env" "$([ "$(get "$NAME" "$WEB_ENV")" = "$VALUE" ] && echo 1 || echo 0)"
    if [ "$RESTART" = 1 ]; then
      check "neues Secret wird angenommen (send-trigger-email ≠ 401)" "$([ "$(status_of send-trigger-email "x-internal-secret: $VALUE")" != 401 ] && echo 1 || echo 0)"
      check "altes Secret wird abgelehnt (401)" "$([ "$(status_of send-trigger-email "x-internal-secret: $OLD")" = 401 ] && echo 1 || echo 0)"
    fi
    echo "Next.js-Server neu starten (kein Neubau nötig, die Variable ist nicht NEXT_PUBLIC_)."
    ;;
  AUTH_EMAIL_HOOK_SECRET)
    RAW=${VALUE#v1,}
    db_sql "update private.hook_secrets set value = '$RAW' where name = 'auth_email_hook_secret'"
    recreate auth functions
    wait_functions
    wait_pgnet
    check "Datenbank (private.hook_secrets) = .env ohne 'v1,'" "$([ "$(db_sql "select value from private.hook_secrets where name='auth_email_hook_secret'")" = "$RAW" ] && echo 1 || echo 0)"
    if [ "$RESTART" = 1 ]; then
      check "auth-email-hook lehnt das alte Secret ab (401)" "$([ "$(status_of auth-email-hook "x-hook-secret: ${OLD#v1,}")" = 401 ] && echo 1 || echo 0)"
      check "auth-email-hook nimmt das neue an (≠ 401)" "$([ "$(status_of auth-email-hook "x-hook-secret: $RAW")" != 401 ] && echo 1 || echo 0)"
    fi
    echo "Echte Prüfung: „Passwort vergessen“ auslösen, die Mail muss ankommen."
    ;;
  REVENUECAT_WEBHOOK_SECRET)
    recreate functions
    wait_functions
    wait_pgnet
    if [ "$RESTART" = 1 ]; then
      check "revenuecat-webhook nimmt das neue an (≠ 401)" "$([ "$(status_of revenuecat-webhook "Authorization: Bearer $VALUE")" != 401 ] && echo 1 || echo 0)"
      check "altes wird abgelehnt (401)" "$([ "$(status_of revenuecat-webhook "Authorization: Bearer $OLD")" = 401 ] && echo 1 || echo 0)"
    fi
    echo "JETZT in RevenueCat → Integrations → Webhooks den Authorization-Header auf 'Bearer <neuer Wert>' setzen"
    echo "und „Send test event“ (bis dahin schlagen Webhooks fehl, RevenueCat wiederholt sie)."
    ;;
  DASHBOARD_PASSWORD)
    recreate kong studio
    echo "Studio-Login (Basic Auth über Kong) mit dem neuen Passwort testen."
    ;;
  *)
    recreate functions
    wait_functions
    wait_pgnet
    echo "Function, die $NAME nutzt, einmal echt auslösen (siehe docs/schluesselwechsel.md)."
    ;;
esac

if [ "$SHOW" = 1 ] && [ "$KIND" = generated ]; then
  { echo; echo "Neuer Wert von $NAME (nur hier sichtbar, in Proton Pass ablegen):"; printf '%s\n\n' "$VALUE"; } > /dev/tty
elif [ "$KIND" = generated ]; then
  echo "Neuer Wert nicht angezeigt. Für Proton Pass im eigenen Terminal: grep '^$NAME=' $ENV_FILE"
fi
[ "$FAILED" = 0 ] && echo "Fertig. Alte Sicherung nach der Prüfung löschen: rm $BACKUP" || { echo "Mindestens eine Prüfung fehlgeschlagen. Rückweg: cp $BACKUP $ENV_FILE, bei INTERNAL_FUNCTIONS_SECRET/AUTH_EMAIL_HOOK_SECRET das Skript erneut laufen lassen (setzt Datenbank und Web neu), Container neu erstellen." >&2; exit 1; }
