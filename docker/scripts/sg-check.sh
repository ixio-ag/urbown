#!/bin/sh
# Abgleich der Security Group urbown-prod-zurich mit den Cloudflare-Bereichen (UB05 Phase B3, Muster drivers.one).
# Läuft auf Marcs PC (Git Bash) mit der exo-CLI, Profil «urbown2» (-A urbown2, anders: EXO_ACCOUNT=…), ändert nichts.
#   sh docker/scripts/sg-check.sh                    liest die Gruppe mit exo
#   SG_JSON=datei.json sh docker/scripts/sg-check.sh  Probelauf mit gespeicherter Ausgabe von
#                                                     exo compute security-group show urbown-prod-zurich -O json
# Erwartet: je Cloudflare-Bereich genau eine Ingress-Regel TCP 443, 0 fehlend, 0 zusätzlich, keine Regel für Port 22
# oder einen anderen Port. Exit 0 nur, wenn alles stimmt.
set -eu
SG="${SG_NAME:-urbown-prod-zurich}"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

curl -fsS -m 15 https://www.cloudflare.com/ips-v4 > "$TMP/cf"
echo >> "$TMP/cf"
curl -fsS -m 15 https://www.cloudflare.com/ips-v6 >> "$TMP/cf"
if [ -n "${SG_JSON:-}" ]; then
  cp "$SG_JSON" "$TMP/sg.json"
else
  exo -A "${EXO_ACCOUNT:-urbown2}" compute security-group show "$SG" -O json > "$TMP/sg.json"
fi

node - "$TMP/cf" "$TMP/sg.json" <<'EOF'
const fs = require("fs");
const [cfFile, sgFile] = process.argv.slice(2);
const cf = fs.readFileSync(cfFile, "utf8").split(/\s+/).filter(Boolean);
const sg = JSON.parse(fs.readFileSync(sgFile, "utf8"));
const ingress = sg.ingress_rules ?? sg.ingressRules ?? sg.rules?.filter((r) => (r.flow_direction ?? r.flow) === "ingress") ?? [];
const port = (r) => String(r.start_port ?? r.port ?? "").split("-")[0];
const endPort = (r) => String(r.end_port ?? r.start_port ?? r.port ?? "").split("-").pop();
const net = (r) => r.network ?? r.cidr ?? r.network_cidr ?? "";
const proto = (r) => String(r.protocol ?? "").toLowerCase();
const ok443 = ingress.filter((r) => proto(r) === "tcp" && port(r) === "443" && endPort(r) === "443");
const nets = ok443.map(net);
const missing = cf.filter((c) => !nets.includes(c));
const extra = nets.filter((n) => !cf.includes(n));
const other = ingress.filter((r) => !ok443.includes(r));
const ssh = ingress.filter((r) => Number(port(r)) <= 22 && Number(endPort(r)) >= 22);
const v4 = cf.filter((c) => c.includes(".")).length;
console.log(`Cloudflare: ${v4} × IPv4, ${cf.length - v4} × IPv6 · Regeln 443: ${ok443.length} · fehlend: ${missing.length} · zusätzlich: ${extra.length} · andere Ports: ${other.length} · Port 22: ${ssh.length}`);
for (const m of missing) console.log(`  fehlt: ${m}`);
for (const e of extra) console.log(`  zusätzlich: ${e}`);
for (const o of other) console.log(`  andere Regel: ${proto(o)} ${port(o)}-${endPort(o)} ${net(o)}`);
process.exit(missing.length || extra.length || other.length || ssh.length ? 1 : 0);
EOF
