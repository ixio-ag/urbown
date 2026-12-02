#!/bin/sh
# SQL-Tests gegen den LOKALEN Stack (Transaktion mit Rollback, nichts bleibt in der Datenbank).
#   sh tests/sql/run.sh                     # alle *_tests.sql
#   sh tests/sql/run.sh rls_netzwerke_tests.sql
# Exit 1, wenn eine Zeile mit FAIL beginnt oder psql einen Fehler meldet.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
COMPOSE="$HERE/../../docker/compose.yml"
if (cd "$HERE/../../docker" && pwd -W) >/dev/null 2>&1; then COMPOSE="$(cd "$HERE/../../docker" && pwd -W)/compose.yml"; fi
FILES="${*:-$(cd "$HERE" && ls *_tests.sql)}"
STATUS=0
for f in $FILES; do
  echo "== $f"
  OUT="$(MSYS_NO_PATHCONV=1 docker compose -f "$COMPOSE" exec -T db psql -v ON_ERROR_STOP=1 -U supabase_admin -d postgres -qtA < "$HERE/$f" 2>&1)" || STATUS=1
  printf '%s\n' "$OUT" | grep -vE '^(BEGIN|ROLLBACK|CREATE|INSERT|UPDATE|GRANT|DO|SELECT|)$' || true
  printf '%s\n' "$OUT" | grep -q '^FAIL' && STATUS=1
  printf '%s\n' "$OUT" | grep -q '^ERROR' && STATUS=1
done
exit $STATUS
