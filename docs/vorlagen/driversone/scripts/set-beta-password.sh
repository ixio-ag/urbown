#!/bin/sh
# Sets the Basic-Auth password for beta.drivers.one (user "beta", CX19 Schritt 22):
# reads it from stdin, stores only the bcrypt hash in /etc/caddy/caddy.env.
# From Marc's PC (PowerShell), password copied from Proton Pass:
#   $OutputEncoding = [Text.UTF8Encoding]::new($false)
#   Get-Clipboard -Raw | tailscale ssh ubuntu@driversone-prod-zurich "sudo sh /mnt/data/driversone/docker/scripts/set-beta-password.sh"
set -eu
[ "$(id -u)" = 0 ] || { echo "Mit sudo starten." >&2; exit 2; }
PW=$(head -n 1 | tr -d '\r\n')
[ "${#PW}" -ge 12 ] || { echo "Passwort zu kurz (mindestens 12 Zeichen). Nichts geändert." >&2; exit 1; }
HASH=$(caddy hash-password --plaintext "$PW")
case "$HASH" in '$2'*) ;; *) echo "Hash fehlgeschlagen. Nichts geändert." >&2; exit 1 ;; esac
umask 027
printf 'BETA_BASIC_AUTH_HASH=%s\n' "$HASH" > /etc/caddy/caddy.env.tmp
chown root:caddy /etc/caddy/caddy.env.tmp; chmod 640 /etc/caddy/caddy.env.tmp
mv /etc/caddy/caddy.env.tmp /etc/caddy/caddy.env
echo "Beta-Passwort gesetzt (${#PW} Zeichen, nur der Hash gespeichert)."
systemctl is-active --quiet caddy && systemctl reload caddy && echo "Caddy neu geladen." || true
