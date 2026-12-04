#!/bin/sh
# Lokale Tests der Server-Skripte (UB05 F1.2) in einem Ubuntu-24.04-Container (wie urbown-prod). Kein Server, keine
# echten Werte: Testwerte sind Zufall bzw. Wegwerf-Zertifikate und werden nicht angezeigt.
#   sh tests/scripts/server_scripts_tests.sh
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
HOSTROOT="$ROOT"; if (cd "$ROOT" && pwd -W) >/dev/null 2>&1; then HOSTROOT="$(cd "$ROOT" && pwd -W)"; fi

echo "== Syntax (sh -n / bash -n)"
for f in "$ROOT"/docker/scripts/*.sh; do
  case "$(head -1 "$f")" in *bash*) bash -n "$f" ;; *) sh -n "$f" ;; esac && echo "PASS · Syntax $(basename "$f")"
done

echo "== sg-check (Probelauf mit gespeicherter Gruppe)"
TMP=$(mktemp -d)
{ curl -fsS https://www.cloudflare.com/ips-v4; echo; curl -fsS https://www.cloudflare.com/ips-v6; } | node -e '
let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const cf=s.split(/\s+/).filter(Boolean);
const ok={ingress_rules:cf.map(n=>({network:n,protocol:"tcp",start_port:443,end_port:443}))};
const bad={ingress_rules:[...ok.ingress_rules.slice(1),{network:"0.0.0.0/0",protocol:"tcp",start_port:22,end_port:22}]};
require("fs").writeFileSync(process.argv[1]+"/ok.json",JSON.stringify(ok));require("fs").writeFileSync(process.argv[1]+"/bad.json",JSON.stringify(bad));});' "$TMP"
if SG_JSON="$TMP/ok.json" sh "$ROOT/docker/scripts/sg-check.sh" > "$TMP/out" 2>&1; then echo "PASS · sg-check vollständig: $(head -1 "$TMP/out")"; else echo "FAIL · sg-check vollständig"; cat "$TMP/out"; exit 1; fi
if SG_JSON="$TMP/bad.json" sh "$ROOT/docker/scripts/sg-check.sh" > "$TMP/out" 2>&1; then echo "FAIL · sg-check mit Port 22 nicht erkannt"; exit 1; else echo "PASS · sg-check meldet Abweichung: $(head -1 "$TMP/out")"; fi
rm -rf "$TMP"

echo "== Server-Skripte in Ubuntu 24.04"
MSYS_NO_PATHCONV=1 docker run --rm -v "$HOSTROOT:/repo:ro" ubuntu:24.04 bash -c '
set -eu
apt-get update -qq >/dev/null && apt-get install -y -qq openssl >/dev/null 2>&1
groupadd -f caddy; id caddy >/dev/null 2>&1 || useradd -r -g caddy -s /usr/sbin/nologin caddy
pass() { echo "PASS · $1"; }
fail() { echo "FAIL · $1"; exit 1; }
W=$(mktemp -d); mkdir -p "$W/docker/scripts" "$W/web"
cp /repo/docker/compose.prod.yml /repo/docker/.env.production.example "$W/docker/"
cp /repo/docker/scripts/*.sh "$W/docker/scripts/"
cp /repo/web/.env.production.example "$W/web/"
cd "$W/docker"

# prod-env-init: legt an (600), zweiter Lauf bricht ab
OUT=$(sh scripts/prod-env-init.sh)
[ "$(stat -c %a .env)" = 600 ] && [ "$(stat -c %a ../web/.env.production)" = 600 ] && pass "prod-env-init: beide Dateien 600" || fail "prod-env-init Rechte"
echo "$OUT" | grep -q "RESEND_API_KEY" && pass "prod-env-init nennt leere Namen (u. a. RESEND_API_KEY)" || fail "prod-env-init leere Namen"
sh scripts/prod-env-init.sh >/dev/null 2>&1 && fail "prod-env-init überschreibt" || pass "prod-env-init: zweiter Lauf bricht ab, nichts überschrieben"

# prod-env-set: echte CR-LF-Eingabe (wie Get-Clipboard -Raw), Wert wird nie ausgegeben
V="re_$(openssl rand -hex 12)"
OUT=$(printf "%s\r\n" "$V" | sh scripts/prod-env-set.sh RESEND_API_KEY ../web/.env.production 2>&1)
LINE=$(grep "^RESEND_API_KEY=" ../web/.env.production)
[ "$LINE" = "RESEND_API_KEY=$V" ] && pass "prod-env-set: CR LF entfernt, Wert exakt gesetzt" || fail "prod-env-set CR"
printf %s "$LINE" | od -c | grep -q "\\\\r" && fail "CR in Datei" || pass "prod-env-set: kein CR in der Datei (od -c)"
echo "$OUT" | grep -q "$V" && fail "Wert ausgegeben" || pass "prod-env-set: Ausgabe ohne Wert («$(echo "$OUT" | tail -1 | sed "s/[0-9a-f]\{12\})/…)/")»)"
printf "%s\r\n" "sk_$(openssl rand -hex 8)" | sh scripts/prod-env-set.sh NEXT_PUBLIC_TURNSTILE_SITE_KEY ../web/.env.production >/dev/null 2>&1 && fail "geheimer Schlüssel öffentlich" || pass "prod-env-set: geheimer Schlüssel in NEXT_PUBLIC_* abgelehnt"
printf "%s\r\n" "0x4AAAAAAA$(openssl rand -hex 7)" | sh scripts/prod-env-set.sh TURNSTILE_SECRET_KEY ../web/.env.production >/dev/null 2>&1 && fail "kurzer Turnstile-Secret" || pass "prod-env-set: Turnstile-Secret ≠ 35 Zeichen abgelehnt (Site Key verwechselt)"
printf "%s\r\n" "x_$(openssl rand -hex 8)" | sh scripts/prod-env-set.sh RESEND_API_KEY ../web/.env.production >/dev/null 2>&1 && fail "Resend ohne re_" || pass "prod-env-set: Resend-Schlüssel ohne re_ abgelehnt"
printf "" | sh scripts/prod-env-set.sh HEALTH_PUSH_URL >/dev/null 2>&1 && fail "leerer Wert" || pass "prod-env-set: leerer Wert ändert nichts"
grep -q "^RESEND_API_KEY=$V\$" ../web/.env.production && pass "prod-env-set: abgelehnte Werte haben nichts geändert" || fail "Datei verändert"

# put-origin-cert: Wegwerf-Zertifikat für urbown.com und *.urbown.com
cd /tmp
openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj "/CN=urbown.com" -addext "subjectAltName=DNS:urbown.com,DNS:*.urbown.com" -keyout k.pem -out c.pem >/dev/null 2>&1
OUT=$( (cat c.pem | sh "$W/docker/scripts/put-origin-cert.sh" cert; cat k.pem | sed "s/\$/\r/" | sh "$W/docker/scripts/put-origin-cert.sh" key) 2>&1)
echo "$OUT" | grep -q "subject=CN *= *urbown.com" && echo "$OUT" | grep -q "notAfter=" && pass "put-origin-cert cert: Subject und Ablauf ausgegeben" || fail "put-origin-cert cert"
echo "$OUT" | grep -q "Schlüssel passt zum Zertifikat." && pass "put-origin-cert key (mit CR): passt zum Zertifikat" || fail "put-origin-cert key"
[ "$(stat -c "%a %U %G" /etc/caddy/certs/cloudflare-origin-key.pem)" = "640 root caddy" ] && pass "put-origin-cert: 640 root:caddy" || fail "Rechte Zertifikat"
[ "$(stat -c "%a %U %G" /etc/caddy/certs)" = "750 root caddy" ] && pass "put-origin-cert: Verzeichnis 750 root:caddy" || fail "Rechte Verzeichnis"
echo "$OUT" | grep -q "WARNUNG: Caddy kann" && fail "caddy kann nicht lesen" || { echo "$OUT" | grep -c "Caddy kann die Datei lesen." | grep -qx 2 && pass "put-origin-cert: Benutzer caddy kann Zertifikat und Schlüssel lesen" || fail "caddy-Lesetest fehlt"; }
echo "kein Zertifikat" | sh "$W/docker/scripts/put-origin-cert.sh" cert >/dev/null 2>&1 && fail "ungültiger Inhalt" || pass "put-origin-cert: ungültiger Inhalt abgelehnt, nichts geändert"
'
echo "Fertig."
