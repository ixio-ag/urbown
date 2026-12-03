#!/bin/sh
# Setzt EINEN Wert in docker/.env oder web/.env.production, ohne ihn anzuzeigen (UB05 S4, Muster drivers.one).
# Von Marcs PC (PowerShell), Wert aus Proton Pass in der Zwischenablage, ohne interaktive Sitzung:
#   Get-Clipboard -Raw | tailscale ssh ubuntu@urbown-prod "cd /mnt/data/urbown/docker && sh scripts/prod-env-set.sh RESEND_API_KEY ../web/.env.production"
#   Get-Clipboard -Raw | tailscale ssh ubuntu@urbown-prod "cd /mnt/data/urbown/docker && sh scripts/prod-env-set.sh HEALTH_PUSH_URL"
# Ausgabe nur Länge und Fingerabdruck (SHA-256, 12 Zeichen). Windows-Zeilenenden (CR) werden entfernt.
# Prüft Turnstile (Secret 35 Zeichen, Site Key kürzer; Cloudflare-Antwort invalid-input-secret = falscher Schlüssel),
# Resend (re_…), öffentliche Variablen (nie ein geheimer Schlüssel).
set -eu
NAME="${1:-}"; FILE="${2:-./.env}"
[ -n "$NAME" ] || { sed -n '2,7p' "$0"; exit 2; }
case "$NAME" in *[!A-Z0-9_]*) echo "Ungültiger Name: $NAME" >&2; exit 2 ;; esac
[ -f "$FILE" ] || { echo "Datei fehlt: $FILE" >&2; exit 2; }
grep -q "^$NAME=" "$FILE" || { echo "$NAME steht nicht in $FILE." >&2; exit 2; }
printf 'Wert für %s einfügen (wird nicht angezeigt): ' "$NAME" >&2
if [ -t 0 ]; then stty -echo; IFS= read -r VALUE; stty echo; echo >&2; else IFS= read -r VALUE || true; fi
# Zwischenablage aus PowerShell endet mit CR LF: jedes CR entfernen, Leerraum an den Rändern weg
CR=$(printf '\r')
VALUE=$(printf %s "$VALUE" | tr -d "$CR" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
case "$VALUE" in *"$CR"*) echo "Interner Fehler: CR nicht entfernt." >&2; exit 3 ;; esac
[ -n "$VALUE" ] || { echo "Leer, nichts geändert." >&2; exit 2; }
case "$VALUE" in *'$'*|*' '*|*'"'*|*"'"*) echo "Wert enthält \$, Leerzeichen oder Anführungszeichen, abgebrochen." >&2; exit 2 ;; esac

LEN=$(printf %s "$VALUE" | wc -c | tr -d ' ')
case "$NAME" in
  NEXT_PUBLIC_*)
    case "$VALUE" in sk_*|rk_*|whsec_*|re_*|sk-ant-*|v1,whsec_*)
      echo "Abgebrochen: $NAME ist öffentlich, der Wert sieht aber wie ein geheimer Schlüssel aus. Nichts geändert." >&2; exit 2 ;;
    esac ;;
esac
case "$NAME" in
  TURNSTILE_SECRET_KEY)
    [ "$LEN" = 35 ] || { echo "Abgebrochen: Turnstile-Secret hat 35 Zeichen, dieser Wert $LEN (Site Key verwechselt?). Nichts geändert." >&2; exit 2; }
    if command -v curl >/dev/null 2>&1; then
      ANSWER=$(curl -s -m 10 -d "secret=$VALUE" -d "response=urbown-pruefung" https://challenges.cloudflare.com/turnstile/v0/siteverify || true)
      case "$ANSWER" in *invalid-input-secret*) echo "Abgebrochen: Cloudflare meldet invalid-input-secret (kein gültiger Secret Key). Nichts geändert." >&2; exit 2 ;; esac
    fi ;;
  NEXT_PUBLIC_TURNSTILE_SITE_KEY)
    [ "$LEN" != 35 ] || { echo "Abgebrochen: 35 Zeichen – das ist vermutlich der Secret Key, nicht der Site Key. Nichts geändert." >&2; exit 2; } ;;
  RESEND_API_KEY)
    case "$VALUE" in re_*) ;; *) echo "Abgebrochen: Resend-Schlüssel beginnen mit re_. Nichts geändert." >&2; exit 2 ;; esac ;;
esac

TMP="$FILE.tmp.$$"
K="$NAME" V="$VALUE" awk 'BEGIN { k = ENVIRON["K"]; v = ENVIRON["V"] } index($0, k "=") == 1 { print k "=" v; next } { print }' "$FILE" > "$TMP"
chmod 600 "$TMP"; mv "$TMP" "$FILE"
echo "$NAME gesetzt (Länge $LEN, Fingerabdruck $(printf %s "$VALUE" | sha256sum | cut -c1-12))."
