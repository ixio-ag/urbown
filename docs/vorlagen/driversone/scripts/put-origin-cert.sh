#!/bin/sh
# Writes the Cloudflare Origin Certificate or its private key from stdin to
# /etc/caddy/certs (CX19 Schritt 11). Nothing is printed except checks.
# From Marc's PC (PowerShell), value copied from Proton Pass:
#   Get-Clipboard -Raw | tailscale ssh ubuntu@driversone-prod-zurich "sudo sh /mnt/data/driversone/docker/scripts/put-origin-cert.sh cert"
#   Get-Clipboard -Raw | tailscale ssh ubuntu@driversone-prod-zurich "sudo sh /mnt/data/driversone/docker/scripts/put-origin-cert.sh key"
set -eu
DIR=/etc/caddy/certs
case "${1:-}" in
  cert) F=$DIR/cloudflare-origin.pem; BEGIN='-----BEGIN CERTIFICATE-----' ;;
  key) F=$DIR/cloudflare-origin-key.pem; BEGIN='-----BEGIN PRIVATE KEY-----' ;;
  *) echo "Aufruf: put-origin-cert.sh cert|key (Inhalt über stdin)" >&2; exit 2 ;;
esac
[ "$(id -u)" = 0 ] || { echo "Mit sudo starten." >&2; exit 2; }
umask 077
TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT
tr -d '\r' > "$TMP"
grep -qx -- "$BEGIN" "$TMP" || { echo "Kein gültiger Inhalt (erwartet: $BEGIN). Nichts geändert." >&2; exit 1; }
if [ "$1" = cert ]; then
  openssl x509 -in "$TMP" -noout 2>/dev/null || { echo "Zertifikat nicht lesbar. Nichts geändert." >&2; exit 1; }
else
  openssl pkey -in "$TMP" -noout 2>/dev/null || { echo "Schlüssel nicht lesbar. Nichts geändert." >&2; exit 1; }
fi
install -m 640 -o root -g caddy "$TMP" "$F"
rm -f "$DIR"/.*.swp
echo "$F geschrieben (root:caddy, 640)."
