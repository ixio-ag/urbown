#!/bin/sh
# Spielt die noch fehlenden Migrationen aus supabase/migrations/ in den LOKALEN Stack ein (der Reihe nach).
# Eingespielte Dateien stehen in private.schema_migrations; jede Datei läuft in einer eigenen Transaktion.
# Nur lokal. Migrationen auf Servern nur nach Freigabe (HALT-Regel).
#   sh docker/scripts/migrate-local.sh
set -eu
DIR="$(cd "$(dirname "$0")/.." && pwd)"
# Unter Windows (Git Bash) den Windows-Pfad verwenden, weil die Pfadumwandlung unten aus ist
COMPOSE="$DIR/compose.yml"
if (cd "$DIR" && pwd -W) >/dev/null 2>&1; then COMPOSE="$(cd "$DIR" && pwd -W)/compose.yml"; fi
psql_db() { MSYS_NO_PATHCONV=1 docker compose -f "$COMPOSE" exec -T db psql -v ON_ERROR_STOP=1 -U supabase_admin -d postgres "$@"; }

psql_db -qtAc "create schema if not exists private;
  create table if not exists private.schema_migrations (version text primary key, applied_at timestamptz not null default now());
  revoke all on schema private from public;" >/dev/null
DONE="$(psql_db -qtAc "select string_agg(version, ' ') from private.schema_migrations")"

COUNT=0
for f in $(ls "$DIR/../supabase/migrations" | grep -E '^[0-9]{4}_.*\.sql$' | sort); do
  case " $DONE " in *" $f "*) continue ;; esac
  echo "→ $f"
  psql_db -q -1 -f "/urbown/migrations/$f" -c "insert into private.schema_migrations (version) values ('$f')" >/dev/null
  COUNT=$((COUNT + 1))
done
echo "Migrationen eingespielt: $COUNT neu."
