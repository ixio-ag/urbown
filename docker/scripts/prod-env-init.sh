#!/bin/sh
# Legt docker/.env und web/.env.production auf urbown-prod einmalig an (UB05 S4, Muster drivers.one).
# Im Ordner docker/:  sh scripts/prod-env-init.sh
# - Vorlagen: docker/.env.production.example, web/.env.production.example (nur Platzhalter).
# - Gibt keine Werte aus; nennt am Ende die noch leeren Namen. Anbieter-Schlüssel setzt Marc mit
#   sh scripts/prod-env-set.sh NAME [DATEI] (Wert aus der Zwischenablage, ohne Anzeige).
# - Bricht ab, wenn eine der Dateien schon existiert (nichts wird überschrieben).
# Block 3 erzeugt keine eigenen Geheimnisse (Supabase-Schlüssel folgen mit UB06).
set -eu
[ -f compose.prod.yml ] || { echo "Im Ordner docker/ starten." >&2; exit 2; }
WEB_ENV=../web/.env.production
[ ! -e .env ] || { echo "docker/.env existiert schon, abgebrochen (nichts verändert)." >&2; exit 2; }
[ ! -e "$WEB_ENV" ] || { echo "$WEB_ENV existiert schon, abgebrochen (nichts verändert)." >&2; exit 2; }
umask 077
cp .env.production.example .env
cp ../web/.env.production.example "$WEB_ENV"
chmod 600 .env "$WEB_ENV"
echo "docker/.env und web/.env.production angelegt (Rechte 600)."
echo "Noch leer in docker/.env:"; grep -E '^[A-Z0-9_]+=$' .env | sed 's/=.*//' | tr '\n' ' '; echo
echo "Noch leer in web/.env.production:"; grep -E '^[A-Z0-9_]+=$' "$WEB_ENV" | sed 's/=.*//' | tr '\n' ' '; echo
