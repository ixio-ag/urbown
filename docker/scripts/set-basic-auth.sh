#!/bin/sh
# Basic-Auth-Passwort für staging.urbown.com setzen (Benutzer «urbown», UB05 S6): liest es aus stdin und speichert
# nur den bcrypt-Hash als STAGING_BASIC_AUTH_HASH in /etc/caddy/caddy.env (640 root:caddy). Andere Zeilen bleiben.
# Von Marcs PC (PowerShell), Passwort aus Proton Pass in der Zwischenablage:
#   $OutputEncoding = [Text.UTF8Encoding]::new($false)
#   Get-Clipboard -Raw | tailscale ssh ubuntu@urbown-prod "sudo sh /mnt/data/urbown/docker/scripts/set-basic-auth.sh"
set -eu
[ "$(id -u)" = 0 ] || { echo "Mit sudo starten." >&2; exit 2; }
ENV=/etc/caddy/caddy.env
PW=$(head -n 1 | tr -d '\r\n')
[ "${#PW}" -ge 20 ] || { echo "Passwort zu kurz (mindestens 20 Zeichen). Nichts geändert." >&2; exit 1; }
HASH=$(caddy hash-password --plaintext "$PW")
LEN=${#PW}
unset PW
case "$HASH" in '$2'*) ;; *) echo "Hash fehlgeschlagen. Nichts geändert." >&2; exit 1 ;; esac
umask 027
touch "$ENV"
K=STAGING_BASIC_AUTH_HASH V="$HASH" awk 'BEGIN { k = ENVIRON["K"]; v = ENVIRON["V"]; done = 0 }
  index($0, k "=") == 1 { print k "=" v; done = 1; next } { print }
  END { if (!done) print k "=" v }' "$ENV" > "$ENV.tmp"
chown root:caddy "$ENV.tmp"; chmod 640 "$ENV.tmp"; mv "$ENV.tmp" "$ENV"
echo "Basic-Auth-Passwort gesetzt ($LEN Zeichen, nur der Hash gespeichert)."
if systemctl is-active --quiet caddy; then
  # als Benutzer caddy: als root legt validate fehlende Logdateien root:root 600 an, dann scheitert der Dienst (S6, 04.12.2026)
  runuser -u caddy -- caddy validate --config /etc/caddy/Caddyfile --envfile "$ENV" >/dev/null 2>&1 && systemctl reload caddy && echo "Caddy neu geladen." \
    || echo "WARNUNG: caddy validate fehlgeschlagen, Caddy nicht neu geladen." >&2
fi
