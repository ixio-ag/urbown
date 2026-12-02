#!/bin/sh
# Trägt die Supabase-Werte des LOKALEN Stacks in web/.env.local ein (SUPABASE_URL, SUPABASE_ANON_KEY,
# SUPABASE_PUBLIC_URL). Liest docker/.env, zeigt keine Werte an, lässt alle übrigen Zeilen in web/.env.local stehen.
#   sh docker/scripts/link-web-env.sh
set -eu
DIR="$(cd "$(dirname "$0")/.." && pwd)"
. "$DIR/scripts/local-guard.sh"
WEB_ENV="$DIR/../web/.env.local"
get() { awk -v k="$1" 'index($0, k "=") == 1 { print substr($0, length(k) + 2); exit }' "$DIR/.env"; }
set_kv() { # $1 key, $2 value — ersetzt oder ergänzt, Wert wird nie ausgegeben
  K="$1" V="$2" awk 'BEGIN { k = ENVIRON["K"]; v = ENVIRON["V"]; done = 0 }
    index($0, k "=") == 1 { print k "=" v; done = 1; next } { print }
    END { if (!done) print k "=" v }' "$WEB_ENV" > "$WEB_ENV.tmp" && mv "$WEB_ENV.tmp" "$WEB_ENV"
}
umask 077
[ -f "$WEB_ENV" ] || : > "$WEB_ENV"
PORT=$(get KONG_HTTP_PORT); PORT=${PORT:-8100}
ANON=$(get ANON_KEY)
[ -n "$ANON" ] || { echo "ANON_KEY fehlt in docker/.env." >&2; exit 1; }
set_kv SUPABASE_URL "http://127.0.0.1:$PORT"
set_kv SUPABASE_PUBLIC_URL "http://localhost:$PORT"
set_kv SUPABASE_ANON_KEY "$ANON"
echo "web/.env.local: SUPABASE_URL, SUPABASE_PUBLIC_URL, SUPABASE_ANON_KEY gesetzt (Länge Schlüssel ${#ANON}, Fingerabdruck $(printf %s "$ANON" | sha256sum | cut -c1-12))."
