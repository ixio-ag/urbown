#!/bin/sh
# Legt EIN Konto im LOKALEN Stack über die GoTrue-Admin-API an (bestätigt, ohne Mail) und gibt nur die ID aus.
# Passwort über stdin (nie als Argument, nie angezeigt). Nur lokal: bricht auf Servern ab.
#   printf %s "$PASSWORT" | sh docker/scripts/create-test-account.sh <email> <Vorname> <Name>
set -eu
EMAIL=${1:-}; FIRST=${2:-Test}; LAST=${3:-Konto}
case "$EMAIL" in *@*.*) ;; *) echo "Aufruf: … | sh docker/scripts/create-test-account.sh <email> <Vorname> <Name>" >&2; exit 2 ;; esac
DIR="$(cd "$(dirname "$0")/.." && pwd)"
. "$DIR/scripts/local-guard.sh"
get() { awk -v k="$1" 'index($0, k "=") == 1 { print substr($0, length(k) + 2); exit }' "$DIR/.env"; }
[ -t 0 ] && { echo "Passwort bitte über stdin übergeben." >&2; exit 2; }
PW=$(tr -d '\r\n')
[ ${#PW} -ge 12 ] || { echo "Passwort zu kurz (mindestens 12 Zeichen)." >&2; exit 2; }
case "$PW$EMAIL$FIRST$LAST" in *'"'*|*'\'*) echo "Keine Anführungszeichen oder Backslashes." >&2; exit 2 ;; esac
SRK=$(get SERVICE_ROLE_KEY); PORT=$(get KONG_HTTP_PORT); PORT=${PORT:-8100}
BODY=$(printf '{"email":"%s","password":"%s","email_confirm":true,"user_metadata":{"first_name":"%s","last_name":"%s"}}' "$EMAIL" "$PW" "$FIRST" "$LAST")
unset PW
OUT=$(printf %s "$BODY" | curl -sS -X POST "http://127.0.0.1:$PORT/auth/v1/admin/users" \
  -H "Content-Type: application/json" -H "apikey: $SRK" -H "Authorization: Bearer $SRK" --data-binary @- -w '\n%{http_code}')
unset BODY SRK
CODE=$(printf '%s\n' "$OUT" | tail -1)
[ "$CODE" = 200 ] || { echo "Anlage abgelehnt ($CODE): $(printf '%s\n' "$OUT" | head -1 | cut -c1-200)" >&2; exit 1; }
printf '%s\n' "$OUT" | head -1 | grep -o '"id":"[0-9a-f-]*"' | head -1 | cut -d'"' -f4
