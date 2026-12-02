#!/bin/sh
# Health heartbeat to Uptime Kuma (CX19 Schritt 23), every 5 minutes via cron:
#   */5 * * * * root sh /mnt/data/driversone/docker/scripts/health-push.sh >/dev/null 2>&1
# Kuma push monitor "Server Zürich" (heartbeat interval 10 min): "up" only if all
# checks pass, otherwise "down" with the failing checks as message.
# Probelauf ohne Meldung an Kuma: HEALTH_DRY=1 sh health-push.sh
set -u
cd /mnt/data/driversone/docker
get() { awk -v k="$1" 'index($0, k "=") == 1 { print substr($0, length(k) + 2); exit }' .env; }
URL=$(get HEALTH_PUSH_URL)
sql() { docker compose exec -T db psql -U postgres -tAc "$1" 2>/dev/null; }
FAIL=""
[ "$(sql "select count(*) from private.function_calls where status = 'failed' or (status = 'pending' and created_at < now() - interval '30 minutes')")" = 0 ] || FAIL="$FAIL function_calls"
[ "$(sql "select coalesce(max(rate_date) >= current_date - 4, false) from fx_rates")" = t ] || FAIL="$FAIL fx_rates_alt"
# Push protocol (0077): Expo errors in the last 24 h except DeviceNotRegistered
# (token already removed) and receipts left unchecked for over an hour
# (push-receipts not running).
[ "$(sql "select count(*) from push_tickets where created_at > now() - interval '24 hours' and (ticket_status = 'request_failed' or (ticket_status = 'error' and ticket_error <> 'DeviceNotRegistered') or (receipt_status = 'error' and receipt_error <> 'DeviceNotRegistered'))")" = 0 ] || FAIL="$FAIL push_errors"
[ "$(sql "select count(*) from push_tickets where ticket_status = 'ok' and receipt_checked_at is null and created_at < now() - interval '75 minutes'")" = 0 ] || FAIL="$FAIL push_receipts_stale"
# 09.11.2026: /mnt/data lief mit WAL voll (93 GB), weil die Archivierung seit
# 19.10. scheiterte. Darum früher warnen (80 %) und die Ursachen direkt prüfen:
# Archivierung mit Fehler nach dem letzten Erfolg, pg_wal über 4 GB (normal
# ca. 1 GB = max_wal_size), kein Basis-Backup in den letzten 26 Stunden.
for m in / /mnt/data; do
  u=$(df --output=pcent "$m" | tail -1 | tr -dc 0-9); [ "$u" -lt 80 ] || FAIL="$FAIL disk${m}_${u}%"
done
[ "$(sql "select count(*) from pg_stat_archiver where last_failed_time is not null and last_failed_time > coalesce(last_archived_time, 'epoch')")" = 0 ] || FAIL="$FAIL wal_archiv"
wal=$(du -sm volumes/db/data/pg_wal 2>/dev/null | cut -f1); [ "${wal:-0}" -lt 4096 ] || FAIL="$FAIL pg_wal_${wal}MB"
find volumes/backups -mindepth 1 -maxdepth 1 -type d -mmin -1560 2>/dev/null | grep -q . || FAIL="$FAIL basis_backup_alt"
avail=$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo); [ "$avail" -gt 300 ] || FAIL="$FAIL ram_${avail}MB"
# Used swap alone is no shortage: web builds push memory out and Linux keeps
# it there while RAM is free (21.10.2026: 1.1 GB swap, 1.9 GB RAM available,
# alarm for hours). Alarm on low available RAM (above) or almost full swap
# (4 GB swapfile); the swap value is always sent along (Entscheid Marc 21.10.2026).
swap=$(awk '/SwapTotal/ {t=$2} /SwapFree/ {f=$2} END {print int((t-f)/1024)}' /proc/meminfo); [ "$swap" -lt 3072 ] || FAIL="$FAIL swap_${swap}MB"
down=$(docker compose ps --format '{{.Service}} {{.State}}' | awk '$2 != "running"' | wc -l); [ "$down" = 0 ] || FAIL="$FAIL container_${down}"
unhealthy=$(docker ps --filter health=unhealthy -q | wc -l); [ "$unhealthy" = 0 ] || FAIL="$FAIL unhealthy_${unhealthy}"
systemctl is-active --quiet caddy || FAIL="$FAIL caddy"
if [ -z "$FAIL" ]; then S=up; M=ok; else S=down; M=$(echo "$FAIL" | sed 's/^ //; s/ /,/g'); fi
case "$M" in *swap_*) ;; *) M="$M,swap_${swap}MB" ;; esac
echo "$S $M"
[ -n "${HEALTH_DRY:-}" ] || [ -z "$URL" ] || curl -fsS -m 10 "${URL%%\?*}?status=$S&msg=$M&ping=" >/dev/null 2>&1 || true
