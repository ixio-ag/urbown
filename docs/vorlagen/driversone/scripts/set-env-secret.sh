#!/bin/sh
# Set one KEY=value line in docker/.env from stdin, without showing the value
# (Marc enters secrets himself). Built for Windows PowerShell 5.1, which drops
# inner double quotes when passing a command to tailscale ssh:
#   Get-Clipboard -Raw | tailscale ssh ubuntu@driversone-prod-zurich "sh /mnt/data/driversone/docker/scripts/set-env-secret.sh TURNSTILE_SECRET_KEY"
# Replaces the existing line or appends it; prints only length and fingerprint.
# Afterwards the affected container must be recreated (docker compose up -d <service>).
set -eu

KEY="${1:?Usage: set-env-secret.sh KEY < value}"
case "$KEY" in
  *[!A-Z0-9_]* | "") echo "Ungueltiger Name: $KEY" >&2; exit 1 ;;
esac
ENV_FILE="$(cd "$(dirname "$0")/.." && pwd)/.env"
[ -f "$ENV_FILE" ] || { echo "Keine .env unter $ENV_FILE" >&2; exit 1; }

VALUE=$(head -n 1 | tr -d '\r\n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
[ -n "$VALUE" ] || { echo "Leerer Wert, nichts geaendert." >&2; exit 1; }

TMP=$(mktemp "$ENV_FILE.XXXXXX")
chmod 600 "$TMP"
# ENVIRON instead of -v: awk -v would interpret backslashes in the value.
KEY="$KEY" VALUE="$VALUE" awk '
  index($0, ENVIRON["KEY"] "=") == 1 { if (!done) print ENVIRON["KEY"] "=" ENVIRON["VALUE"]; done = 1; next }
  { print }
  END { if (!done) print ENVIRON["KEY"] "=" ENVIRON["VALUE"] }
' "$ENV_FILE" > "$TMP"
mv "$TMP" "$ENV_FILE"

echo "$KEY gesetzt: Laenge ${#VALUE}, Fingerabdruck $(printf %s "$VALUE" | sha256sum | cut -c1-10)"
