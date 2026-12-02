# Bricht ab, wenn das Skript nicht gegen den LOKALEN Stack läuft (wird von seed-local.sh und
# create-test-account.sh eingebunden). Testdaten und Testkonten gehören nie auf einen Server.
if [ "${NODE_ENV:-}" = production ]; then echo "Abbruch: NODE_ENV=production." >&2; exit 3; fi
if [ -d /mnt/data/urbown ] || [ "$(hostname 2>/dev/null)" = urbown-prod ]; then echo "Abbruch: Das ist ein Server, kein lokaler Stack." >&2; exit 3; fi
if ! docker ps --format '{{.Names}}' 2>/dev/null | grep -qx urbown-db; then echo "Abbruch: lokaler Container urbown-db läuft nicht." >&2; exit 3; fi
case "$(awk 'index($0, "SUPABASE_PUBLIC_URL=") == 1 { print substr($0, 21); exit }' "$DIR/.env")" in
  http://localhost*|http://127.0.0.1*|"") ;;
  *) echo "Abbruch: SUPABASE_PUBLIC_URL ist nicht lokal." >&2; exit 3 ;;
esac
