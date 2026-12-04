#!/bin/sh
# Cloudflare-Origin-Zertifikat oder dessen Schlüssel aus stdin nach /etc/caddy/certs schreiben (UB05 S5).
# Von Marcs PC (PowerShell), Inhalt aus Proton Pass in der Zwischenablage:
#   Get-Clipboard -Raw | tailscale ssh ubuntu@urbown-prod "sudo sh /mnt/data/urbown/docker/scripts/put-origin-cert.sh cert"
#   Get-Clipboard -Raw | tailscale ssh ubuntu@urbown-prod "sudo sh /mnt/data/urbown/docker/scripts/put-origin-cert.sh key"
# Zeigt nur Prüfungen: beim Zertifikat Subject und Ablaufdatum, beim Schlüssel Typ und ob er zum Zertifikat passt.
set -eu
DIR=/etc/caddy/certs
case "${1:-}" in
  cert) F=$DIR/cloudflare-origin.pem; BEGIN='-----BEGIN CERTIFICATE-----' ;;
  key) F=$DIR/cloudflare-origin-key.pem; BEGIN='-----BEGIN PRIVATE KEY-----' ;;
  *) echo "Aufruf: put-origin-cert.sh cert|key (Inhalt über stdin)" >&2; exit 2 ;;
esac
[ "$(id -u)" = 0 ] || { echo "Mit sudo starten." >&2; exit 2; }
umask 022; mkdir -p /etc/caddy; umask 077  # /etc/caddy wie das Paket 755
mkdir -p "$DIR"
# Verzeichnis 750 root:caddy, sonst kann Caddy die Dateien nicht lesen (umask 077 gilt auch für mkdir)
chown root:caddy "$DIR"; chmod 750 "$DIR"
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
echo "$F geschrieben (root:caddy, 640)."
su -s /bin/sh caddy -c "cat $F >/dev/null" 2>/dev/null && echo "Caddy kann die Datei lesen." || echo "WARNUNG: Caddy kann die Datei nicht lesen."
if [ "$1" = cert ]; then
  openssl x509 -in "$F" -noout -subject -enddate
  openssl x509 -in "$F" -noout -ext subjectAltName 2>/dev/null | tail -n +2 | tr -d ' '
fi
if [ -f "$DIR/cloudflare-origin.pem" ] && [ -f "$DIR/cloudflare-origin-key.pem" ]; then
  A=$(openssl x509 -in "$DIR/cloudflare-origin.pem" -noout -pubkey | sha256sum | cut -c1-12)
  B=$(openssl pkey -in "$DIR/cloudflare-origin-key.pem" -pubout | sha256sum | cut -c1-12)
  [ "$A" = "$B" ] && echo "Schlüssel passt zum Zertifikat." || echo "WARNUNG: Schlüssel passt NICHT zum Zertifikat."
fi
