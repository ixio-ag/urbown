#!/bin/sh
# UB05 Runbook S2 – Docker und Caddy aus den offiziellen Repositories auf urbown-prod. Als root, vom PC:
#   tailscale ssh ubuntu@urbown-prod "sudo sh -s" < docker/scripts/server-s2.sh
# Wiederholbar. Caddy bleibt bis S6 bei der Paket-Konfiguration; der Symlink auf docker/Caddyfile.prod folgt in S6,
# weil der Code erst in S3 auf den Server kommt (ein Symlink ins Leere liesse Caddy nicht starten).
set -eu
export DEBIAN_FRONTEND=noninteractive
. /etc/os-release
apt-get update -qq
apt-get install -y -qq ca-certificates curl gnupg debian-keyring debian-archive-keyring apt-transport-https >/dev/null
install -m 0755 -d /etc/apt/keyrings
# Docker: https://docs.docker.com/engine/install/ubuntu/
[ -s /etc/apt/keyrings/docker.asc ] || curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $VERSION_CODENAME stable" > /etc/apt/sources.list.d/docker.list
# Caddy: https://caddyserver.com/docs/install#debian-ubuntu-raspbian
[ -s /usr/share/keyrings/caddy-stable-archive-keyring.gpg ] || curl -fsSL https://dl.cloudsmith.io/public/caddy/stable/gpg.key | gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
curl -fsSL https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt > /etc/apt/sources.list.d/caddy-stable.list
chmod o+r /usr/share/keyrings/caddy-stable-archive-keyring.gpg /etc/apt/sources.list.d/caddy-stable.list
apt-get update -qq
apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin caddy >/dev/null
usermod -aG docker ubuntu
systemctl enable --now docker >/dev/null 2>&1
# Caddy liest den Basic-Auth-Hash (S6) aus /etc/caddy/caddy.env; Datei leer anlegen, 640 root:caddy
[ -f /etc/caddy/caddy.env ] || install -m 640 -o root -g caddy /dev/null /etc/caddy/caddy.env
mkdir -p /etc/systemd/system/caddy.service.d
printf '[Service]\nEnvironmentFile=/etc/caddy/caddy.env\n' > /etc/systemd/system/caddy.service.d/urbown-env.conf
systemctl daemon-reload; systemctl restart caddy
echo "== Prüfung"
docker info --format 'Docker {{.ServerVersion}} · Log {{.LoggingDriver}} · Storage {{.Driver}} · Root {{.DockerRootDir}}'
docker info --format '{{json .}}' | grep -o '"max-size":"[^"]*","max-file":"[^"]*"' || cat /etc/docker/daemon.json
docker compose version
caddy version
echo "caddy $(systemctl is-active caddy) / $(systemctl is-enabled caddy)"
systemctl show caddy -p EnvironmentFiles | sed 's/ (ignore_errors=no)//'
stat -c '%n %a %U:%G' /etc/caddy/caddy.env
ss -ltnH | awk '{print $4}' | sort -u | tr '\n' ' '; echo
