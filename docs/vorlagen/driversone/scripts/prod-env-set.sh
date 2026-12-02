#!/bin/sh
# Sets one value in docker/.env (or another env file) without showing it, for
# provider keys on the first setup (CX19 Schritt 15/19). Run in docker/ in your
# own terminal (Tailscale SSH):
#   sh scripts/prod-env-set.sh STRIPE_SECRET_KEY
#   sh scripts/prod-env-set.sh NEXT_PUBLIC_STRIPE_PUBLISHABLE_KEY ../web/.env.production
# Or from Marc's PC (PowerShell), value copied from Proton Pass, no session needed:
#   Get-Clipboard -Raw | tailscale ssh ubuntu@driversone-prod-zurich "cd /mnt/data/driversone/docker && sh scripts/prod-env-set.sh STRIPE_SECRET_KEY"
# For a running stack with restart and checks use scripts/rotate-secret.sh.
set -eu
NAME="${1:-}"; FILE="${2:-./.env}"
[ -n "$NAME" ] || { sed -n '2,8p' "$0"; exit 2; }
[ -f "$FILE" ] || { echo "Datei fehlt: $FILE" >&2; exit 2; }
grep -q "^$NAME=" "$FILE" || { echo "$NAME steht nicht in $FILE." >&2; exit 2; }
printf 'Wert für %s einfügen (wird nicht angezeigt): ' "$NAME" >&2
if [ -t 0 ]; then stty -echo; IFS= read -r VALUE; stty echo; echo >&2; else IFS= read -r VALUE || true; fi
# Windows clipboard via PowerShell ends lines with CR LF: drop every CR.
CR=$(printf '\r')
VALUE=$(printf %s "$VALUE" | tr -d "$CR")
case "$VALUE" in *"$CR"*) echo "Interner Fehler: CR nicht entfernt." >&2; exit 3 ;; esac
[ -n "$VALUE" ] || { echo "Leer, nichts geändert." >&2; exit 2; }
case "$VALUE" in *'$'*|*' '*|*'"'*) echo "Wert enthält \$, Leerzeichen oder Anführungszeichen, abgebrochen." >&2; exit 2; esac
# NEXT_PUBLIC_* lands in the public JavaScript: never a secret key there (19.10.2026).
case "$NAME" in NEXT_PUBLIC_*)
  case "$VALUE" in sk_*|rk_*|whsec_*|re_*|sk-ant-*|v1,whsec_*)
    echo "Abgebrochen: $NAME ist öffentlich, der Wert sieht aber wie ein geheimer Schlüssel aus. Nichts geändert." >&2; exit 2 ;;
  esac ;;
esac
# Beta runs Stripe in test mode (Entscheid 12.10.2026); live keys only on launch
# day with ALLOW_LIVE=1 (docs/cx19-umstellung-api-domain.md, Abschnitt I).
case "$VALUE" in sk_live_*|pk_live_*|rk_live_*)
  [ "${ALLOW_LIVE:-0}" = 1 ] || { echo "Abgebrochen: Stripe-Live-Schlüssel. Die Beta läuft im Testmodus (sk_test_/pk_test_). Nichts geändert." >&2; exit 2; } ;;
esac
[ "$NAME" != NEXT_PUBLIC_STRIPE_PUBLISHABLE_KEY ] || case "$VALUE" in pk_test_*|pk_live_*) ;; *)
  echo "Abgebrochen: Publishable Key muss mit pk_test_ (Beta) bzw. pk_live_ beginnen. Nichts geändert." >&2; exit 2 ;; esac
[ "$NAME" != STRIPE_SECRET_KEY ] || case "$VALUE" in sk_test_*|sk_live_*|rk_test_*|rk_live_*) ;; *)
  echo "Abgebrochen: STRIPE_SECRET_KEY muss mit sk_ bzw. rk_ beginnen. Nichts geändert." >&2; exit 2 ;; esac
K="$NAME" V="$VALUE" awk 'BEGIN { k = ENVIRON["K"]; v = ENVIRON["V"] } index($0, k "=") == 1 { print k "=" v; next } { print }' "$FILE" > "$FILE.tmp"
chmod 600 "$FILE.tmp"; mv "$FILE.tmp" "$FILE"
echo "$NAME gesetzt (Prüfsumme $(printf %s "$VALUE" | sha256sum | cut -c1-12))."
