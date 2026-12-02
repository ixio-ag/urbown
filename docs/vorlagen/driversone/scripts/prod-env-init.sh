#!/bin/sh
# Builds docker/.env and web/.env.production on the production server, once
# (CX19 Schritt 15). Run in docker/:  sh scripts/prod-env-init.sh
#
# - Defaults from .env.example (Supabase template, checked 19.10.2026 against
#   the values of the local stack), production values from .env.production.example.
# - Generates every secret that does not come from a provider: Supabase keys
#   (utils/generate-keys.sh), INTERNAL_FUNCTIONS_SECRET,
#   AUTH_EMAIL_HOOK_SECRET, REVENUECAT_WEBHOOK_SECRET.
# - Never prints a value. At the end it lists the names that are still empty;
#   provider keys are set with scripts/prod-env-set.sh NAME (input without echo).
# - Refuses to run if docker/.env already exists (no accidental overwrite).
set -eu

[ -f docker-compose.prod.yml ] || { echo "Im Ordner docker/ starten." >&2; exit 2; }
[ ! -e .env ] || { echo "docker/.env existiert schon, abgebrochen (nichts verändert)." >&2; exit 2; }
WEB_ENV=../web/.env.production
[ ! -e "$WEB_ENV" ] || { echo "$WEB_ENV existiert schon, abgebrochen." >&2; exit 2; }
umask 077

set_kv() { # $1 key, $2 value, $3 file — replace or append, value never printed
  K="$1" V="$2" awk 'BEGIN { k = ENVIRON["K"]; v = ENVIRON["V"]; done = 0 }
    index($0, k "=") == 1 { print k "=" v; done = 1; next } { print }
    END { if (!done) print k "=" v }' "$3" > "$3.tmp" && mv "$3.tmp" "$3"
}
get_kv() { awk -v k="$1" 'index($0, k "=") == 1 { v = substr($0, length(k) + 2); gsub(/^"|"$/, "", v); print v; exit }' "$2"; }

cp .env.example .env
chmod 600 .env
# Production values: every non-empty line of .env.production.example wins;
# names only listed there are added (empty or with their value).
grep -E '^[A-Z0-9_]+=' .env.production.example | while IFS= read -r line; do
  k=${line%%=*}; v=${line#*=}
  if [ -n "$v" ] || ! grep -q "^$k=" .env; then set_kv "$k" "$v" .env; fi
done

set_kv COMPOSE_FILE "docker-compose.yml:docker-compose.prod.yml" .env
set_kv COMPOSE_PROJECT_NAME driversone .env
set_kv POOLER_TENANT_ID driversone .env

sh utils/generate-keys.sh --update-env >/dev/null 2>&1
# Not utils/add-new-auth-keys.sh: it also uncomments the asymmetric-key lines
# in docker-compose.yml, which the tested local setup does not use.
rm -f .env.old .env.bak

set_kv INTERNAL_FUNCTIONS_SECRET "$(openssl rand -hex 32)" .env
set_kv AUTH_EMAIL_HOOK_SECRET "v1,whsec_$(openssl rand -base64 32)" .env
set_kv REVENUECAT_WEBHOOK_SECRET "$(openssl rand -hex 32)" .env
chmod 600 .env

cp ../web/.env.production.example "$WEB_ENV"
chmod 600 "$WEB_ENV"
set_kv NEXT_PUBLIC_SUPABASE_ANON_KEY "$(get_kv ANON_KEY .env)" "$WEB_ENV"
set_kv INTERNAL_FUNCTIONS_SECRET "$(get_kv INTERNAL_FUNCTIONS_SECRET .env)" "$WEB_ENV"

# Checks without values: generated keys differ from the template.
for k in POSTGRES_PASSWORD JWT_SECRET ANON_KEY SERVICE_ROLE_KEY DASHBOARD_PASSWORD SECRET_KEY_BASE VAULT_ENC_KEY PG_META_CRYPTO_KEY; do
  [ "$(get_kv "$k" .env)" != "$(get_kv "$k" .env.example)" ] && [ -n "$(get_kv "$k" .env)" ] || { echo "FEHLER: $k nicht neu erzeugt." >&2; exit 1; }
done
echo "docker/.env und web/.env.production angelegt (Rechte 600). Neu erzeugt: Supabase-Schlüssel, Datenbank- und Studio-Passwort, INTERNAL_FUNCTIONS_SECRET, AUTH_EMAIL_HOOK_SECRET, REVENUECAT_WEBHOOK_SECRET."
echo "Noch leer in docker/.env:"
grep -E '^[A-Z0-9_]+=("")?$' .env | sed 's/=.*//' | tr '\n' ' '; echo
echo "Noch leer in web/.env.production:"
grep -E '^[A-Z0-9_]+=("")?$' "$WEB_ENV" | sed 's/=.*//' | tr '\n' ' '; echo
