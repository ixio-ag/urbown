#!/bin/sh
# Lebenszeichen an Uptime Kuma auf urbown-monitor-geneva (eigener Server, über das Tailnet, Port 3001), alle 5 Minuten
# per Cron (UB05 S8b, Muster drivers.one):
#   */5 * * * * root sh /mnt/data/urbown/docker/scripts/health-push.sh >/dev/null 2>&1
# Kuma-Push-Monitor «urbown Server»: «up» nur, wenn alle Prüfungen bestehen, sonst «down» mit den Gründen.
# Prüfungen: Platte / und /mnt/data unter 80 %, freier RAM über 200 MB (standard.small, 2 GB; ab Medium
# HEALTH_RAM_MIN_MB=300), Swap unter 3 GB von 4 GB (Wert in jeder Meldung),
# alle Container laufen und sind nicht unhealthy, Caddy aktiv. Ab UB06 kommen Datenbank, WAL und Backups dazu.
# Probelauf ohne Meldung an Kuma: HEALTH_DRY=1 sh health-push.sh
set -u
cd /mnt/data/urbown/docker || exit 1
get() { awk -v k="$1" 'index($0, k "=") == 1 { print substr($0, length(k) + 2); exit }' .env; }
URL=$(get HEALTH_PUSH_URL)
FAIL=""
for m in / /mnt/data; do
  u=$(df --output=pcent "$m" | tail -1 | tr -dc 0-9); [ "$u" -lt 80 ] || FAIL="$FAIL disk${m}_${u}%"
done
avail=$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo); [ "$avail" -gt "${HEALTH_RAM_MIN_MB:-200}" ] || FAIL="$FAIL ram_${avail}MB"
# Belegter Swap allein ist kein Mangel (Builds schieben Speicher aus): Alarm erst ab 3 GB (Lehre drivers.one 21.10.)
swap=$(awk '/SwapTotal/ {t=$2} /SwapFree/ {f=$2} END {print int((t-f)/1024)}' /proc/meminfo); [ "$swap" -lt 3072 ] || FAIL="$FAIL swap_${swap}MB"
# docker ps mit dem Compose-Label statt «docker compose ps»: Compose müsste sonst compose.prod.yml auflösen und
# bräche ohne die NEXT_PUBLIC_*-Build-Werte ab (die setzt nur build-web.sh) → fälschlich «keine_container» (S8b)
P="label=com.docker.compose.project=urbown"
down=$(docker ps --all --filter "$P" --format '{{.State}}' | grep -vc '^running$'); [ "$down" = 0 ] || FAIL="$FAIL container_${down}"
running=$(docker ps --filter "$P" -q | wc -l); [ "$running" -gt 0 ] || FAIL="$FAIL keine_container"
unhealthy=$(docker ps --filter "$P" --filter health=unhealthy -q | wc -l); [ "$unhealthy" = 0 ] || FAIL="$FAIL unhealthy_${unhealthy}"
systemctl is-active --quiet caddy || FAIL="$FAIL caddy"
if [ -z "$FAIL" ]; then S=up; M=ok; else S=down; M=$(echo "$FAIL" | sed 's/^ //; s/ /,/g'); fi
case "$M" in *swap_*) ;; *) M="$M,swap_${swap}MB" ;; esac
echo "$S $M"
# Die Push-URL enthält ein Token: nie ausgeben; Kuma hängt beim Kopieren eine Abfrage an, die hier ersetzt wird
[ -n "${HEALTH_DRY:-}" ] || [ -z "$URL" ] || curl -fsS -m 10 "${URL%%\?*}?status=$S&msg=$M&ping=" >/dev/null 2>&1 || true
