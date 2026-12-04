# urbown – Produktions-Deployment (Runbook)

Stand: 03.12.2026 · Muster: drivers.one CX19 (`docs/vorlagen/driversone/cx19-produktions-deployment.md`) · Grundlage: `docs/grundlagen/UB05-netzwerke.md` Abschnitte 4–6.
Jede Zeile braucht einen Beleg (Befehl mit Ergebnis). Was nur Marc prüfen kann, steht als **wartet auf Marc**.

**Getrennt von drivers.one (Entscheid Marc, 03.12.2026):** urbown nutzt keinen Server, keinen Tag und keine Überwachung von drivers.one. Eigene Server `urbown-prod` (Zürich) und `urbown-monitor-geneva` (Genf, Uptime Kuma), eigene Tailscale-Tags `tag:urbown-prod` und `tag:urbown-monitor`, eigenes exo-Profil `urbown2` (Rolle `urbown-provisioning`: Default DENY, Compute ALLOW, Object Storage ALLOW).

**Ziel Block 3:** Die Landingpage läuft auf `staging.urbown.com` (Server `urbown-prod`, Exoscale Zürich) hinter Cloudflare und Caddy, mit Basic-Auth, `noindex` und echtem Mailversand über Resend. Die Netzwerk-App und der Supabase-Stack kommen erst mit UB06 (Block 4) auf den Server.

## HALT-Punkte

| HALT | Was | Wer führt aus |
|---|---|---|
| **Kosten** | Exoscale: Instanz, Volume, Bucket (Phase B) | Marc (`exo`), nach Preisprüfung im Portal |
| **DNS** | Cloudflare: `staging`, `app`, `api` → Server (Phase C) | Marc |
| **Server** | jeder Schritt S1–S9 | Claude Code über Tailscale-SSH, nur nach «Freigabe: …» je Schritt |
| **Werte** | Schlüssel, Passwörter, Zertifikate | Marc per Zwischenablage-Skript (nie Chat, nie Repository) |

Claude Code löst nie selbst Kosten oder DNS-Änderungen aus.

## Phase A – Resend, Cloudflare, Turnstile, Proton Pass, Tailscale (Marc)

| Schritt | Stand | Beleg |
|---|---|---|
| A1 Resend-Domain urbown.com, Region Irland, DNS-Einträge, Tracking aus, API-Schlüssel | **erledigt** | Bestätigung Marc 02.12.2026: verifiziert, Region Irland, Einträge `send` und `resend._domainkey` (laut Marc auch CNAME `rsend`), Open/Click Tracking aus, API-Schlüssel `urbown-staging` in Proton Pass |
| A2 Cloudflare: SSL «Full (strict)», Always HTTPS | **erledigt** | Bestätigung Marc 02.12.2026 |
| A2 Weiterleitungsregel «Kurzadressen → app» + Eintrag `kurztest` (AAAA `100::`, Proxy an) | **erledigt, geprüft** | 02.12.2026 18:53 UTC, `curl -sI https://kurztest.urbown.com/irgendwas` → `HTTP/1.1 302 Found`, `Location: https://app.urbown.com/kurztest`, `Server: cloudflare` |
| A2 Gegenprobe Bestand | **erledigt, geprüft** | `curl -sI https://mannheim.urbown.com` → `302` von `server: Apache` (WordPress) auf `https://mannheim.urbown.com/login/…`, **keine** Weiterleitung auf app.urbown.com |
| A2 Turnstile-Widget «urbown Produktion» (urbown.com, staging.urbown.com, app.urbown.com), Schlüssel in Proton Pass | **erledigt** | Bestätigung Marc 02.12.2026 |
| A3 Proton Pass, Tresor «urbown Infrastruktur» (u. a. Basic-Auth-Passwort staging) | **erledigt** | Bestätigung Marc 02.12.2026 |
| A3 Tailscale-Policy: Tag `tag:urbown-prod` (Owner `autogroup:admin`), `autogroup:member` → `tag:urbown-prod` | **erledigt** | Bestätigung Marc 02.12.2026 |
| A3b Tailscale-Policy anpassen (Entscheid 03.12.2026): Tag `tag:urbown-monitor` (Owner `autogroup:admin`); `autogroup:member` → `tag:urbown-monitor`; `tag:urbown-prod` → `tag:urbown-monitor` tcp:3001 (Push an Kuma); die Regel `tag:urbown-prod` → `tag:driversone-monitor` **entfernen**; keine Regel zwischen urbown- und drivers.one-Tags | **erledigt** | Bestätigung Marc 04.12.2026: Tag `tag:urbown-monitor`, `autogroup:member` → `tag:urbown-monitor` (alle), `tag:urbown-prod` → `tag:urbown-monitor` tcp:3001, SSH `autogroup:member` → `tag:urbown-monitor` (ubuntu). Geprüft: `urbown-prod` → `http://urbown-monitor-geneva:3001/` 302. Bestätigung Marc 04.12.2026: Regel `tag:urbown-prod` → `tag:driversone-monitor` entfernt, keine Regel mehr von urbown auf drivers.one-Tags. Policy-Stand vom 04.12.2026 von Marc als `docs/tailscale-policy.hujson` abgelegt (Quelle für die Konsole; vor dem Commit geprüft: 0 IP-Adressen, 0 `tskey`, keine Passwörter/Tokens, Gitleaks im Hook). Enthält: `tag:urbown-prod`/`tag:urbown-monitor` (Owner `autogroup:admin`), Grants `autogroup:member` → beide urbown-Tags, `tag:urbown-prod` → `tag:urbown-monitor` tcp:3001, SSH `autogroup:member` → beide urbown-Tags (`ubuntu`, `accept`); keine Regel zwischen urbown- und drivers.one-Tags |

## Vorbereitung F1 (lokal, ohne Server) – Claude Code

| Schritt | Stand | Beleg |
|---|---|---|
| cloud-init `docker/cloud-init-urbown.yaml` | erledigt | `#cloud-config`, Tailscale mit Platzhalter `__TS_AUTHKEY__` und `--advertise-tags=tag:urbown-prod`, `sshd` nur Schlüssel/kein Root, Swap 4 GB, `swappiness` 10, UTC, unattended-upgrades (nur Security), Docker-Logs 20 MB × 5; 0 Tabs, 0 × `tskey-` (grep). Schema-Prüfung: `cloud-init status --long` auf der Instanz (S1) |
| Skripte `docker/scripts/` | erledigt, lokal getestet | `sh tests/scripts/server_scripts_tests.sh` (Ubuntu 24.04): Syntax aller Skripte; `prod-env-init` (600, kein Überschreiben); `prod-env-set` mit echter CR-LF-Eingabe (Wert exakt, kein CR laut `od -c`, Ausgabe nur Länge/Fingerabdruck), lehnt Secret in `NEXT_PUBLIC_*`, Turnstile-Secret ≠ 35 Zeichen, Resend ohne `re_` und leere Werte ab; `put-origin-cert` (Subject/Ablauf, Schlüssel passt, 640 root:caddy, ungültiger Inhalt abgelehnt); `sg-check` mit gespeicherter Gruppe (15 × IPv4, 7 × IPv6, 0 fehlend/zusätzlich; Port 22 erkannt) |
| `deploy-push.sh` | erledigt, lokal geprüft | mit unsauberem Arbeitsverzeichnis → «Abbruch: Arbeitsverzeichnis nicht sauber», exit 1; Probelauf `DEPLOY_DRY=1` auf `f3d2109` → Bundle 8144 KB, SHA-256 `bad93db2eb4b…`, `git bundle verify` ok, nichts übertragen |
| `set-basic-auth.sh`, `health-push.sh` | erledigt, Syntax geprüft | Ausführung erst auf dem Server (S6, S8) |
| `docker/Caddyfile.prod` | erledigt | `caddy validate` (caddy:2.10.2, Wegwerf-Zertifikat, Hash aus Zufallswert) → `Valid configuration`; `trusted_proxies` = Cloudflare (Stand 03.12.2026), `client_ip_headers CF-Connecting-IP`, `header_up X-Real-IP {client_ip}`, Basic-Auth `{$STAGING_BASIC_AUTH_HASH}`, `X-Robots-Tag`, JSON-Log 14 Tage; `app`/`api` auskommentiert |
| Web-Container Produktion (`docker/compose.prod.yml`) | erledigt, lokal geprüft | Build 56 s, `find /app -name ".env*"` im Image → **0** (obwohl `web/.env.local` und eine Test-`.env.production` im Ordner lagen); `docker port urbown-web` → `3000/tcp -> 127.0.0.1:3000`; Healthcheck `healthy`; `GET 127.0.0.1:3000/` → 200 |
| Rate-Limit nur über `X-Real-IP` | erledigt, getestet | `node tests/scripts/ratelimit_test.mjs http://127.0.0.1:3000`: Versuche 1–6 mit gleicher `X-Real-IP` und jedes Mal anderem `X-Forwarded-For` → ok, ok, ok, ok, ok, **Limit**; Versuch 7 mit anderer `X-Real-IP` → ok |

**HALT – Exoscale (Phase B).** Weiter erst nach Marcs «Weiter mit F2».

## Phase B – Exoscale (Marc, HALT Kosten)

Befehle aus `UB05-netzwerke.md` 4.4 (B0–B8). Vorher Preise im Portal prüfen.

| Schritt | Stand | Beleg (Marc bzw. Claude Code danach) |
|---|---|---|
| B0 exo-CLI auf PC06 | **erledigt** (03.12.2026) | `winget install --id Exoscale.CLI` (Herausgeber Exoscale, Quelle github.com/exoscale/cli v1.106.0, SHA-256 von winget geprüft) → `exo version` = `exo 1.106.0 1a538d9d (egoscale v3.1.65)`; nicht konfiguriert |
| B1 IAM-Rolle `urbown-provisioning` (Default DENY, Compute ALLOW, Object Storage ALLOW), Schlüssel, `exo`-Profil **`urbown2`** | erledigt laut Marc (03.12.2026) | **wartet auf Marc:** `exo -A urbown2 config show` |
| B2 SSH-Schlüssel `urbown-prod` | **erledigt** | Bestätigung Marc 03.12.2026 (registriert) |
| B3 Security Group `urbown-prod-zurich` (nur TCP 443 aus Cloudflare, 15 × IPv4, 7 × IPv6, Liste vom 03.12.2026) | **erledigt** | Bestätigung Marc 03.12.2026: 22 Regeln TCP 443, kein Port 22 (`exo security-group show`); `sg-check.sh` gegen die echte Gruppe: Versuch 04.12.2026 → `Forbidden: Invalid key or request signature` (Schlüssel des Profils `urbown2` bereits gelöscht). Entscheid Marc 04.12.2026: Beleg bleibt `security-group show` vom 03.12.; `sg-check.sh` wird **in UB06 nachgeholt** (neuer Schlüssel für Server-Vergrösserung und Bucket) |
| B4 Tailscale-Schlüssel (einmalig, `tag:urbown-prod`) in der Arbeitskopie der cloud-init-Datei | **erledigt** | Bestätigung Marc 03.12.2026 |
| B5 Instanz `urbown-prod` (ch-dk-2, **standard.small** 2 GB RAM, Systemdisk **20 GiB**, IPv4 + IPv6, Label `projekt=urbown`, nur SG `urbown-prod-zurich`, cloud-init mit einmaligem Tailscale-Schlüssel) | **erledigt** | Bestätigung Marc 03.12.2026; öffentliche IPv4/IPv6 bei Marc notiert (nicht im Repository) |
| B6 Volume `urbown-prod-data` **10 GiB**, Label `projekt=urbown`, an `urbown-prod` angehängt | **erledigt** | Bestätigung Marc 03.12.2026; Formatieren und Einhängen in S1 |
| B7 Bucket `sos://urbown-backup` (Genf) | **verschoben auf UB06** (Entscheid Marc 03.12.2026) | – |
| B8 Prüfen: Tailnet `urbown-prod` mit Tag; von aussen 22, 80, 443, 3000, 5432, 8000 zu | **erledigt** | Tailnet mit `tag:urbown-prod`: Bestätigung Marc 03.12.2026. Vom PC direkt auf die Server-Adressen (nicht Cloudflare): **IPv4** 04.12.2026 TCP 22, 80, 443, 3000, 5432, 8000 alle **zu**; **IPv6** 04.12.2026 (curl -6, Gegenprobe Cloudflare-DNS über IPv6 antwortet 301) dieselben 6 Ports alle **zu** (Zeitüberschreitung). Die frühere .NET-Gegenprobe ohne IPv6 war falsch negativ |
| B9 Überwachungs-Server `urbown-monitor-geneva` (ch-gva-2, kleinste Instanz `standard.micro`, Systemdisk 10 GB, Label `projekt=urbown`, Tag `tag:urbown-monitor`, eigene Security Group `urbown-monitor-geneva` **ohne** eingehende Regeln; cloud-init `docker/cloud-init-urbown-monitor.yaml` mit eigenem einmaligem Tailscale-Schlüssel) | **erledigt** | Bestätigung Marc 04.12.2026: SG `urbown-monitor-geneva` ohne Regeln, Instanz ch-gva-2 `standard.micro`, 10 GB, Label `projekt=urbown`, cloud-init mit einmaligem Key (`tag:urbown-monitor`), Arbeitskopie gelöscht. Claude Code 04.12.2026: `tailscale ssh … hostname` → urbown-monitor-geneva, Tags `["tag:urbown-monitor"]`, Online; `cloud-init status: done`; Ubuntu 24.04.5, Kernel 6.8.0-151; RAM 453 MB, Swap 1023 MB, swappiness 10; `sshd -T` permitrootlogin/passwordauthentication no; unattended-upgrades active; UTC. Öffentlich vom PC (IPv4 und IPv6, Adressen nicht im Repository): 22, 80, 443, 3001 alle **zu** (Zeitüberschreitung) |

**Befehle B5/B6 (PowerShell, Marc; Optionen geprüft mit `exo … --help`, CLI 1.106.0):**

```powershell
exo -A urbown2 compute instance create urbown-prod --zone ch-dk-2 --instance-type standard.small --template "Linux Ubuntu 24.04 LTS 64-bit" --disk-size 20 --public-ip dual --security-group urbown-prod-zurich --ssh-key urbown-prod --label projekt=urbown --cloud-init "$env:USERPROFILE\urbown-secrets\cloud-init-urbown.yaml"
exo -A urbown2 compute block-storage create urbown-prod-data --zone ch-dk-2 --size 10 --label projekt=urbown
exo -A urbown2 compute block-storage attach urbown-prod-data urbown-prod --zone ch-dk-2
exo -A urbown2 compute instance show urbown-prod --zone ch-dk-2
```

**Befehle B9 (Überwachungs-Server Genf, PowerShell, Marc):**

Vorher (Tailscale-Admin, Marc): A3b eintragen; Auth-Key erzeugen mit Tag `tag:urbown-monitor`, Reusable **aus**,
Ephemeral **aus**, Ablauf 1 Tag; Key in die Zwischenablage. Arbeitskopie der cloud-init-Datei ohne BOM und mit LF
(PowerShell 5.1 schreibt sonst UTF-8 mit BOM; cloud-init erkennt `#cloud-config` dann nicht):

```powershell
New-Item -ItemType Directory -Force "$env:USERPROFILE\urbown-secrets" | Out-Null
$ci = (Get-Content C:\dev\urbown\docker\cloud-init-urbown-monitor.yaml -Raw).Replace("`r`n", "`n").Replace("__TS_AUTHKEY__", (Get-Clipboard -Raw).Trim())
[IO.File]::WriteAllText("$env:USERPROFILE\urbown-secrets\cloud-init-urbown-monitor.yaml", $ci, [Text.UTF8Encoding]::new($false)); Remove-Variable ci
Select-String -Path "$env:USERPROFILE\urbown-secrets\cloud-init-urbown-monitor.yaml" -Pattern "__TS_AUTHKEY__", "tskey-auth-" | ForEach-Object { $_.Pattern } | Sort-Object -Unique
```

Erwartet als letzte Ausgabe nur `tskey-auth-` (Schlüssel eingesetzt, Platzhalter weg).

```powershell
exo -A urbown2 compute security-group create urbown-monitor-geneva --description "urbown-monitor: keine eingehenden Regeln, Zugang nur ueber Tailscale"
exo -A urbown2 compute instance create urbown-monitor-geneva --zone ch-gva-2 --instance-type standard.micro --template "Linux Ubuntu 24.04 LTS 64-bit" --disk-size 10 --public-ip dual --security-group urbown-monitor-geneva --ssh-key urbown-prod --label projekt=urbown --cloud-init "$env:USERPROFILE\urbown-secrets\cloud-init-urbown-monitor.yaml"
exo -A urbown2 compute instance show urbown-monitor-geneva --zone ch-gva-2
```

(Grösse `standard.micro` = kleinste Instanz laut drivers.one-Runbook vom 19.10.2026; vor dem Anlegen mit `exo -A urbown2 compute instance-type list --zone ch-gva-2` bestätigen.)

**Speicher auf Small (2 GB):** 4 GB Swap aus cloud-init. Der Next.js-Build braucht gut 1 GB; `build-web.sh` prüft vor dem Build, dass mindestens 3,5 GB Swap aktiv und RAM + freier Swap ≥ 2 GB sind, und baut mit begrenztem Node-Speicher (`--max-old-space-size=1536`). `health-push.sh` meldet RAM erst unter 200 MB frei (Small), Swap ab 3 GB belegt.

## Phase C – DNS (Marc, HALT DNS)

`staging`, `app`, `api` je A + AAAA auf `urbown-prod`, **Proxy an**. Bestand (`urbown.com`, `www`, `mannheim`, `demo`, Mail) bleibt.

| Schritt | Stand | Beleg |
|---|---|---|
| C1 `staging`, `app`, `api` je A + AAAA, Proxy an | **erledigt** | 04.12.2026 `Resolve-DnsName … -Server 1.1.1.1`: staging/app/api → 104.21.76.131, 172.67.195.125, 2606:4700:3036::ac43:c37d, 2606:4700:3037::6815:4c83 (Cloudflare, nicht die Server-Adressen) |
| C2 Bestand unverändert | **erledigt** | 04.12.2026: `mannheim.urbown.com` → 217.26.52.6 und 2a00:d70:0:b:2002:0:d91a:3406 (Hostpoint wie vorher) |

## Phase D – Landing auf staging.urbown.com (Claude Code, je Schritt Freigabe)

| Schritt | Inhalt | Prüfung (Beleg) | Stand |
|---|---|---|---|
| **S0** Voraussetzungen | Phase A–C erledigt; Basic-Auth-Passwort, Turnstile- und Resend-Schlüssel in Proton Pass; Freigabe Marc | Checkliste | **erledigt** 04.12.2026: Phase A–C erledigt (A1–A3b, B1–B9 ausser B7 → UB06, C1–C2, siehe oben); Basic-Auth-Passwort, Turnstile, Resend-Schlüssel und Origin-Zertifikat in Proton Pass (Bestätigung Marc); Freigaben je Schritt im Chat |
| **S1** Server-Grundlage | `tailscale ssh ubuntu@urbown-prod "sudo sh -s" < docker/scripts/server-s1.sh`: Volume `/mnt/data` (ext4 nur wenn leer, fstab per UUID, `nofail`), `/mnt/data/urbown` für `ubuntu`; prüft Swap 4 GB / `swappiness` 10, `sshd` nur Schlüssel, unattended-upgrades, UTC | `swapon --show`, `df -h /mnt/data`, `sshd -T`, `cloud-init status --long`, `timedatectl` | **erledigt** 04.12.2026 (Freigabe Marc): `cloud-init status: done`; Volume `/dev/vdb` 10 GiB leer → ext4, fstab `UUID=… /mnt/data ext4 defaults,nofail,noatime 0 2`, `findmnt --verify` 0 errors (1 Warnung zu `/swapfile`, normal); `df -h /mnt/data` 9.8G, 1 %; `/mnt/data/urbown` ubuntu:ubuntu; `swapon` `/swapfile 4G`; swappiness 10; `sshd -T` permitrootlogin/passwordauthentication/kbdinteractiveauthentication no; unattended-upgrades active/enabled; Timezone=UTC, NTPSynchronized=yes; RAM 1963 MB; Ubuntu 24.04.5 LTS, Kernel 6.8.0-151. Zweiter Lauf: «bereits eingehängt», exit 0. Neustart-Test der fstab noch offen (kein Neustart ohne Freigabe) |
| **S2** Docker und Caddy | `tailscale ssh ubuntu@urbown-prod "sudo sh -s" < docker/scripts/server-s2.sh`: Docker aus dem offiziellen Repository (Logs 20 MB × 5), Caddy aus dem offiziellen Repository, systemd-Drop-in `EnvironmentFile=/etc/caddy/caddy.env` (640 root:caddy). Symlink `/etc/caddy/Caddyfile` → `docker/Caddyfile.prod` erst in S6 (Code kommt in S3) | `docker info`, `docker compose version`, `caddy version`, Drop-in aktiv | **erledigt** 04.12.2026 (Freigabe Marc), exit 0: Docker 29.10.1, Log `json-file` (20m × 5 aus `/etc/docker/daemon.json`), Storage overlayfs; Docker Compose v5.8.1; Caddy v2.11.9 active/enabled; `EnvironmentFiles=/etc/caddy/caddy.env`, Datei 640 root:caddy; offene Ports nur 22 (sshd, von der SG gesperrt), 80 (Caddy-Paketkonfiguration, von der SG gesperrt), Caddy-Admin 127.0.0.1:2019, DNS lokal, Tailscale |
| **S2b** Kontrollierter Neustart | `sudo reboot` (Freigabe Marc 04.12.2026), danach Zustand prüfen | **erledigt** 04.12.2026: Neustart 08:49:58 UTC, wieder erreichbar nach ca. 10 s, `uptime -s` 2026-12-04 08:50:04, Kernel 6.8.0-151-generic; `/mnt/data` per fstab eingehängt (`/dev/vdb ext4 rw,noatime`, 9.8G, 1 %), `/mnt/data/urbown` ubuntu:ubuntu; `/swapfile` 4G aktiv, swappiness 10; tailscaled active, `Online: true`, `BackendState: Running`; docker active/enabled (29.10.1); caddy active/enabled mit Paket-Caddyfile (Symlink auf `Caddyfile.prod` folgt in S6); `systemctl --failed` 0 Units | **erledigt** |
| **S3** Code | `bash docker/scripts/deploy-push.sh` (PC) nach `/mnt/data/urbown` | Commit auf dem Server = `origin/main` | **erledigt** 04.12.2026 (Freigabe Marc): `deploy-push.sh` → «Bundle main @ acda566, 8160 KB, SHA-256 bceb86391d86…», «Server auf acda56629d9c…», exit 0; Server `git rev-parse HEAD` = `origin/main` (acda566), `git status --porcelain` 0 Zeilen, 0 `.env`-Dateien, Bundle in /tmp gelöscht |
| **S4** Werte | `sh scripts/prod-env-init.sh`; Marc: `prod-env-set.sh RESEND_API_KEY ../web/.env.production`, `… TURNSTILE_SECRET_KEY …`, `… NEXT_PUBLIC_TURNSTILE_SITE_KEY …`, `… HEALTH_PUSH_URL` (S8b) | je Wert Länge und Fingerabdruck; kein CR; `SITE_INDEXABLE` und `TURNSTILE_ALLOW_TEST_KEYS` **nicht** gesetzt | **erledigt** 04.12.2026 (Freigabe Marc): `prod-env-init.sh` (Claude Code) → `docker/.env`, `web/.env.production` je 600 ubuntu:ubuntu, von git ignoriert, `git status` 0. Marc per Zwischenablage: `RESEND_API_KEY` Länge 36 / 73cc5c2018f6, `TURNSTILE_SECRET_KEY` 35 / 1d0d7f8f2638, `NEXT_PUBLIC_TURNSTILE_SITE_KEY` 24 / 34108e9df354, Basic-Auth 25 Zeichen (ein erster Turnstile-Versuch mit 43 Zeichen vom Skript abgelehnt, nichts geändert). Gegenprüfung auf dem Server (ohne Werte): Länge und Fingerabdruck aller drei gleich; CR 0 in beiden Dateien; leer nur `ENABLE_STYLEGUIDE` (gewollt) und `HEALTH_PUSH_URL` (S8b); `SITE_INDEXABLE`/`TURNSTILE_ALLOW_TEST_KEYS` 0×; `/etc/caddy/caddy.env` 640 root:caddy, CR 0, 1 Zeile `STAGING_BASIC_AUTH_HASH` (bcrypt `$2a$`, 60 Zeichen) |
| **S5** Origin-Zertifikat | Marc: Cloudflare → Origin Server, `urbown.com` + `*.urbown.com`, 15 Jahre; `put-origin-cert.sh cert` / `key` | Subject, Ablauf, «Schlüssel passt zum Zertifikat.» | **erledigt** 04.12.2026: Marc (Cloudflare, RSA 2048, 15 Jahre, Ablage Proton Pass, Hilfsdateien auf dem PC gelöscht) mit `put-origin-cert.sh cert`/`key`. Prüfung Claude Code (Freigabe Marc): Subject `CN = CloudFlare Origin Certificate`, Issuer CloudFlare Origin SSL Certificate Authority, gültig 2026-12-04 bis **2041-11-30**, SAN `DNS:*.urbown.com,DNS:urbown.com`; Dateien 640 root:caddy, CR 0; öffentlicher Schlüssel von Zertifikat und Key gleich. **Befund:** Verzeichnis `/etc/caddy/certs` 700 root:root → Benutzer `caddy` kann nicht lesen (Fehler in `put-origin-cert.sh`, `umask 077` auch für `mkdir`). Skript korrigiert (750 root:caddy, Lesetest als `caddy`), 36 Skript-Tests PASS; Korrektur auf dem Server als erster Teil von S6 |
| **S6** Web und Caddy | Paket-Caddyfile → `/etc/caddy/Caddyfile.paket`, `ln -s /mnt/data/urbown/docker/Caddyfile.prod /etc/caddy/Caddyfile`; `caddy validate` **als Benutzer caddy** (`sudo -u caddy …`); `sh scripts/build-web.sh`; Marc: `set-basic-auth.sh`; `caddy validate`, `systemctl reload caddy` | `healthy`, 0 `.env` im Image, Port 127.0.0.1:3000, `Valid configuration` | **erledigt** 04.12.2026 (Freigabe Marc): `deploy-push.sh` → Server auf 7e110f2; `/etc/caddy/certs` 750 root:caddy, Lesetest als `caddy` ok; `build-web.sh` vorher RAM+freier Swap 5654 MB, Swap 4095 MB → «Build ok in 69 s», «web healthy; 0 .env im Image; Port 127.0.0.1:3000»; Symlink gesetzt, Sicherung `Caddyfile.paket`, `Valid configuration`. **Erster Reload abgelehnt** (Caddy lief mit alter Konfiguration weiter): `validate` als root hatte `/var/log/caddy/staging-access.log` root:root 600 angelegt, Dienst (User caddy) «permission denied» → Datei caddy:caddy, `reload ok`, caddy active. Intern (`--resolve …:127.0.0.1`): `/` und `/staedte` 401, `www-authenticate: Basic`, `x-robots-tag: noindex, nofollow`, Origin-Zertifikat bis 2041-11-30, `127.0.0.1:3000` 200. Lauschend: 443, 80 (Umleitung, SG zu), 3000 nur 127.0.0.1. Von aussen über Cloudflare (`Server: cloudflare`, CF-RAY ZRH): `/`, `/staedte`, `/robots.txt` 401, `x-robots-tag` vorhanden, `http://` → 301 `https://`. Warnungen im Log: OCSP-Stapling für Origin-Zertifikat nicht möglich (normal). `set-basic-auth.sh` prüft seither als `caddy` (`runuser`) |
| **S7** Prüfen von aussen | ohne Passwort 401; mit Passwort alle 11 Routen 200, `/downloads/*` mit Kopfzeilen; `X-Robots-Tag` überall; Server-IP direkt ohne Antwort (IPv4/IPv6); Caddy-Log `client_ip` = echte IP; Kontaktformular → Mail mit `dkim=pass` (**Marc**); Rate-Limit (`ratelimit_test.mjs` mit `BASIC_AUTH`); Lighthouse Start und `/staedte` (FCP/LCP) | Ausgaben hier | **erledigt** 04.12.2026 (Freigabe Marc «Ja los», Variante b: eine Testmail). **Ohne Passwort:** 11 Pfade über Cloudflare alle 401. **Mit Passwort** (Benutzervariable, geprüft nur Länge 32 und Präfix `urbown:`): `/`, `/eigentuemer`, `/staedte`, `/funktionen`, `/preise`, `/netzwerke`, `/kontakt`, `/kontakt/demo`, `/impressum`, `/datenschutz`, `/agb` je 200 und genau 1 h1; `/robots.txt`, `/sitemap.xml` 200; `/gibt-es-nicht` 404; falsches Passwort 401. **Downloads:** Infopaket, Beschlussvorlage, AV-Entwurf (PDF `inline`, DOCX `attachment`, richtige Content-Types) je 200, alle `X-Robots-Tag: noindex, nofollow`. **Befunde:** (1) `X-Robots-Tag` doppelt (Caddy + Next.js) → Caddy `header_down -X-Robots-Tag`; (2) HSTS fehlte (UB03: «HSTS setzt später Caddy») → `Strict-Transport-Security: max-age=31536000` (Entscheid 41); beides lokal mit caddy 2.11.9 geprüft (401 und 200 je genau einmal), `Valid configuration`; **auf dem Server erst nach Freigabe** (deploy-push + validate als caddy + reload); (3) `Cache-Control` der Downloads kommt als `max-age=14400` statt 3600: Cloudflare «Browser Cache TTL» überschreibt (Frage an Marc). **Weitere Sicherheits-Kopfzeilen:** CSP, `nosniff`, `strict-origin-when-cross-origin`, Permissions-Policy, `X-Frame-Options: DENY` vorhanden. **Server direkt:** IPv4 443/80 keine Antwort, IPv6 alle Ports zu (B8). **Caddy-Log:** `client_ip` = echte Besucher-IP (14 × eigene IP, nie Cloudflare). **Lighthouse mobil** über Cloudflare (`LH_BASE=… node tests/lighthouse/run.mjs`): `/` 95 / 100 / 100 / SEO 61, FCP 1,1 s, LCP 1,1 s, TBT 261 ms, CLS 0,00; `/staedte` 95 / 100 / 100 / SEO 61, FCP 1,1 s, LCP 1,1 s, TBT 268 ms, CLS 0,00 (SEO tief wegen noindex, gewollt); Berichte ohne Authorization. **Kontaktformular:** Browser ohne Fenster erhält kein Turnstile-Token (30 s) → nicht abgesendet, keine Mail; Testmail von Marc im Browser abgesendet, **erledigt** (Bestätigung Marc 04.12.2026 14:28): angekommen bei info@urbown.com, Authentication-Results Hostpoint `spf=pass` (rsend.urbown.com), `dkim=pass header.d=urbown.com header.s=resend`, `dmarc=pass header.from=urbown.com`; Versand über eu-west-1.amazonses.com (Resend Irland); SpamAssassin -0.2 (kein Spam); From `urbown <no-reply@urbown.com>`, Reply-To = Formular-Adresse. Rate-Limit auf Staging nicht getestet (Entscheid Marc), Beleg lokal F1 (`ratelimit_test.mjs` PASS) **Nachtrag 04.12.2026:** Befunde (1) und (2) auf dem Server (Freigabe Marc; Server 8204331, validate als caddy, reload ok): `/`, `/staedte`, `/gibt-es-nicht` ohne/mit Passwort X-Robots-Tag 1×, HSTS 1×. (4) **Cloudflare-Cache umging Basic-Auth:** nach der Prüfung mit Passwort lieferte Cloudflare alle 5 Downloads ohne Passwort mit 200 (`cf-cache-status: HIT`, Age ~430 s; Ursache `Cache-Control: public` der App). Behebung: Caddy `Cloudflare-CDN-Cache-Control: no-store` auf Staging (Freigabe Marc, Server 67cb7e1, reload ok), Marc: Purge Everything. Nachprüfung je Pfad ohne → mit → ohne Passwort: alle 5 Downloads 401 / 200 / 401, `cf-cache-status: BYPASS`, `/` und `/staedte` 401 / 200 / 401 `DYNAMIC`, X-Robots-Tag und HSTS je 1× → PASS. (3) Marc: Cloudflare Browser Cache TTL «Respect Existing Headers» → Downloads `Cache-Control: public, max-age=3600` |
| **S8a** Uptime Kuma auf `urbown-monitor-geneva` | `tailscale ssh ubuntu@urbown-monitor-geneva "sudo sh -s" < docker/scripts/server-s8a.sh`: Docker (offizielles Repository), `louislam/uptime-kuma:2.5.13-slim` (fest, SQLite, `mem_limit` 300m), nur `127.0.0.1:3001`, Daten `/opt/kuma/data`; `tailscale serve --bg --tcp 3001 tcp://127.0.0.1:3001`; Admin-Konto mit 2FA legt Marc an | Tailnet `urbown-monitor-geneva:3001` erreichbar, öffentlich 3001 zu (IPv4/IPv6); 2FA aktiv (**wartet auf Marc**) | **erledigt** 04.12.2026 (Freigabe Marc): exit 0; Docker 29.10.1 json-file; Kuma 2.5.13-slim, Digest `sha256:4028be66c425…`, `healthy`; nur `127.0.0.1:3001`; `tailscale serve` «tailnet only» TCP 3001; PC und `urbown-prod` → `http://urbown-monitor-geneva:3001/` 302; öffentlich 22/80/443/3001 IPv4/IPv6 zu; RAM frei 238 MB von 453, Kuma 92 MiB. Marc: SQLite, Admin mit 2FA (Passwort in Proton Pass), Benachrichtigung per E-Mail |
| **S8b** Überwachung | Cron `health-push.sh` auf `urbown-prod` alle 5 Min. (Push über das Tailnet an `urbown-monitor-geneva:3001`); Kuma-Monitore «urbown staging» (401), «urbown kurztest» (302, ohne Folgen), «urbown Server» (Push) | `HEALTH_DRY=1` → `up ok,swap_…`; Kuma grün (**wartet auf Marc**) | **erledigt** 04.12.2026 (Freigabe Marc): Monitore von Marc («urbown staging» 401/60 s, «urbown kurztest» 302 ohne Weiterleitung/300 s, «urbown Server» Push 360 s, Retries 1, alle mit Benachrichtigung). `HEALTH_PUSH_URL` Länge 98 / 6f27b5734c77 (Server gleich, CR 0, Präfix `http://urbown-monitor-geneva:3001/api/push/`). Befund im ersten Probelauf (`down keine_container`: `docker compose ps` ohne NEXT_PUBLIC_*-Werte) → 8af1d79 Compose-Label; Server auf 3c13807; Probelauf `up ok,swap_57MB`; echter Push 14:08:16 UTC; Kuma-Datenbank (nur lesend): «urbown Server» UP «ok,swap_57MB» 14:08:16.909, «urbown staging» UP «401 - Unauthorized», «urbown kurztest» UP «302 - Found». `/etc/cron.d/urbown-health` 644 root:root, `*/5`; Cron-Lauf 14:10:01 (syslog `CMD (sh …/health-push.sh …)`) → Herzschlag 2 UP 14:10:01.927 |
| **S9** Abschluss | Tabelle mit Belegen, Commit, Bericht | – | **erledigt** 04.12.2026: Tabelle S0–S8b mit Belegen; Befunde unterwegs behoben und unter «Lehren aus urbown» festgehalten (sshd-Socket S1, Rechte `/etc/caddy/certs` S5, `caddy validate` als root S6, HSTS/X-Robots-Tag und Cloudflare-Cache auf Staging S7, `health-push` S8b); Bericht an Marc im Chat; Stand im Übergabedokument |

## Rollback

- Seite weg: `staging`-Einträge in Cloudflare löschen (Marc) oder `docker compose -f compose.prod.yml stop web`.
- Code zurück: vorherigen Commit auf `main` pushen (kein Force-Push), `deploy-push.sh`, `build-web.sh`.
- Server ohne Daten (Block 3): Neuaufbau jederzeit möglich. Kein Einfluss auf urbown.com, Mail oder Mannheim.

## Updates danach

Commit → Push → **Freigabe Marc** → `bash docker/scripts/deploy-push.sh` (PC) → auf dem Server `cd /mnt/data/urbown/docker && sh scripts/build-web.sh` → bei Änderungen am Caddyfile `sudo -u caddy caddy validate --config /etc/caddy/Caddyfile --envfile /etc/caddy/caddy.env && sudo systemctl reload caddy` → Rauchtest (401 ohne Passwort, 200 mit, `/staedte`, Kontaktformular). Kein automatisches Deployment.

## Lehren aus drivers.one (verbindlich, UB05 Abschnitt 6)

Schutz-Trigger von Anfang an · Grenzen je Speicherbereich · Werte nur per Zwischenablage-Skript (kein nano, CR entfernt, nur Länge/Fingerabdruck) · Turnstile Site Key ≠ Secret (35 Zeichen) · Swap-Alarm erst ab 3 GB · `.env` nie im Next.js-Image · Einzelnachweis je Zeile.

## Lehren aus urbown (UB05 F2/F3)

- `/etc/caddy/certs` braucht 750 root:caddy (nicht 700): `umask 077` gilt auch für `mkdir` (S5, 04.12.2026).
- `caddy validate` nie als root: legt fehlende Logdateien root:root 600 an, danach scheitert der Reload mit «permission denied». Immer `sudo -u caddy caddy validate …` (S6, 04.12.2026).
- Staging hinter Basic-Auth: Cloudflare speichert Antworten mit `Cache-Control: public` auch bei Anfragen mit `Authorization` und liefert sie danach ohne Passwort aus. Auf Staging immer `Cloudflare-CDN-Cache-Control: no-store` (S7, 04.12.2026).
- `health-push.sh` nie über `docker compose ps`: Compose löst dafür `compose.prod.yml` auf und bricht ohne die NEXT_PUBLIC_*-Build-Werte ab (fälschlich «keine_container»). Container über das Label `com.docker.compose.project=urbown` zählen (S8b, 04.12.2026).
- Ubuntu 24.04 startet `ssh` per Socket: `/run/sshd` fehlt bis zur ersten Verbindung, `sshd -T` braucht es (S1, 04.12.2026).
