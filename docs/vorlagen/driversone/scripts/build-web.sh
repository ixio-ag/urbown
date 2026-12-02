#!/bin/sh
# Builds and (re)starts the web container on the production server (CX19
# Schritt 15). Run in docker/:  sh scripts/build-web.sh
# - Refuses to build if a NEXT_PUBLIC_* value looks like a secret key: these
#   values are inlined into the public JavaScript (found 19.10.2026: sk_test_
#   in NEXT_PUBLIC_STRIPE_PUBLISHABLE_KEY, caught before any build; the variable
#   was later removed, the website never used it).
# - Stops Studio during the build (Medium: build peak ~1.1 GB, Anhang A).
set -eu
WEB_ENV=../web/.env.production
[ -f docker-compose.prod.yml ] && [ -f "$WEB_ENV" ] || { echo "Im Ordner docker/ starten, $WEB_ENV fehlt sonst." >&2; exit 2; }
BAD=$(awk -F= '/^NEXT_PUBLIC_/ && $2 ~ /^(sk_|rk_|whsec_|re_|sk-ant-|v1,whsec_)/ {print $1}' "$WEB_ENV")
[ -z "$BAD" ] || { echo "Abgebrochen, geheimer Schlüssel in öffentlicher Variable: $BAD" >&2; exit 1; }
EMPTY=$(awk -F= '/^NEXT_PUBLIC_/ && $2 == "" {print $1}' "$WEB_ENV")
[ -z "$EMPTY" ] || { echo "Abgebrochen, leer: $EMPTY" >&2; exit 1; }
docker compose stop studio >/dev/null 2>&1 || true
# Fresh log per run: a stale /tmp/web-build.log of another user (run once with
# sudo, 19.10.2026) made the redirect fail and its old lines look like a build.
LOG=$(mktemp /tmp/web-build.XXXXXX)
START=$(date +%s)
if docker compose build web >"$LOG" 2>&1; then
  echo "Build ok in $(( $(date +%s) - START )) s"
else
  echo "Build FEHLGESCHLAGEN, letzte Zeilen ($LOG):" >&2; tail -20 "$LOG" >&2
  docker compose start studio >/dev/null 2>&1 || true; exit 1
fi
docker compose up -d web >/dev/null 2>&1
docker compose start studio >/dev/null 2>&1 || true
i=0; until [ "$(docker inspect -f '{{.State.Health.Status}}' driversone-web 2>/dev/null)" = healthy ]; do
  i=$((i+1)); [ $i -lt 30 ] || { echo "web nicht healthy nach 5 min" >&2; docker logs --tail 20 driversone-web >&2; exit 1; }; sleep 10; done
echo "web healthy; Image: $(docker image inspect driversone-web:latest -f '{{.Created}}' | cut -c1-19)"
