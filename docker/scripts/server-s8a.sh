#!/bin/sh
# UB05 Runbook S8a – Uptime Kuma auf urbown-monitor-geneva (eigener Server, nichts von drivers.one). Als root, vom PC:
#   tailscale ssh ubuntu@urbown-monitor-geneva "sudo sh -s" < docker/scripts/server-s8a.sh
# Wiederholbar. Docker aus dem offiziellen Repository, Kuma mit fester Version (slim: SQLite, ohne eingebautes MariaDB
# und Chromium, passt zu standard.micro mit 512 MB), nur an 127.0.0.1:3001, Daten unter /opt/kuma/data.
# Ins Tailnet per «tailscale serve» (TCP 3001 → 127.0.0.1:3001); öffentlich bleibt alles zu (Security Group ohne Regeln).
# Das Admin-Konto (mit 2FA) legt Marc im Browser an: http://urbown-monitor-geneva:3001
set -eu
KUMA_IMAGE=louislam/uptime-kuma:2.5.13-slim
export DEBIAN_FRONTEND=noninteractive
. /etc/os-release
if ! command -v docker >/dev/null 2>&1; then
  apt-get update -qq
  apt-get install -y -qq ca-certificates curl >/dev/null
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $VERSION_CODENAME stable" > /etc/apt/sources.list.d/docker.list
  apt-get update -qq
  apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-compose-plugin >/dev/null
fi
systemctl enable --now docker >/dev/null 2>&1
mkdir -p /opt/kuma/data
cat > /opt/kuma/compose.yml <<YML
# Uptime Kuma (UB05 S8a), erzeugt von docker/scripts/server-s8a.sh – nicht von Hand ändern
name: kuma
services:
  kuma:
    image: $KUMA_IMAGE
    restart: unless-stopped
    ports:
      - "127.0.0.1:3001:3001"
    volumes:
      - /opt/kuma/data:/app/data
    environment:
      TZ: Europe/Zurich
    mem_limit: 300m
YML
docker compose -f /opt/kuma/compose.yml pull -q
docker compose -f /opt/kuma/compose.yml up -d --remove-orphans
# Warten, bis Kuma antwortet (Erststart legt die SQLite-Datenbank an)
i=0; until curl -fsS -o /dev/null http://127.0.0.1:3001/ 2>/dev/null; do i=$((i + 1)); [ $i -lt 60 ] || { echo "Kuma antwortet nicht"; docker compose -f /opt/kuma/compose.yml logs --tail 20; exit 1; }; sleep 2; done
tailscale serve --bg --tcp 3001 tcp://127.0.0.1:3001 >/dev/null
echo "== Prüfung"
docker info --format 'Docker {{.ServerVersion}} · Log {{.LoggingDriver}}'
docker compose -f /opt/kuma/compose.yml ps --format '{{.Service}} {{.Image}} {{.Status}} {{.Ports}}'
docker image inspect "$KUMA_IMAGE" --format 'Digest {{index .RepoDigests 0}}' | sed 's/@sha256:\(.\{12\}\).*/@sha256:\1…/'
echo "Kuma lokal: $(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:3001/) (302 auf /setup-database oder /dashboard)"
tailscale serve status | sed '/^$/d'
ss -ltnH | awk '{print $4}' | grep -vE '%tailscale0|^100\.|^\[fd7a' | sort -u | tr '\n' ' '; echo
free -m | awk 'NR==2 {print "RAM frei " $7 " MB von " $2 " MB"} NR==3 {print "Swap belegt " $3 " MB"}'
docker stats --no-stream --format 'Kuma Speicher {{.MemUsage}}' | head -1
