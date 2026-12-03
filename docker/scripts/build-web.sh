#!/bin/sh
# Web-Container auf urbown-prod bauen und (neu) starten (UB05 S6, Muster drivers.one build-web.sh).
# Auf dem Server im Ordner docker/:  sh scripts/build-web.sh
# - Öffentliche Werte (NEXT_PUBLIC_*) kommen aus ../web/.env.production als Build-Argumente; bricht ab, wenn einer
#   leer ist oder wie ein geheimer Schlüssel aussieht (er landet sonst im öffentlichen JavaScript).
# - Image ohne .env (Prüfung im Dockerfile und hier nochmals), Container nur an 127.0.0.1:3000.
set -eu
WEB_ENV=../web/.env.production
[ -f compose.prod.yml ] && [ -f "$WEB_ENV" ] || { echo "Im Ordner docker/ starten; $WEB_ENV fehlt sonst (prod-env-init.sh)." >&2; exit 2; }
BAD=$(awk -F= '/^NEXT_PUBLIC_/ && $2 ~ /^(sk_|rk_|whsec_|re_|sk-ant-|v1,whsec_)/ {print $1}' "$WEB_ENV")
[ -z "$BAD" ] || { echo "Abgebrochen, geheimer Schlüssel in öffentlicher Variable: $BAD" >&2; exit 1; }
EMPTY=$(awk -F= '/^NEXT_PUBLIC_/ && $2 == "" {print $1}' "$WEB_ENV")
[ -z "$EMPTY" ] || { echo "Abgebrochen, leer: $EMPTY" >&2; exit 1; }
# Nur die NEXT_PUBLIC_*-Zeilen in die Umgebung von docker compose (Build-Argumente), nichts anzeigen
PUBLIC=$(mktemp)
grep -E '^NEXT_PUBLIC_[A-Z0-9_]+=' "$WEB_ENV" > "$PUBLIC"
while IFS= read -r line; do export "$line"; done < "$PUBLIC"
rm -f "$PUBLIC"

# Small (2 GB RAM): Build nur mit Swap (cloud-init 4 GB) und genug freiem Speicher, sonst droht ein OOM-Kill
SWAP_TOTAL=$(awk '/SwapTotal/ {print int($2/1024)}' /proc/meminfo)
FREE=$(awk '/MemAvailable/ {a=$2} /SwapFree/ {s=$2} END {print int((a+s)/1024)}' /proc/meminfo)
[ "$SWAP_TOTAL" -ge 3500 ] || { echo "Abgebrochen: Swap $SWAP_TOTAL MB (erwartet 4 GB aus cloud-init)." >&2; exit 1; }
[ "$FREE" -ge 2048 ] || { echo "Abgebrochen: RAM + freier Swap nur $FREE MB (mindestens 2 GB für den Build)." >&2; exit 1; }
echo "Speicher vor dem Build: RAM + freier Swap $FREE MB, Swap $SWAP_TOTAL MB"

LOG=$(mktemp /tmp/urbown-web-build.XXXXXX)
START=$(date +%s)
if docker compose -f compose.prod.yml build web >"$LOG" 2>&1; then
  echo "Build ok in $(( $(date +%s) - START )) s"
else
  echo "Build FEHLGESCHLAGEN, letzte Zeilen ($LOG):" >&2; tail -20 "$LOG" >&2; exit 1
fi
ENVCOUNT=$(docker run --rm --entrypoint sh urbown-web:latest -c 'find /app -name ".env*" ! -name "*.example" | wc -l')
[ "$ENVCOUNT" = 0 ] || { echo "Abgebrochen: $ENVCOUNT .env-Datei(en) im Image." >&2; exit 1; }
docker compose -f compose.prod.yml up -d web >/dev/null 2>&1
i=0; until [ "$(docker inspect -f '{{.State.Health.Status}}' urbown-web 2>/dev/null)" = healthy ]; do
  i=$((i+1)); [ $i -lt 30 ] || { echo "web nicht healthy nach 5 min" >&2; docker logs --tail 20 urbown-web >&2; exit 1; }; sleep 10; done
echo "web healthy; 0 .env im Image; Image $(docker image inspect urbown-web:latest -f '{{.Created}}' | cut -c1-19); Port $(docker port urbown-web 3000)"
