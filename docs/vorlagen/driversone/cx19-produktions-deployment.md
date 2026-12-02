<!-- Kopie aus ixio-ag/driversone (Commit 48f2d20, 02.12.2026) als Vorlage für urbown. Server-, Tailnet- und Client-IP-Adressen durch Platzhalter ersetzt. -->
# CX19 — Produktions-Deployment, Version 3 (Runbook)

**Status:** Vom Begleit-Chat freigegeben (02.10.2026). Stand 06.10.2026: Schritte 1–5 erledigt
(DNS-Vorbereitung nur in der noch inaktiven Cloudflare-Zone). **Exoscale: vorbereitet, Anlage
pausiert** (siehe unten). Keine Exoscale-Instanz angelegt, Nameserver unverändert bei Hostpoint.

**Stand 19.10.2026 (Anlage durchgeführt, Kosten von Marc freigegeben, ca. 55 EUR/Monat):**

| Schritt | Stand | Beleg |
|---|---|---|
| 8 Zürich | **erledigt.** `driversone-prod-zurich`, `ch-dk-2`, `standard.medium`, 50 GiB, IPv4 <IPv4 Zürich>, IPv6 <IPv6 Zürich>, nur SG `driversone-prod-zurich`, Key `driversone-prod`. Volume `driversone-prod-data` 100 GiB, ext4 unter `/mnt/data` (fstab per UUID, `nofail`). Tailscale `<Tailnet-IP>`, `tagged-devices`. Swap 4 GB (Cloud-Init), `swappiness` 10. | `exo compute instance create … --public-ip dual` (CLI 1.99 kennt kein `--ipv6` mehr), `swapon --show`, `df -h /mnt/data` |
| 8 Härtung | OpenSSH nur mit Schlüssel, kein Root-Login (`/etc/ssh/sshd_config.d/00-driversone.conf`, auch in beiden Cloud-Init-Vorlagen). OpenSSH bleibt als Notfallweg (kurze SG-Freigabe 22 nur für die eigene IP). Das von Exoscale gesetzte Passwort von `ubuntu` bleibt für die Web-Konsole. | `sshd -T`: `passwordauthentication no`, `permitrootlogin no` |
| 8 von aussen | IPv4 (PC) und IPv6 (von Genf): 22, 80, 443, 3000, 5432, 6543, 8000, 8443 zu. | TCP-Tests 19.10.2026 |
| 9 Genf | **erledigt.** `driversone-monitor-geneva`, `ch-gva-2`, Micro, 10 GiB, IPv4 <IPv4 Genf>, IPv6 <IPv6 Genf>, Tailscale `<Tailnet-IP>`, Swap 1 GB. Bucket `driversone-backup-gva` privat (anonym 403). Uptime Kuma `louislam/uptime-kuma:1.23.17` unter `/opt/kuma`, nur `127.0.0.1:3001`, ins Tailnet per `tailscale serve --tcp=3001`; Admin mit 2FA (Marc). | Tailnet 302, öffentlich 3001 zu (IPv4/IPv6) |
| Docker | 29.9.1, Compose v5.6.0 auf beiden Servern (offizielles Repo), Logs json-file 20 MB × 5. | `docker info` |
| 10 | **erledigt.** Alle veröffentlichten Ports an `127.0.0.1` (Kong 8000/8443, Supavisor 5432/6543, web 3000); Kuma läuft in Zürich nicht (`profiles: ["local-only"]`). | `docker compose config` → Ports |
| 11 | Caddy v2.11.7 auf dem Host (offizielles Repo), `/etc/caddy/Caddyfile` → Symlink auf `docker/Caddyfile.prod`; Basic-Auth-Hash aus `/etc/caddy/caddy.env` (systemd-Drop-in). **Wartet auf Marc:** Origin-Zertifikat nach `/etc/caddy/certs/`, Beta-Passwort. Dienst bis dahin aus. | `systemctl show caddy -p EnvironmentFiles` |
| 12 | Kong: festes Docker-Netz `172.30.0.0/24`, `KONG_TRUSTED_IPS=172.30.0.1/32` (Host-Caddy). Test: `X-Forwarded-For: 203.0.113.7` vom Gateway → Kong-Log `203.0.113.7`; gefälschter Header aus einem Container → Log zeigt die Container-IP `172.30.0.14`. GoTrue: `GOTRUE_RATE_LIMIT_HEADER=X-Real-IP` (Option `RateLimitHeader` im gepinnten Binary v2.189.0 vorhanden). Kette über Cloudflare/Caddy: nach dem DNS-Schritt prüfen. | Kong-Access-Log |
| 13 | Entscheid fällig: Ban per iptables wirkt hinter Cloudflare nicht (Quelle ist immer Cloudflare). Weg: Fail2ban liest `client_ip` aus dem Caddy-Log, Aktion = Cloudflare-Sperrregel per API-Token (Marc). Nach dem DNS-Schritt. | |
| 14 | **erledigt** mit `docker/scripts/prod-first-start.sh`. **Korrektur:** `auth` muss mit `db`/`storage` starten, sonst fehlt `auth.jwt()` für Migration 0042. 69/69 Migrationen; 52 Tabellen, RLS überall an, 143 Policies, 12 Cron-Jobs (gleiche Liste wie lokal), 6 Buckets; die 9 Beispiel-Inserate aus 0004 entfernt (0 Inserate, 0 Konten). | Skriptausgabe, Abgleich lokal/prod |
| 15 | `docker/.env` und `web/.env.production` mit `docker/scripts/prod-env-init.sh` (Werte nie ausgegeben, Rechte 600). Anbieter-Schlüssel setzt Marc mit `prod-env-set.sh NAME`. Web-Container (`web` in `docker-compose.prod.yml`) mit Build-Secret, noch nicht gebaut. **Kein Deploy-Key** (siehe „Deploy-Weg“). | Skriptausgabe |
| 16 | unattended-upgrades aktiv, Docker-Logrotation, Images gepinnt (gezogen 19.10.2026). | |
| Neustart | Kontrolliert am 19.10.2026 (Kernel 6.8.0-139 → 6.8.0-147 aus unattended-upgrades): Swap, `/mnt/data`, Tailscale, Docker und alle 12 Dienste kamen automatisch zurück, alle Healthchecks grün; Datenbank → Functions danach 200 (`fetch-fx-rates`, 816 Kurse). | `uptime -s`, `uname -r`, `docker compose ps` |
| Entscheide 19.10. | Telefon-Registrierung aus (`GOTRUE_EXTERNAL_PHONE_ENABLED`/`GOTRUE_SMS_AUTOCONFIRM` fest `false` in `docker-compose.yml`, lokal = Produktion; Test: öffentliche Registrierung 400 „Phone signups are disabled“, Admin-Anlage weiter 200). Google Maps und Sentry für Web/Functions entfernt (nirgends verwendet). | |
| Werte von Marc | nur über die Zwischenablage, je ein Befehl, ohne interaktive Sitzung: `put-origin-cert.sh cert|key`, `set-beta-password.sh`, `prod-env-set.sh NAME` (Befehle im Kopf der Skripte). Grund: Eine offene `nano`-Sitzung hat am 19.10. alle folgenden Eingaben verschluckt. | |
| DNS (HALT, Marc 19.10.) | **erledigt.** `api`/`beta` A+AAAA auf Zürich, Proxy an; SSL/TLS „Full (strict)“; Wildcard, `drivers.one`, `www`, Mail unverändert. Von aussen: `beta` öffentliche Pfade 200, sonst 401, `noindex`; `api` 401 ohne Key; Edge-Zertifikat Let's Encrypt (Universal SSL); WordPress 200 ohne Cloudflare; MX/SPF/DKIM/DMARC/`send` unverändert. | `curl`, `nslookup` 19.10.2026 |
| 12 über Cloudflare | **erledigt.** Caddy `remote_ip` = Cloudflare (162.158.x), `client_ip` = echte IP (<echte Client-IP>), Kong-Log = echte IP. | Caddy-JSON-Log, Kong-Log |
| `INTERNAL_FUNCTIONS_SECRET` | nach DNS neu erzeugt (`rotate-secret.sh`, ohne Anzeige): Datenbank = Web = `.env`, neu angenommen, alt 401; Web-Container neu erstellt; Sicherungen gelöscht. | Skriptausgabe |
| 13 | Filter `docker/fail2ban/` (Fehl-Logins `api` 400, Basic Auth `beta` 401) aus dem Caddy-Log, Aktion `cloudflare-token` (Sperre als Cloudflare-IP-Regel). Test: echte IP erkannt, untergeschobene IP im Header ignoriert, 200 nicht gezählt. **Wartet auf Marc:** API-Token, dann `sudo sh scripts/fail2ban-install.sh <Zone-ID>`. | `fail2ban-regex` |
| 17 | restic 0.17.3 (offizielles Binary, SHA-256 geprüft), `RESTIC_REPOSITORY` gesetzt, `RESTIC_PASSWORD` erzeugt (nicht angezeigt), `restic-cron.sh`. **Wartet auf Marc:** IAM-Schlüssel nur für den Bucket, Passwort in Proton Pass. | |
| 23 | `health-push.sh` alle 5 min (Cron aktiv): Function-Warteschlange, Kursalter, Platte, RAM/Swap, Container, Caddy; Testlauf `up ok`. **Wartet auf Marc:** Kuma-Monitore und Push-URLs. | |
| Web/Stripe | Web-Image ohne `.env` (Next.js kopiert sie sonst in `standalone`; jetzt im Build gelöscht, Cache/alte Images gelöscht). Website braucht keinen Publishable Key (entfernt). Stripe Test-Secret gesetzt; Live-Schlüssel vom Setz-Skript ohne `ALLOW_LIVE=1` abgelehnt. | |
| 13 aktiv (19.10.) | Fail2ban läuft (`driversone-auth`, `driversone-beta-auth`), Token nur für Zone `drivers.one`/Firewall Services, nur Server-IPs. Ende-zu-Ende-Test mit 203.0.113.9: Sperre als Cloudflare-Regel `block` angelegt, Aufhebung entfernt sie (0). **Fix:** Notiz ohne Leerzeichen (`fail2ban-driversone`), sonst findet das mitgelieferte Unban die Regel nie. | Cloudflare-API vor/nach |
| 17 aktiv (19.10.) | Repository `82190e4b98` in Genf, Backups 1 MiB; Cron täglich 03:30 UTC. Ausschluss echt geprüft: Test-Foto in `listing-photos` im Snapshot, Test-Ausweis in `verification-documents` nicht (danach beides und der Test-Snapshot entfernt). | `restic ls` |
| 18 aktiv (19.10.) | `restic-restore-test.sh` monatlich (1., 04:30 UTC), erster Lauf grün; Fund: `auth`/`storage`-Schema des frischen Images vor dem Laden entfernen. | Skriptausgabe |
| Stripe-Webhook | Sandbox-Ziel `https://api.drivers.one/functions/v1/stripe-webhook` (Marc). Test: falsche Signatur 400 „Invalid signature“, mit dem gesetzten Secret signiertes Testereignis 200 `{"received":true}`. | `curl` |
| 23 aktiv (19.10.) | Kuma (Genf) mit 5 Monitoren, alle grün (Kuma-Datenbank, letzter Status je Monitor, 19.10. 13:47 UTC): „beta AGB“ http 200, „API“ http 401, „Server Zürich“ Push `ok` (Cron alle 5 min, Intervall 600 s), „Backup“ Push `ok` (Intervall 90 000 s), „Restore-Test“ Push (Intervall 2 073 600 s) mit Snapshot `534d1991`. Push-URLs in `docker/.env` (Token, nicht im Repo). **Fix:** `restic-backup.sh` entfernt die Abfrage, die Kuma an die angezeigte Push-URL hängt (`c739135`). | Kuma-DB, Skriptausgaben |
| Superadmin (19.10.) | Marc registriert (Unternehmen, Mail bestätigt). Zeile in `admin_profiles` mit `is_superadmin = true` angelegt (das dokumentierte `update` hätte nichts geändert, Konzept CX20 Abschnitt 12 korrigiert); Bereiche leer. Simulation: `is_superadmin()` aal2 `true`, aal1 `false`. 2FA richtet Marc beim nächsten Login ein. | `psql` |
| Design a–d (20.10.) | `9915b9c` per `deploy-push.sh`, Web neu gebaut als `ubuntu` („Build ok in 63 s“, web healthy, Image 09:08 UTC, 0 `.env` im Image). Im Container: Auge-Knopf in `/anmelden`, `/registrieren`, `/login` je 1×, Link `/clubs` 2×. `generate_username()` auf der Produktion identisch zu lokal (md5 `88e9449d…`), Gmail-Plus-Muster ergeben gültige Namen. Keine Migration, Functions unverändert. | `build-web.sh`, `wget`, `psql` |
| Benutzername (20.10.) | `c03dee3` per `deploy-push.sh`; vorher Backup (Snapshot `8de7573c`, `restic check` ohne Fehler); Migration 0072 eingespielt (`UPDATE 1`: Marcs Konto umbenannt). Prüfungen: Benutzernamen mit Teil vor dem @ der eigenen Mailadresse **0** (unabhängige Abfrage und Prüffunktion); 1 von 1 Konten im Format `d1-xxxxxx`; `generate_username` anon/authenticated `f`, service_role `t`, Aufruf als anon „permission denied“; Probe-Konto `pruefung.marc+mem@gmail.com` in zurückgerollter Transaktion → `d1-…`, verrät Mail `f`, danach 0 Zeilen; Trigger `profiles_guard_username` aktiv. Web neu gebaut als `ubuntu` („Build ok in 64 s“, healthy, Image 09:35 UTC, Hinweistext und Fehlermeldung im Build, 0 `.env`). | `psql`, `build-web.sh` |
| 20 Mail-Abläufe (20.10.) | **Testkonten:** 9 Plus-Gmail-Konten (mem, ver, ver2, pbc, appabo, firma, adm, sales, legacy) einzeln geprüft: bestätigt, Stufe/Konto-Typ/Bereiche wie Rolle, d1-Namen ohne Mailbezug, 0 Einträge in `private.function_calls`. **Sandbox:** genau 1 Eintrag = APP-ABO. **E2 (MEM):** 11:55 eine Anfrage an eine nicht vorhandene Adresse (200 ohne Mail, keine Konto-Aufzählung); 12:00:53 `user_recovery_requested` +mem → `auth-email-hook` (function_calls #5, done, 200 = Resend angenommen) → 12:01:21 `/verify` 303, `user_updated_password`, Anmeldung. Beobachtung: Edge-Runtime meldet danach „wall clock duration warning / early termination“ für das Isolat (nach der Antwort, Mail zugestellt). | Auth-/Functions-Log, `psql` |
| 20 Legacy (20.10.) | +legacy: 12:28:23 Anmeldeversuch (`/token` 400) → `/recover` 200, Audit `user_recovery_requested`, `legacy_migration_sent_at` gesetzt, `check-legacy-migration` 200, function_calls #6 `auth-email-hook` done/200 → 12:30:37 Link (`/verify` 303, Anmeldung) → 12:31:16 `user_updated_password`. Zweiter Fehlversuch 12:31:36 (`/token` 400, `check-legacy-migration` 200): **kein** `/recover`, kein Eintrag #7, `legacy_migration_sent_at` unverändert 12:28:23. | Audit-Log, Kong-Log, `psql` |
| 20 Partner (20.10.) | Marc (Superadmin) legt 12:41:47 „Testpartner AG“ an: `create-partner-user` 200, Konto `2153adf9` bestätigt, `partners`-Eintrag verknüpft (`profiles.partner_id`), angelegt von Marc, keine Admin-Rechte, d1-Name ohne Mailbezug; `/recover` 200 → function_calls #7 `auth-email-hook` recovery done/200 (12:41:50); 12:42:21 Link (`/verify` 303), 12:43:45 Passwort gesetzt, 12:44:24 Anmeldung, Partner-Bereich sichtbar (Marc). | Audit-/Kong-Log, `psql` |
| 21/KI-Suche (20.10.) | 12:47:26 `ai-search` 403 `turnstile_failed`: `TURNSTILE_SECRET_KEY` in `docker/.env` war der **Site Key** (beide Länge 24, Fingerabdruck `0b290f4764`; Cloudflare `invalid-input-secret`). Marc trägt den Secret Key per neuem `scripts/set-env-secret.sh` ein (PowerShell 5.1 entfernt innere Anführungszeichen, daher Skript statt Inline-sed); `docker compose up -d functions`; im Container Länge 35, Fingerabdruck `e2818f867a`, Cloudflare-Gegenprobe `invalid-input-response` (Secret gültig). 13:12:23 `ai-search` **200**, Marc: Weiterleitung `/kaufen?hersteller=Porsche&modell=911&preis_bis=200000&getriebe=Handschaltung`, „keine Treffer“ (noch keine Inserate). `private.ai_search_usage` 20.10.: **1** (Limit `AI_SEARCH_DAILY_LIMIT` = 300; der abgelehnte Versuch zählt nicht). Function-Protokoll seit Neustart ohne Fehler. | Kong-/Functions-Log, `psql`, siteverify |
| Functions/E8 (20.10.) | `1057f67`: **`forceCreate: true`** in `volumes/functions/main/index.ts` (ein Worker pro Anfrage). Grund, lokal mit Edge-Runtime v1.74.0 nachgestellt: wiederverwendete Worker enden nach 60 s Lebensdauer und brechen laufende Anfragen ab (`wall clock duration reached (in_flight_req_exists = true)`, `cancelled by supervisor`; Überlappung A 30 s + B 45 s → B nach 35 s HTTP 500). Mit forceCreate lokal A/B 200, 55 s einzeln 200, 0 cancelled; Function-API-Tests grün. Produktion: `docker compose restart functions` 12:57:50 UTC, healthy; 3 parallele Aufrufe → 3× `serving the request`, je 403 wie erwartet (ohne Turnstile-Token), warm 0,61–0,85 s; 0× `cancelled by supervisor`; KI-Zähler unverändert. **E8 im Admin-Login:** `/login/2fa` schickt nach der Einrichtung E8 (Test `admin2fa_e8_test.js` 4/4, lokal unterdrückt); Web neu gebaut („Build ok in 62 s“, healthy, 0 `.env`). | Functions-Log, Tests |
| Sales-Kundenliste (21.10.) | `7518374`: Migration **0073** (`sales_customers` ohne Werbepartner-Logins) nach restic-Backup (Prüfung „no errors were found“), Web neu gebaut („Build ok in 63 s“, healthy, Image 08:48:51 UTC). Lesend als Superadmin (aal2, `read only`, rollback): 7 Kunden, alle „nicht zugeordnet“, PARTNER nicht mehr dabei; „Alle Kunden“ im Build. Vorher geprüft: alle `sales_owner_id` leer, Partner „Testpartner AG“ ohne Zuordnung, 0 Provisionen, 0 Einträge im Zuordnungsprotokoll. **2FA ADM/SALES (gleicher Tag):** kein Anmeldeversuch von ADM/SALES hat GoTrue erreicht (heute nur `marc.klein@ixio.ch` 08:06/08:08 UTC mit Code-Eingabe); `mfa.enroll` mit temporärem Admin gegen api.drivers.one → 200, QR-SVG + Schlüssel 32 Zeichen; keine CSP auf `/login/2fa`; ADM/SALES 0 Faktoren. | Kong/GoTrue-Log, SQL |
| Team-Einladung (21.10.) | Befund: Einladung `df99a7b5` für +team (08:43:43 UTC) wurde 08:44:44 von **PARTNER** angenommen (im Browser noch angemeldet); PARTNER dadurch `employee` von FIRMA, `account_type` unternehmen; +team nie registriert. `9680bd6`: Migration **0074** (Annahme nur mit eingeladener Adresse, `invite_email_mismatch`; Vorschau mit maskierter Adresse und `for_me`), Einladungsseite mit Hinweis + „Abmelden“, „Anmelden“ mit `next` zurück zur Einladung; Test 9/9. Produktion nach restic-Backup („no errors were found“): 0074 eingespielt, Web gebaut („Build ok in 71 s“, healthy, 10:58:53 UTC). **Rücksetzung** (Freigabe Marc, nach restic-Backup): `UPDATE 1` PARTNER → privatperson, ohne Team; `UPDATE 1` Einladung `df99a7b5` → pending; Teammitglieder gesamt 0; Vorschau als anon: Testfirma AG, pending. **2FA-Reset ADM:** `mfa_reset_log` #1 10:51:20 UTC, 1 Faktor entfernt, Mail #10 E8 done/200; neuer Faktor `2b1c9a2f` verified 10:52:16, E8 10:52:18 (200); alter Faktor `85e19d4d` 0 Zeilen; beide Mails im Posteingang (Marc). | Kong/GoTrue-Log, SQL, Test |
| Anmelden/Einladung (21.10.) | Befund 11:14–11:18 UTC: +team registriert (11:13:49) und bestätigt (11:14:19), E1 #12 done/200; Einladungsseite danach nie geladen (letztes `get_company_invite_preview` 11:11:27), kein `accept_company_invite` → Einladung blieb `pending`. Ursache: `/auth/callback` führte fest nach `/konto/sicherheit`. Login FIRMA 11:16:33 `/token` 200 und `profiles` 200, Server rendert `/konto`, danach keine Browser-Anfrage mehr (Navigation im Client nie abgeschlossen; kein Rate-Limit, kein Serverfehler; lokal nicht nachstellbar). Zweiter Login 11:18:17 war **+team**, nicht FIRMA. `9a13390`: `/anmelden` verlässt die Seite per Seitenaufruf, Meldungen bei 429 / ohne Verbindung; „Registrieren“ trägt `next` durch den Bestätigungslink (`/auth/callback?next=`, GoTrue-Allowlist `…/auth/callback**` passt). Tests 11/11 (dev + Production-Build), Einladung 9/9, Vorlaunch 25/25. Web gebaut („Build ok in 66 s“, healthy, 11:30:37 UTC), neue Texte im Bundle. | Kong/GoTrue-Log, SQL, Tests |
| Team/Konto-Titel (21.10.) | **Schritt 4 bestanden:** Einladung `df99a7b5` 11:59:25 UTC von +team angenommen (Ablauf: 11:58:24 Einladung ohne Anmeldung, 11:59:17 Login +team, 11:59:18 zurück auf Einladung, 11:59:25 `accept_company_invite` 200); +team `unternehmen`/`employee`, Firma f00f0608; PARTNER unverändert privat ohne Team; FIRMA-Login 12:00:23 200. `33ece60`/`2d26b6a`: Migration **0075** nach restic-Backup (Kontotyp beim Verlassen/Entfernen, Mailadresse in `get_company_members`), Web gebaut („Build ok in 65 s“, healthy, 12:12:22 UTC). Lesend als FIRMA: „Marc Klein TEAM · employee · +team“; als +team: 0 Zeilen. App: Code geändert, **kein Build** (kommt mit Schritt 24). | SQL, Tests |
| Echtzeit (21.10., Schritt 21) | Marc 14:19: Zähler ohne Neuladen, Nachrichten live. Log: MEM „Echtzeit 2/3“ 12:19:13/12:19:39 UTC, FIRMA „Test 3“/„Antwort 1“ 12:20:17/12:20:41; letztere blieben bei MEM ungelesen, kein `mark_conversation_read` aus dem Browser. Lokal nachgestellt: Abo der offenen Unterhaltung lief als `anon` (`realtime.subscription.claims_role`), RLS liess nichts durch; `mark_conversation_read` und Heartbeat `conversation_presence` waren ungesendete `void supabase…`-Builder. `5f17661`: Abo erst mit Nutzer-Token, Aufrufe mit `then()`; Test `echtzeit_nachrichten_test.js` 7/7 (Production-Build und dev); App-Export geprüft (Abo `authenticated`, live, gelesen). Web gebaut 12:50:04 UTC. **Bestätigt 13:14 UTC:** „Test 4“ 13:14:12 kam an, als A die Unterhaltung noch nicht offen hatte (A öffnete 13:14:26, gelesen beim Laden); „Test 4a“ 13:14:50 live, Browser-`mark_conversation_read` 204, `read_at` 13:14:50.756; gefiltertes Abo `authenticated`; `conversation_presence` alle 15 s von beiden. Rechtsvorlage Team/Ort `d4f8882`. | Log, Tests |
| Kuma „Server Zürich“ (21.10.) | Monitor aktiv (nicht pausiert), Typ Push (`health-push.sh` alle 5 min). Down seit 11:30:03 UTC (letztes up 11:25:02), Grund vom Skript `swap_1095MB` / `swap_1084MB`: Grenzwert `health-push.sh:18` = 1024 MB belegter Swap. RAM frei 1 915 MB, Last 0,5 → kein Speichermangel; Swap stammt von den Web-Builds (11:30, 12:12, 12:50). Tailscale: Genf und Zürich getaggt, Schlüssel ohne Ablauf; Genf → Zürich 16 ms über DERP Frankfurt (keine Direktverbindung). **Behoben (Freigabe Marc):** `d4ff393` Swap-Alarm erst ab 3 GB (RAM-Alarm ≤ 300 MB unverändert), Swap-Wert in jeder Meldung; Lauf von Hand 13:24:51 UTC → `up ok,swap_1080MB`, Kuma-Heartbeat 13:24:51.767 status 1. UDP 41641 vorerst nein (Wartungskalender „Nach dem Launch prüfen“). | Kuma-DB lesend, `free -m` |
| Schritt 24 a/b (21.10.) | a: EAS production 3 Variablen, URL `https://api.drivers.one`, Site-URL beta, Anon-Key Länge 169 / `2de9208bbc` (per `--include-sensitive` in sha256, nie angezeigt); preview/development leer. b vorbereitet: `REVENUECAT_WEBHOOK_SECRET` neu von Marc (alter Wert nicht in Proton Pass), `.env` eine Zeile, 64 Hex, `af83eaa631`; `docker compose up -d functions` 13:52:46 UTC, healthy, Container-Wert `af83eaa631`, ohne Header 401. RevenueCat-Projekt umbenannt in „drivers.one“, Webhook „drivers.one Produktion“ auf api.drivers.one, Production and Sandbox. | `eas-cli`, `.env`, Container |
| Schritt 24 b/c (21.10.) | b: RevenueCat-Test 13:54:58 UTC Kong 200 „RevenueCat“, Function `sandbox event TEST … ignored (not allow-listed)`. c: Stripe Fall A, einziger Endpunkt „drivers.one beta“ (`we_1USEQz…`) auf api.drivers.one, 5 Ereignisse, Testmodus, kein ngrok-Endpunkt; Test 14:09:02 UTC Kong 200 „Stripe/1.0“ (Signatur passt zu `3527792d3c`), keine Fehlerzeilen, Provisionen/Tickets/PBC/Kampagnen unverändert 0. Befund für d: ngrok-Agent läuft auf dem PC seit 19.10. 09:04 (Tunnel → localhost:8000), 0 Anfragen im Inspektor. Nebenbefund: `GET /functions/v1/stripe-webhook;` (Semikolon) → 500 statt 404 (unbekannter Funktionsname, nur gemeldet). | Kong/Function-Log, SQL |
| Schritt 24 d (21.10.) | Marc 16:20: ngrok-Agent beendet, ngrok-Konto (info@ixio.ch) gelöscht (Gratis-Domain nicht löschbar, Authtokens-Liste fehlte). Geprüft: kein Prozess; `https://clad-willfully-powdered.ngrok-free.dev` → 404 `ERR_NGROK_3200` (offline); 0× ngrok in `mobile/`, allen EAS-Umgebungen und im Web-Bundle. **Auf dem PC noch vorhanden:** WinGet `Ngrok.Ngrok 3.3.1`, `ngrok.exe` im PATH, `%LOCALAPPDATA%
| Schritt 24 e (21./22.10.) | Build 21 (`dd5bfefe-cfb9-45ce-991b-10e6f546a7b4`), FINISHED 21.10. 15:11:54 UTC, Profil production, Commit `ea2b391`, Variablen aus EAS „production“, Keystore `wg4YfVkTKM`, nicht eingereicht. AAB geprüft (`base/assets/app.config`): `supabaseUrl https://api.drivers.one`, `siteUrl https://beta.drivers.one`, Anon-Key Länge 169 / `2de9208bbc`; im ganzen AAB 0× ngrok, `clad-willfully`, `192.168.`; `localhost`/`127.0.0.1` nur in Bibliotheks-Zeichenketten; Hermes-Bundle enthält `account-title`, `password-toggle`, `tier-station`. ngrok auf dem PC: `winget uninstall --force` (Portable-Paket galt als geändert), Paketordner (`.ngrok.exe.old`) und `%LOCALAPPDATA%
| Gerätetest Build 21 (22.10.) | Marc: Login +ver mit 2FA und Design ok; Nachricht App→Web ok; **Push FIRMA→MEM 10:03 nicht angekommen**. Ursache: Gerät hat ein Expo-Token; registriert 07:48:52 UTC für +ver; danach Logout ohne Token-Entfernung (`/auth/v1/logout` 07:51:10, 08:00:13; `unregister…` in der App nie aufgerufen) und Upsert für APP-ABO (07:52:10) und MEM (08:01:04) je **403** (Update-Policy nur eigene Zeile). `send-message` 08:03:25: Signal „Unterhaltung offen“ von MEM 29 s alt (Grenze 25 s), Tokens von MEM `[]` → kein Push. Fix `e63e7c3` Migration **0076** (Trigger gibt Token beim Registrieren durch ein anderes Konto frei), SQL-Test 8/8 (vorher 4/8, gleicher Fehler 42501), nach restic-Backup eingespielt. Diagnose-Push 08:26:30 UTC an das Gerät: Ticket `01a162b8-098c-75aa-93c2-3afe33fbbda2` ok, Receipt ok → FCM V1 bei Expo gültig. **Offen (App, nächster Build):** Logout entfernt das Token nicht. **Sandbox-Kauf:** kein RevenueCat-Aufruf; APP-ABO (verifiziert) bekam um 07:52:39 per `claim_founding_membership` den kostenlosen Founding-Platz **#1** (pbc_payment_source founding, sandbox false, Provisionen 0, E21 ausgelöst). **Rücksetzung (Freigabe Marc, anders als vorgeschlagen: Member statt Verified):** nach restic-Backup eine Transaktion, je genau 1 Zeile `private.founding_members` (#1), `profiles` (tier member, verified false, verified_at leer, pbc_* leer), `club_members` (PBC-Club); danach `founding_status` 0/30, APP-ABO member ohne Club, 2FA-Faktor bleibt (für Member freiwillig), keine Verifizierungsanträge vorhanden, Sandbox-Liste nur APP-ABO. **Push-Test 2** FIRMA → MEM 10:37 (App geschlossen): angekommen (Marc), Push bestanden. | Kong, SQL, Expo-Receipt |
| Push-Protokoll (22.10.) | `edc6cfc`: Migration **0077** `push_tickets` (nur Service-Rolle, 30 Tage), `sendPushForTrigger` protokolliert jeden Versuch (Ticket-ID/Status, letzte 6 Zeichen; „kein Token“, „Unterhaltung offen“), DeviceNotRegistered entfernt das Token (Ticket und Receipt), neue Function `push-receipts` (pg_cron alle 15 min), `health-push.sh` meldet `push_errors`/`push_receipts_stale`. Test 18/18 gegen lokalen Expo-Ersatz, Push-Tests 8/8 und 7/7, fn_auth 72/72, outbox 12/12. Produktion nach restic-Backup: 0077 eingespielt, Functions neu erstellt (healthy, `EXPO_PUSH_API` leer = echte Expo-API), `push-receipts` → `{"checked":0,…}`, ohne Schlüssel 401, Cron `push-receipts */15`, `push-tickets-retention 50 2`, `health-push` → `up ok,swap_798MB`. **Ende-zu-Ende mit echtem Push: wartet auf Marc.** | curl, cron.job, Test |
| Abschluss Schritt 24 und Folgearbeiten (22.10.) | Push-Test 3 FIRMA→MEM 09:24:53 UTC: Ticket ok `01a162ed-…`, Receipt ok (Cron 09:45:00, `push-receipts: {"checked":2,"ok":2,…}`); Sandbox-Kauf APP-ABO 09:27:35 UTC: RevenueCat-Webhook 200, `pbc_payment_source revenuecat`, `pbc_is_sandbox true`, Club aktiv (Marc), Founding 0/30, Provisionen 0, E21 Mail (Marc) und Push (Receipt ok). Danach ohne neuen Build: `43150f1` Build-Sperre `mobile/build-guard.js` + Prüfskript `mobile/scripts/check_store_build.py` (Build 21: 10/10; Befund RevenueCat-iOS-Schlüssel ist `test_`); `af24db5` Abmelden entfernt Push-Token (wirkt ab nächstem Build); `a229bac` Functions-Router 404 statt 500 (Produktion: `stripe-webhook;` → 404, `stripe-webhook` → 405). | Log, SQL, Tests |
grok` gelöscht; `winget list` ohne Ngrok, nicht im PATH. Sentry-Token: nur `$SENTRY_AUTH_TOKEN`-Verweis in `eas.json`, 0× `sntrys_` in Repo und Historie. | `eas build:view`, AAB, winget |
grok
grok.yml` (Token mit dem Konto ungültig). e vorbereitet: versionCode jetzt 20 → Build 21 (`autoIncrement`), letzter Build 13.10. auf `8a67c31`, seitdem 9 Commits in `mobile/`. | Prozess, curl, grep |
| 20 Konfiguration (19.10.) | Auth auf dem Server: `GOTRUE_SITE_URL=https://beta.drivers.one`, `GOTRUE_URI_ALLOW_LIST` = `https://beta.drivers.one/auth/callback**`, `https://drivers.one/auth/callback**` (die App nutzt `${SITE_URL}/auth/callback?app=1`, kein eigenes Schema nötig), `GOTRUE_SESSIONS_TIMEBOX=720h`, Telefon aus, Autoconfirm aus, Send-Email-Hook an; `private.app_config.site_url` = beta; `PUSH_TEMPLATES` leer (V-02, V-03). Registrierung E1 von Marc echt durchlaufen (13:53 UTC, `auth-email-hook` done). | `printenv`, `psql` |
| Testkonten (19.10.) | `docker/scripts/create-test-account.sh <email> <rolle>`: ohne Mail (GoTrue-Admin-API, bestätigt), Passwort aus Marcs Zwischenablage, Ausgabe nur ID/Rolle. Rollen `mem`, `ver`, `ver2`, `pbc`, `app-abo`, `firma`, `adm`, `sales`, `legacy`. Test mit Wegwerf-Konten: alle Rollen korrekt, kurzes Passwort und Doppelanlage abgelehnt, 0 Mails, danach gelöscht. | Skriptausgabe, `function_calls` |
| `prod-env-set.sh` | **Fehler behoben (19.10.):** Das Entfernen des Windows-Zeilenendes (CR) wirkte nicht (Escape war beim Bearbeiten zu einem Zeilenumbruch geworden); 6 Werte hatten ein CR am Ende (u. a. Exoscale-Key → restic „invalid header“). Skript korrigiert und mit echter CR-Eingabe getestet, vorhandene Werte bereinigt. | `od -c`, Prüfung je Variable |

**Deploy-Weg (Entscheid Marc, 19.10.2026): kein GitHub-Zugang auf dem Server.** Deploy-Keys sind in
der Organisation `ixio-ag` per Richtlinie gesperrt (Gratisplan, kein Schalter). Der Code kommt von
Marcs PC über Tailscale: `docker/scripts/deploy-push.sh` (Git Bash, im Repo).
- Liefert nur den **gepushten, sauberen** Stand von `main` aus (bricht sonst ab), als `git bundle`
  mit SHA-256-Prüfung, nach `/mnt/data/driversone`. Erstinstallation = Klon, Update = nur
  fast-forward; gitignorierte Dateien auf dem Server (`docker/.env`, `web/.env.production`,
  `docker/volumes/*/data`) bleiben unberührt. Belegt am 19.10.2026: Erstinstallation und Update.
- **Nach einem Update:** je nach Änderung `cd /mnt/data/driversone/docker && docker compose up -d`
  (Konfiguration/Images), Migrationen einzeln mit `docker compose exec -T db psql -U postgres
  -v ON_ERROR_STOP=1 < ../web/supabase/migrations/00NN_….sql`, Functions mit
  `docker compose restart functions` (danach `wait_pgnet` wie in `rotate-secret.sh` beachten),
  Web mit `docker compose build web && docker compose up -d web` (Studio vorher stoppen, Medium),
  Caddy mit `sudo systemctl reload caddy`. Vor Image-Updates ein Backup (Schritt 16/17).
- Der in Schritt 1 vorgesehene Deploy-Key entfällt; der testweise erzeugte Schlüssel ist auf dem
  Server gelöscht (19.10.2026).

**Exoscale vorbereitet, Anlage pausiert (Marc, 06.10.2026):** Es stehen noch mehrere Wochen
Entwicklung an (CX20 Phase 1, Admin-2FA, RevenueCat-Sandbox, iOS). Ein Produktionsserver würde so
lange ungenutzt Kosten verursachen. **Anlage der Instanzen ca. 1–2 Wochen vor der geplanten
Store-Einreichung.** Bereit sind (jeweils mit Beleg):
- **Security Groups** (kostenlos, zonenübergreifend), angelegt per `exo` am 06.10.2026:
  `driversone-prod-zurich` mit genau 22 Ingress-Regeln, alle TCP 443, deckungsgleich mit
  `https://www.cloudflare.com/ips-v4` und `ips-v6` vom 06.10.2026 (15× IPv4, 7× IPv6; Abgleich:
  0 fehlend, 0 zusätzlich), keine Regel für Port 22 oder andere Ports.
  `driversone-monitor-geneva` ohne Ingress-Regeln. Egress: keine Regeln = bei Exoscale alles
  ausgehend erlaubt (nötig für Tailscale und Paket-Updates). **Vor der Anlage die
  Cloudflare-Liste erneut abgleichen.**
- **Cloud-Init-Vorlagen** `docker/cloud-init-zurich.yaml` und `docker/cloud-init-geneva.yaml`.
  Arbeitskopien für den Auth-Key liegen ausserhalb des Repos unter
  `%USERPROFILE%\driversone-secrets\` (Platzhalter noch drin, nichts Geheimes).
- **Tailscale-Policy** `docs/tailscale-policy.hujson`, von Marc gespeichert. Beleg: Speichern mit
  den eingebauten Tests erfolgreich; `tailscale debug netmap` auf PC06 zeigt `PacketFilter: null`
  und leere SSH-Regeln, also keine eingehende Verbindung zu Marcs PC erlaubt.
- **`exo`-CLI** 1.99.0 auf PC06, Konto `driversone`, Standardzone `ch-dk-2`, API-Key
  `driversone-cli-pc06` mit Rolle `driversone-provisioning` (nur compute + sos; DBaaS-Abfrage
  liefert „Forbidden by role policy", wie beabsichtigt). Jeder Befehl mit ausdrücklicher
  `--zone ch-dk-2` bzw. `ch-gva-2`.
- **Kostenprüfung 06.10.2026:** In allen acht Exoscale-Zonen (`at-vie-1`, `at-vie-2`,
  `bg-sof-1`, `ch-dk-2`, `ch-gva-2`, `de-fra-1`, `de-muc-1`, `hr-zag-1`) keine Instanzen, kein
  Block Storage, keine Instanz- oder Volume-Snapshots, keine Elastic IPs, Load Balancer, Private
  Networks, Instance Pools, SKS-Cluster oder eigenen Templates; keine Buckets. DBaaS ist mit der
  Rolle nicht lesbar: **wartet auf Marc** (Portal → Billing → Usage).
- SSH-Key `driversone-exoscale` (frühere Sitzung, `id_driversone` auf PC06): wird nicht gebraucht,
  **Marc löscht ihn im Portal**. Verwendet wird nur `driversone-prod`.

**Freigabestand (06.10.2026, ersetzt die Punkte zu Schritt 7–9 unten):**
- **Schritt 7 (Nameserver-Wechsel): Termin Montag, 12.10.2026, 10:00.** Ablauf als Checkliste:
  `docs/cx19-schritt7-checkliste.md`.
- **Schritte 8–9 (Exoscale): von Marc freigegeben (06.10.2026), Anlage pausiert (siehe oben).**
  Instanzgrösse geändert: Start mit **Medium**, Large vor dem öffentlichen Launch (Schritt 24a).
  Ursprünglich freigegeben: Zürich „Large" mit 50-GB-Systemdisk plus separatem 100-GB-Block-Storage-Volume für
  Postgres + Storage; Genf „Micro" mit kleinster Disk; privater Object-Storage-Bucket in Genf.
  Security Groups ohne Port 22, Port 443 nur aus den Cloudflare-Bereichen (aus Schritt 10
  vorgezogen), Tailscale per Cloud-Init. Wird gemeinsam mit Marc durchgeführt (Schritt 3 zuerst),
  danach HALT.
- **Reihenfolge-Abweichung, bewusst:** Schritt 8 hing bisher auch von Schritt 7 ab. Für das
  reine Anlegen ist das nicht nötig: Die Instanzen haben bis Schritt 11 keinen DNS-Verweis, und
  die Cloudflare-IP-Bereiche für die Security Group sind öffentlich und unabhängig vom
  Nameserver-Wechsel. Schritte 10–11 (Caddy/TLS hinter dem Proxy) bleiben nach Schritt 7.
- **Zugangsdaten:** Ablage in Proton Pass, Tresor „drivers.one Infrastruktur". Jede neue
  Zugangsinformation aus Schritt 3/8/9/15/17 wird Marc ausdrücklich zum Ablegen genannt und nie in
  Repo, Log oder Chat-Verlauf gespeichert.

**Freigabestand (02.10.2026, historisch):**
- **Schritte 1–6 freigegeben, Schritte 1–5 vollständig erledigt** (GitHub-Repo/Leere-DB-Test
  erledigt; DNSSEC geprüft/aus; Cloudflare-Zone angelegt, vollständig gegen die
  Hostpoint-Zone-Datei abgeglichen, Apex-NS-Records gelöscht, `demo.drivers.one`/`www.demo.*`/
  `*.demo.*` komplett entfernt — nicht mehr benötigt). Schritt 6 (TTL) ist **optional**, keine
  Voraussetzung mehr für Schritt 7 (Begründung dort).
- **Schritt 7 (Nameserver-Wechsel):** HALT, an eine Bedingung geknüpft — **nur an einem
  Wochentag-Vormittag**; Termin schlägt Marc vor. Die ursprüngliche 24-Stunden-Wartefrist entfällt,
  da sie an die (jetzt optionale) TTL-Absenkung gekoppelt war.
- **Schritte 8–9 (Exoscale-Instanzen, Kosten):** HALT, Freigabe erteilt Marc separat, nachdem er
  die aktuellen Preise im Exoscale-Portal geprüft hat.
- Alle übrigen HALT-Schritte unverändert: erst nach Marcs ausdrücklicher Einzelbestätigung.

**Entscheidungsrahmen (seit DX01, unverändert):** Exoscale CH, Docker-Compose-Stack (Supabase
self-hosted + Next.js als Container), Konto `admin@ixio.ch`.

---

## Fix entschiedene Punkte (Grundlage für den gesamten Ablauf unten)

1. **Zonen-Split:** Hauptserver (Supabase + Next.js) in **Zürich**. Uptime-Kuma-Host **und** das
   Object-Storage-Backup-Ziel beide in **Genf**.
2. **Domain-Weg: Cloudflare „Option B" (komplette Zone), entschieden.** Die ganze `drivers.one`-
   Zone zieht zu Cloudflare um; WordPress/E-Mail bleiben DNS-only/grau, nur die
   Nameserver-Verwaltung wechselt.
3. **Instanzgrösse Hauptserver (geändert 06.10.2026):** Start mit Exoscale **„Medium"
   (4 GB RAM, 2 vCPU) ohne Logs-Overlay** für Test- und Store-Review-Betrieb. Umstellung auf
   **„Large" (8 GB, 4 vCPU) vor dem öffentlichen Launch** als eigener Schritt 24a. Begründung
   und Bedingungen in Anhang A.
4. **Reverse-Proxy:** Caddy vor Kong/Next.js.
5. **TLS: fest auf Cloudflare Origin Certificate**, nicht mehr „Origin-Cert oder DNS-01" zur Wahl
   — ein Weg, nicht zwei (Begründung Schritt 11).
6. **Backup-Umfang:** Postgres **und** die Storage-Dateien — **mit der Ausnahme der
   Verifizierungsdokumente**, siehe Schritt 17 (Empfehlung: nicht sichern).
7. **Backup-Werkzeug: restic (clientseitig verschlüsselt)**, nicht `rclone`/`mc mirror` — der
   Objektspeicher-Anbieter (Exoscale) bekommt nie unverschlüsselte Daten oder den
   Entschlüsselungs-Schlüssel zu sehen, siehe Schritt 17.
8. **SSH-Zugang: ausschliesslich über Tailscale, von der allerersten Sekunde des Servers an.**
   Kein öffentlicher SSH-Port — auch nicht vorübergehend beim Erstellen der Instanz. Tailscale
   wird per Cloud-Init beim ersten Boot installiert (Schritt 8). Notfallweg: die
   **Exoscale-Web-Konsole** (dokumentiert in Schritt 3). In keinem Fall läuft SSH oder der
   Studio-Zugriff über `api.drivers.one`.

---

## Der Ablauf

### Schritt 1 — Privates GitHub-Repo, frische Historie — **erledigt**
**Vorbedingung:** keine. **Kosten:** keine.

`git@github.com:ixio-ag/driversone.git`, privat, Organisation `ixio-ag`. Frische Historie ohne
das Supabase-OSS-Monorepo, Secret-Scan vor jedem Commit (Gitleaks, lokal per Pre-Commit-Hook und
als GitHub-Actions-Workflow bei jedem Push, beide real verifiziert). Dependabot-Alerts und
-Security-Updates aktiv.

**Neu für Version 3 — GitHub-Deploy-Key vorbereiten:** Für `git pull` auf dem Produktionsserver
(Schritt 15) einen **Deploy Key mit reinem Lesezugriff** anlegen (Repo-Settings → Deploy keys →
„Add deploy key", Haken bei „Allow write access" **nicht** setzen) — eigener Schlüssel nur für
diesen einen Server und dieses eine Repo, nicht Marcs persönlicher GitHub-SSH-Schlüssel und keine
organisationsweite Berechtigung. Der private Teil liegt ausschliesslich auf dem Server
(`~/.ssh/`, nur für den Deploy-User lesbar).

### Schritt 2 — Leere-Datenbank-Migrationstest — **erledigt, Ergebnis**
**Vorbedingung:** keine. **Kosten:** keine.

Alle 38 Migrationen fehlerfrei auf einer frischen, leeren DB; RLS 34/34; Tabellenliste identisch
zur Dev-DB; alle 6 Cron-Sweeps vorhanden. Der einzige reale Stolperstein (Storage-Schema-
Bootstrap-Reihenfolge) ist als fester Schritt 14 eingeplant.

### Schritt 3 — Exoscale-Vorbereitung
**Vorbedingung:** Schritt 1. **Kosten:** keine in diesem Schritt.

- Exoscale-Account/Zahlungsmittel unter `admin@ixio.ch` bereitstellen.
- SSH-Key-Paar für den **Tailscale-vermittelten** Server-Zugriff anlegen (Key-Auth, kein
  Passwort-Login) — unabhängig vom GitHub-Deploy-Key aus Schritt 1.
- Tailscale-Account einrichten — **erledigt 06.10.2026**. Tailnet läuft über den Login
  `marc-ixio@github` (GitHub mit 2FA, von Marc so bestätigt), nicht über `info@ixio.ch`.
- **Neu: kurzlebigen, server-gebundenen Tailscale-Auth-Key erzeugen** (Tailscale-Admin-Konsole →
  „Generate auth key" → **einmalig verwendbar** (nicht reusable), **kürzeste Ablaufzeit**
  (**Korrektur 06.10.2026:** Tailscale erlaubt mindestens **1 Tag**, nicht 1 Stunde; weil der
  Key einmalig ist, wird er beim ersten Start trotzdem sofort verbraucht. Erst unmittelbar vor
  der jeweiligen Instanz erzeugen. Nicht „ephemeral".), **mit Tag** versehen (z. B. `tag:driversone-prod`) statt
  an Marcs persönliches Tailscale-Konto zu hängen. Dieser Key wird in Schritt 8 per Cloud-Init
  verwendet und ist danach verbraucht/abgelaufen — kein dauerhaftes Geheimnis, das irgendwo
  aufbewahrt werden müsste.
- Im Exoscale-Portal vorab lokalisieren, wo die Web-Konsole für eine Instanz zu finden ist
  (Notfallweg).

### Schritt 4 — Cloudflare-Vorbereitung: Ist-Zustand sichern — **freigegeben**
**Vorbedingung:** keine. **Kosten:** keine. **Risiko:** keins, nichts wird verändert.

Vollständigen Ist-Zustand der Hostpoint-DNS-Zone exportieren/screenshotten: A/AAAA (WordPress),
MX, SPF-TXT, DKIM-TXT, DMARC-TXT, alle sonstigen CNAME/TXT. Resend-Werte bereits real geprüft
(Anhang B).

**Neu: DNSSEC-Status prüfen.** Feststellen, ob für `drivers.one` bei Hostpoint aktuell DNSSEC
aktiv ist (DS-Record beim Registrar hinterlegt). Falls ja: das verschärft Schritt 7 (Nameserver-
Wechsel) — ein DS-Record, der nicht zum neuen (Cloudflare-)Schlüssel passt, bricht die
DNSSEC-Validierungskette und macht die ganze Domain für validierende Resolver unerreichbar, nicht
nur einzelne Einträge. Falls DNSSEC aktiv ist: vor dem eigentlichen Wechsel (Schritt 7) entweder
DNSSEC vorübergehend deaktivieren (DS-Record beim Registrar entfernen, Wechsel durchführen, bei
Cloudflare neu einrichten, neuen DS-Record setzen) oder den von Cloudflare dokumentierten
Migrationsablauf für Domains mit aktivem DNSSEC exakt befolgen — in keinem Fall den
Nameserver-Wechsel mit unverändertem altem DS-Record durchführen.

**Ergebnis (02.10.2026):** DNSSEC war aus, wurde beim Nachschauen versehentlich kurz aktiviert
und direkt wieder deaktiviert (kein DS-Record je beim Registrar hinterlegt, keine Propagationszeit
betroffen). **Status: DNSSEC aus** — der einfachere Pfad ohne DS-Record-Koordination in Schritt 7
gilt, dieser Punkt ist erledigt.

### Schritt 5 — Cloudflare-Konto + Zone anlegen (noch ohne Nameserver-Wechsel) — **freigegeben**
**Vorbedingung:** Schritt 4. **Kosten:** keine (Free-Plan).

Cloudflare-Konto anlegen, Domain `drivers.one` hinzufügen. Automatischen DNS-Scan **manuell gegen
den Export aus Schritt 4 prüfen**, fehlende/falsche Einträge ergänzen. `drivers.one`/`www`
bleiben **grau** (DNS only). Noch läuft die Zone technisch über Hostpoints Nameserver.

**Ergebnis (02.10.2026):** Vollständig abgeglichen — alle 45 nicht-SOA-Records aus der
Hostpoint-Zone-Datei (`docs/dns/hostpoint-zone-export-2026-10-02.txt`) sind in Cloudflare
vorhanden (12 MX, 3 NS, 17 TXT inkl. aller 12 DKIM-Keys, `_dmarc`, beide SPF-Records,
`resend._domainkey`, 5 A, 5 AAAA, 3 CNAME), alle korrekt auf „DNS only" gesetzt (Cloudflares
automatischer Import hatte zunächst alle A/AAAA/CNAME auf „Proxied" gestellt — manuell auf
DNS-only zurückgestellt). Keine fehlenden, keine zusätzlichen Einträge.

**Fund (vom Begleit-Chat aufgedeckt) — Apex-NS-Records bereinigen — erledigt (02.10.2026):** Die
3 importierten NS-Records standen auf `drivers.one` selbst (Apex, nicht einer Subdomain) und
zeigten auf `ns.hostpoint.ch`/`ns2.hostpoint.ch`/`ns3.hostpoint.ch` — reine Importartefakte aus
der alten Zone, keine funktionale Bedeutung mehr, sobald Cloudflare die Zone verwaltet. In
Cloudflare gelöscht (nicht ersetzt — es gibt dafür keinen Cloudflare-seitigen Eintrag, die
eigentliche Registrar-Delegation erfolgt separat bei Hostpoint in Schritt 7).

**Zusätzlich entschieden und erledigt (02.10.2026): `demo.drivers.one` fällt komplett weg.**
Nicht mehr benötigt. In Cloudflare entfernt: `demo.drivers.one` (A, AAAA, 2× MX, 6× DKIM-TXT),
`www.demo.drivers.one` (A, AAAA, 2× MX, 6× DKIM-TXT), `*.demo.drivers.one` (1× Verifizierungs-TXT)
— 20 Zeilen. Bei Hostpoint unverändert gelassen (wird mit dem Nameserver-Wechsel ohnehin
irrelevant, keine Notwendigkeit, dort zusätzlich etwas zu löschen). Cloudflares Zone hat damit
noch **22 Records** (45 ursprünglich abgeglichen − 20 demo-bezogene − 3 Apex-NS).

**Korrektur (12.10.2026):** Beide Zahlen oben waren falsch. Die Hostpoint-Datei hat je
**3** DKIM-TXT für `demo` und `www.demo`, nicht 6. Demo-bezogen sind damit **15** Zeilen, die
Sollzahl in Cloudflare ist **27 Records** (45 − 15 − 3). Mit dem Cloudflare-Export vom
12.10. Zeile für Zeile abgeglichen: 27 ↔ 27, alle Werte identisch.
**Schwerer Fund dabei:** Alle 27 Namen lagen auf `…drivers.one.drivers.one`, und alle MX- und
CNAME-Ziele hatten `.drivers.one` angehängt. Der Grund: Der Import aus der Hostpoint-Datei
(Namen ohne Schlusspunkt) wurde relativ zur Zone gelesen. Die Live-Abfrage
(`docs/dns/compare-zones.ps1`) zeigte deshalb 24/24 Abweichungen, und am 02.10. war Cloudflare
nicht per DNS-Abfrage geprüft worden. Behoben durch Löschen aller 27 und Neuimport von
`docs/dns/cloudflare-import-2026-10-12.txt` (alle Namen voll qualifiziert). Der fehlerhafte
Export liegt als Beleg unter `docs/dns/cloudflare-export-2026-10-12-fehlerhaft.txt`.
**Neuimport erledigt (12.10.2026, Marc):** `compare-zones.ps1` meldet gegen curt und nucum je
24 Name/Typ-Paare und 0 Abweichungen. Der Wildcard-Test liefert auf beiden 217.26.52.6, also
ist kein Eintrag „Proxied". Schritt 7 ist damit freigegeben.

### Schritt 6 — TTL bei Hostpoint absenken (optional) — **freigegeben, nicht mehr Voraussetzung**
**Vorbedingung:** Schritt 5. **Kosten:** keine. **Risiko:** keins.

**Korrigiert (02.10.2026, Einwand vom Begleit-Chat, berechtigt):** Eine TTL-Absenkung **in
Cloudflares** noch inaktiver Zone hat keine Wirkung — bis zum eigentlichen Nameserver-Wechsel
bleibt Hostpoint autoritativ, Cloudflares TTL-Werte werden von niemandem abgefragt. Da die
Records in beiden Zonen nachweislich identisch sind (Schritt 5), ändert sich beim Wechsel selbst
kein Wert, nur die Zuständigkeit — das macht eine TTL-Absenkung für **diesen** Wechsel
unkritisch, sie würde ausschliesslich einen eventuellen Rollback etwas beschleunigen.

**Damit:** Dieser Schritt ist **optional**. Falls das Hostpoint-Panel eine TTL-Absenkung auf die
bestehenden (Hostpoint-seitigen) Records erlaubt, kann das zusätzlich gemacht werden, ist aber
keine Voraussetzung mehr für Schritt 7. Cloudflares TTLs bleiben vorerst unverändert (Auto). Die
vorher genannte 24-Stunden-Wartefrist **entfällt**, wenn bei Hostpoint nichts geändert wird.

### Schritt 7 — **HALT — Marc bestätigt:** Nameserver-Wechsel zu Cloudflare
**Vorbedingung:** Schritt 5 — **erledigt**, inkl. Apex-NS-Bereinigung und `demo.*`-Entfernung —,
DNSSEC-Klärung aus Schritt 4 — **erledigt**. Schritt 6 ist optional und keine Voraussetzung mehr.
**Risiko:** E-Mail-/WordPress-Ausfall bei übersehenem Eintrag — nach dem vollständigen Abgleich in
Schritt 5 gering, da die Zonen (abzüglich der bewusst entfernten `demo.*`-Einträge) nachweislich
identisch sind.
**Rollback:** Nameserver bei Hostpoint zurück auf die ursprünglichen eintragen — Cloudflare-Zone
bleibt bestehen.

**Durchgeführt (12.10.2026):**
- **Vor-Check:** Um 09:30 war die Cloudflare-Zone leer abgefragt worden (Importfehler
  `drivers.one.drivers.one`, siehe Schritt 5, Korrektur 12.10.). Marc hat danach gelöscht und neu
  importiert. Danach `compare-zones.ps1` gegen curt und nucum je 24/24, 0 Abweichungen.
- **10:00:** Marc speichert bei Hostpoint die Nameserver `curt.ns.cloudflare.com` und
  `nucum.ns.cloudflare.com`. Hostpoint zeigt „Die Nameserver werden geändert".
- **10:37:04:** Die `.one`-Registry (`a.nic.one`) delegiert an curt und nucum (Abfrage alle
  2 Minuten). 1.1.1.1 zeigt sofort Cloudflare, 8.8.8.8 und 9.9.9.9 zunächst noch Hostpoint aus dem
  Cache (Delegations-TTL 1 Std.).
- **11:01:57:** Auch 8.8.8.8 und 9.9.9.9 liefern Cloudflare (Abfrage alle 2 Minuten).
- **Nach dem Wechsel:** `compare-zones.ps1` gegen beide Cloudflare-Nameserver wieder 24/24, 0
  Abweichungen.
  - Über 1.1.1.1: A/AAAA (Apex, `www`, Wildcard), MX `mx1`/`mx2.mail.hostpoint.ch`, SPF, DMARC,
    `send` (MX und SPF), `resend._domainkey`, DKIM rsa2048, `autodiscover` und `lists` korrekt.
  - `https://drivers.one` und `https://www.drivers.one` liefern HTTP 200.
  - Resend-Domain `drivers.one` weiter „verified".
- **Mailtest eingehend und ausgehend:** beide grün (Marc).
- **Cloudflare „Check nameservers":** ausgelöst (Marc).
- **Cloudflare „Active":** bestätigt (Marc, 12.10.2026, Meldung „Your domain is now protected by
  Cloudflare"). **Schritt 7 erledigt.** Die Hostpoint-Zone bleibt mindestens 2 Wochen unverändert
  stehen (Rückweg, frühestens ab 26.10.2026 aufräumen).

Die von Cloudflare zugewiesenen Nameserver bei Hostpoint eintragen; DNSSEC gemäss der in Schritt 4
getroffenen Entscheidung behandeln. Danach, als **echte** Verifikation (nicht nur DNS-Lookup):

1. MX/SPF/DKIM/DMARC per öffentlichem DNS-Lookup erneut prüfen (wie Anhang B).
2. **Echter Mailtest in beide Richtungen:** eine E-Mail von einer `@drivers.one`-Adresse an eine
   externe Mailbox senden (Zustellung + Header/SPF-Pass prüfen) **und** eine E-Mail von extern an
   eine echte `@drivers.one`-Adresse senden (Ankunft im Postfach prüfen) — nicht nur, dass die
   DNS-Records korrekt aussehen, sondern dass Mail tatsächlich in beide Richtungen fliesst.
3. WordPress real aufrufen, mehrere Seiten klicken.

### Schritt 8 — **HALT — Marc bestätigt (Kosten):** Hauptinstanz Zürich anlegen
**Vorbedingung:** Schritt 3 (Schritt 7 nicht nötig, siehe Freigabestand 06.10.2026). **Kosten:** ~68 EUR/Monat Instanz + Disks/Volume separat (Anhang C). **Rollback:** Instanz
löschen, keine DNS-Verweise existieren bis Schritt 11.

Exoscale **„Medium" (4 GB/2 vCPU)** in Zürich (`standard.medium`, Template „Linux Ubuntu 24.04
LTS 64-bit", Systemdisk 50 GB, **IPv6 an** — von Marc bestätigt 06.10.2026), SSH-Key
`driversone-prod`, nur Security Group `driversone-prod-zurich` (nicht `default`). Danach
Block-Storage-Volume 100 GB in `ch-dk-2` anlegen und anhängen. Vorgesehener Befehl:

```
exo compute instance create driversone-prod-zurich --zone ch-dk-2 \
  --instance-type standard.medium --template "Linux Ubuntu 24.04 LTS 64-bit" \
  --disk-size 50 --ipv6 --security-group driversone-prod-zurich \
  --ssh-key driversone-prod --cloud-init %USERPROFILE%\driversone-secrets\cloud-init-zurich.yaml
```

Direkt nach dem ersten Login: **4-GB-Swapfile** anlegen (Bedingung für Medium, Anhang A).
Danach Nachweis: von aussen (IPv4 und IPv6) ausser 443 nichts offen, Zugriff nur über
Tailscale. **Security Group von der
allerersten Sekunde an ohne Port 22** — kein temporärer SSH-Zugang, auch nicht für die
Ersteinrichtung. Stattdessen **Cloud-Init/User-Data beim Erstellen der Instanz**:

1. Tailscale installieren (offizielles Install-Skript, per Cloud-Init-`runcmd` ausgeführt).
2. Mit dem in Schritt 3 erzeugten **kurzlebigen, einmalig verwendbaren Auth-Key** automatisch dem
   Tailscale-Netz beitreten (`tailscale up --authkey=... --ssh`) — der Key ist nach diesem einen
   Gebrauch verbraucht/abgelaufen, muss nirgends dauerhaft aufbewahrt werden.
3. Ab diesem Moment ist der Server ausschliesslich über Tailscale erreichbar — ganz ohne je einen
   öffentlichen SSH-Port offen gehabt zu haben, auch nicht für die paar Minuten des Erstboots.

Noch **keine** öffentlichen Ports ausser 443 (Caddy, folgt in Schritt 10/11).

### Schritt 9 — **HALT — Marc bestätigt (Kosten):** Kuma-Instanz Genf + Object Storage Genf
**Vorbedingung:** Schritt 3. **Kosten:** ~5 EUR/Monat (Kuma, plus Disk) + Object Storage nach Volumen (
Anhang C). **Rollback:** beide einzeln löschbar, keine Abhängigkeit zum Hauptserver bis Schritt 17.

Exoscale Micro-Instanz (512 MB) in Genf für Uptime Kuma (gleiches Cloud-Init-Muster wie Schritt 8
für den Tailscale-Beitritt). Separat: Exoscale Object-Storage-Bucket in Genf als Backup-Ziel.

### Schritt 10 — Origin-Lockdown: Security Group + interne Ports
**Vorbedingung:** Schritt 7 (Cloudflare-IP-Ranges), Schritt 8. **Kosten:** keine.

- Port 443 **ausschliesslich** aus Cloudflares veröffentlichten IP-Bereichen
  (`https://www.cloudflare.com/ips/`, regelmässig gegenprüfen) — kein direkter Zugriff vorbei an
  Cloudflare.
- Port 22: **weiterhin kein Eintrag** (seit Schritt 8 bereits so, hier nur bestätigt).
- **Neu — interne Ports nur an `127.0.0.1` bzw. ans Docker-Netz binden, nicht an `0.0.0.0`:**
  Kong (8000/8443), Studio, Postgres/Supavisor (5432/6543), Uptime-Kuma-Dashboard-Port,
  Logflare/Analytics — **keiner** davon bekommt eine öffentliche Security-Group-Freigabe, und in
  `docker-compose.yml` müssen die Port-Mappings `127.0.0.1:<port>:<port>` sein (nicht
  `<port>:<port>`, was implizit `0.0.0.0` bindet). Das entspricht bereits der lokalen
  Dev-Konvention in diesem Repo (dort sind diese Ports schon auf `127.0.0.1` gebunden) — in
  Produktion **explizit gegenprüfen**, dass kein Service versehentlich auf allen Interfaces
  lauscht. Einzig Caddy terminiert auf `0.0.0.0:443` (bzw. der öffentlichen Interface-IP) und
  reicht intern an Kong/Next.js weiter.

### Schritt 11 — TLS: Cloudflare Origin Certificate (fest entschieden)
**Vorbedingung:** Schritt 7, 10. **Kosten:** keine.

Da Port 443 nur noch für Cloudflare erreichbar ist, kommt ausschliesslich das **Cloudflare Origin
Certificate** zum Einsatz (in Cloudflare erzeugt, in Caddy als festes Zertifikat eingebunden,
lange Gültigkeit) — die in Version 2 noch offene DNS-01-Alternative entfällt, ein Weg statt zwei
Optionen, weniger bewegliche Teile. TLS-Modus in Cloudflare auf „Full (strict)".

SSH und der Studio-Tunnel laufen ausschliesslich über das Tailscale-Netz (seit Schritt 8), nie
über `api.drivers.one`.

### Schritt 12 — Echte Client-IP überall + Rate-Limiting-Ausweitung
**Vorbedingung:** Schritt 7, 10, 11. **Kosten:** keine. **Risiko bei Auslassen:** Rate-Limiting,
Fail2ban und jede IP-basierte Logik laufen gegen Cloudflares Edge-IP statt der echten Client-IP —
wirkungslos bis kontraproduktiv.

Hinter Cloudflares Proxy sieht der Origin-Server nur Cloudflares Edge-IPs; die echte Client-IP
steht im `CF-Connecting-IP`-Header. Das betrifft **mehr Stellen als nur Caddy/Kong/Fail2ban**:

1. **Caddy:** `trusted_proxies` auf Cloudflares veröffentlichte IP-Bereiche, akzeptiert
   `CF-Connecting-IP` nur von dort, reicht es als `X-Forwarded-For`/`X-Real-IP` weiter.
2. **Kong, konkret:** `KONG_TRUSTED_IPS` auf das interne Docker-Netz-CIDR von Caddy setzen (Kong
   vertraut nur Caddy als unmittelbarem Proxy-Hop, nicht Cloudflare direkt — Cloudflare→Caddy→Kong
   ist die echte Kette) und `KONG_REAL_IP_HEADER` auf `X-Forwarded-For` (bzw. `X-Real-IP`, je
   nachdem was Caddy setzt) — erst damit sieht Kongs eigenes Rate-Limiting (`limit_by: ip`,
   aktuell nur `/auth/v1/signup`/`/auth/v1/recover`) die echte Client-IP statt Caddys interne IP.
3. **GoTrue (Supabase Auth) hat eigenes, von Kong unabhängiges Rate-Limiting** (Login-Versuche,
   OTP, etc.) — auch das muss die echte Client-IP sehen, nicht Kongs interne IP. Der
   self-hosted GoTrue-Version an der konkreten, aktuell gepinnten Image-Version verifizieren,
   welche Env-Variable dafür zuständig ist (Namenskonvention je nach Version z. B. in Richtung
   `GOTRUE_RATE_LIMIT_HEADER` o. ä.) — **vor Umsetzung die tatsächliche Doku/den Source der
   gepinnten Version gegenprüfen**, nicht blind einen Variablennamen übernehmen.
4. **Next.js-Middleware:** falls dort IP-basierte Logik läuft (z. B. der Beta-Zugangsschutz aus
   Schritt 22 oder Admin-Bereich-Einschränkungen), muss sie denselben weitergereichten Header
   lesen, nicht `request.ip`/die nackte Verbindungs-IP, die hinter Caddy/Kong sonst falsch wäre.
5. **Cloudflare Turnstile, falls/wo verwendet:** beim Server-seitigen `siteverify`-Aufruf den
   `remoteip`-Parameter mit der echten Client-IP mitschicken (nicht weglassen, nicht Cloudflares
   Edge-IP) — verbessert Turnstiles Bewertung spürbar.
6. **Edge Functions:** jede Function, die aus dem Request eine Client-IP für eigene Zwecke liest
   (Rate-Limiting, Geo-Logik, Audit-Log), muss denselben durchgereichten Header lesen wie Kong,
   nicht den ersten verfügbaren `X-Forwarded-For`-Wert blind nehmen (der könnte je nach
   Hop-Reihenfolge mehrere IPs enthalten).

**Rate-Limiting über Auth-Routen hinaus ausweiten** (aus Version 1 zurückgeholt, jetzt mit
funktionierender echter IP als Voraussetzung) — konkrete zusätzliche Endpunkte:
- Kontaktformular/`request_contact()`-Pfad
- Melden-Funktionen (`report_listing`, `report_conversation`)
- `start_conversation()` (Chat-Threads eröffnen)
- Öffentliche Formulare ohne Login (Kontaktseite, falls dort ein direkter API-Call ohne Auth
  hängt)

Konkrete Limits bei Umsetzung festlegen (analog zu den bestehenden Werten in `kong.yml`:
Login 10/Min + 100/Std, Signup/Password-Recovery 5/Std).

### Schritt 13 — Fail2ban-Jails einrichten
**Vorbedingung:** Schritt 12. Details siehe `docker/scripts/fail2ban-go-live-notes.md` — Weg
A/B-Entscheidung, `sshd`-Jail (nur für den Tailscale-Zugang relevant), GoTrue-Login-Fehler-Jail,
mit der CF-Connecting-IP-Korrektur aus Schritt 12.

### Schritt 14 — Erststart-Reihenfolge: Storage-Schema vor Migrationen (fester Schritt)
**Vorbedingung:** Schritt 8, 10, 11. **Kosten:** keine. Real in Schritt 2 reproduziert.

1. **Nur** `db`, `storage` und `auth` starten: `docker compose up -d db storage auth` — **nicht**
   den gesamten Stack. `storage-api` legt bei seinem ersten Start sein eigenes `storage`-Schema
   (inkl. `storage.buckets`) selbst an, GoTrue das `auth`-Schema mit `auth.jwt()` (ab Migration
   0042 nötig; Korrektur 19.10.2026). Automatisiert: `docker/scripts/prod-first-start.sh`.
2. Verifizieren: `psql ... -c "\dn"` zeigt `storage`, `select count(*) from storage.buckets;`
   läuft ohne Fehler.
3. Alle Migrationen anwenden (Stand 06.10.2026: 0001–0039; Schritt 2 lief noch mit 0001–0038).
4. Erst danach den restlichen Stack hochfahren: `docker compose -f docker-compose.yml -f
   docker-compose.prod.yml up -d` — **auf Medium ohne Logs-Overlay** (`docker-compose.logs.yml`
   erst nach der Umstellung auf Large in Schritt 24a dazunehmen).

### Schritt 15 — Basis-Stack: Secrets, Deploy-Key, Build, Start
**Vorbedingung:** Schritt 1, 14. **Kosten:** keine zusätzlich.

- Neue Produktions-Secrets (nicht die lokalen Dev-Werte kopieren): `JWT_SECRET`,
  `ANON_KEY`/`SERVICE_ROLE_KEY` neu generiert, Studio-Passwort neu und nur alphanumerisch.
- ~~GitHub-Deploy-Key~~ — **entfällt (19.10.2026):** Deploy-Keys sind in der Organisation
  gesperrt. Code kommt per `docker/scripts/deploy-push.sh` über Tailscale (siehe „Deploy-Weg“ oben).
- `.env` nur auf dem Server selbst, initial per `scp`/`rsync` über das Tailscale-Netz übertragen.
- Postgres+Storage-Datenverzeichnisse auf ein eigenes Exoscale-Block-Storage-Volume.
- Keine Dev-/Testdaten: leere, saubere Produktions-DB, kein Seed-Skript.
- `docker compose build` für Next.js erst, **nachdem** die Produktions-`.env` auf dem Server liegt
  (Build-Zeit-Variablen, siehe Version 2).

### Schritt 16 — Betriebs-Hygiene: OS-Updates, Image-Pinning, Update-/Rollback-Ablauf
**Vorbedingung:** Schritt 8. **Kosten:** keine. *(Aus Version 1 zurückgeholt, in Version 2
versehentlich nicht mit übernommen.)*

- **OS-Sicherheitsupdates:** `unattended-upgrades` (oder das Exoscale-Image-Äquivalent) auf dem
  Host-Betriebssystem einrichten, mindestens für Sicherheitspatches automatisch — der
  Docker-Compose-Stack selbst wird dadurch nicht angefasst, nur das zugrundeliegende OS.
- **Gepinnte Image-Versionen:** alle Supabase-Images in `docker-compose.yml`/
  `docker-compose.logs.yml` bleiben auf festen Versionen (kein `:latest`) — bereits so im Repo,
  hier nur als Produktionsregel bestätigt: ein Update ist immer eine bewusste, einzelne
  Versionsänderung, kein stiller Drift bei `docker compose pull`.
- **Update-Ablauf:** vor jedem Image-Update ein Backup (Schritt 17) plus Notiz der zuvor
  gepinnten Version (z. B. Commit-Message oder kurzer Eintrag in `docker/CHANGELOG.md`-Stil).
- **Rollback-Ablauf:** `git revert` der Versionszeile in `docker-compose.yml` plus
  `docker compose up -d` — funktioniert nur sauber, wenn die vorherige Version wirklich dokumentiert
  war (siehe Update-Ablauf).

**Fund 12.10.2026 (gilt für jedes Update der Edge Functions):** Nach dem Neuerstellen des
Functions-Containers erreicht die Datenbank (pg_net) die Functions bis zu etwa 60 Sekunden nicht,
weil sie die alte Container-Adresse zwischenspeichert. In dieser Zeit gehen Auth-Mails ohne
Fehlermeldung verloren, und Cron-Aufträge schlagen fehl. Nach einem Update deshalb warten, bis ein
Aufruf aus der Datenbank wieder durchgeht, wie in `docker/scripts/rotate-secret.sh` (`wait_pgnet`).
Details: `docs/schluesselwechsel.md`.
**Dauerhaft behoben am 12.10.2026 (Migration 0052, Warteschlange `private.function_calls`):** Alle
Aufrufe aus der Datenbank an die Functions (Auth-Mails, 2FA-Reset-Mail, alle Sweeps, Kursabruf)
werden gespeichert, sofort gesendet und bei Fehlschlag wiederholt (alle 5 s geprüft, Abstand
10 s, 20 s, 40 s … bis 10 min, höchstens 10 Versuche). Belegt mit echten Passwort-Mails, alle bei
Resend als zugestellt gelesen: Mail sofort nach `docker restart`, zweimal nach dem Neuerstellen, eine
Mail während 45 s Stillstand (4 Versuche), und der frühere Verlustfall exakt nachgestellt: neue
Container-IP, alte IP durch einen Platzhalter belegt, erster Versuch ins Leere, zweiter nach 19 s
zugestellt. Fehlerhafte Anfragen (400) werden nicht wiederholt, Status `failed`.

**Protokoll-Fristen (Datenschutzerklärung, 13.10.2026):** Caddy-Zugriffsprotokolle werden nach
14 Tagen gelöscht (`roll_keep_for 336h` in `docker/Caddyfile.prod`). Für die Docker-Protokolle der
Supabase-Dienste auf dem Server `/etc/docker/daemon.json` mit
`{"log-driver": "json-file", "log-opts": {"max-size": "20m", "max-file": "5"}}` anlegen und Docker neu
starten (höchstens 100 MB je Dienst, laufend überschrieben). Prüfung:
`docker info --format '{{.LoggingDriver}}'` und `docker inspect <container> --format '{{.HostConfig.LogConfig}}'`.

### Schritt 17 — Backup: restic (clientseitig verschlüsselt) nach Genf
**Vorbedingung:** Schritt 9, 15. **Kosten:** keine zusätzlich (Storage-Kosten bereits in Schritt 9).

**Werkzeug-Wechsel gegenüber Version 2:** `restic` statt `rclone`/`mc mirror` — restic
verschlüsselt clientseitig, bevor irgendetwas den Server verlässt; Exoscale (der
Speicheranbieter) bekommt nur Chiffretext zu sehen, nie den Klartext oder den
Entschlüsselungs-Schlüssel.

- **Umfang:** Postgres-Dump/-Basisbackup + WAL **und** die Storage-Dateien (Inserat-Fotos) —
  **mit Ausnahme der Verifizierungsdokumente**, siehe unten.
- **Korrektur 06.10.2026, Ausschluss im Skript:** storage-api legt Buckets unter
  `<tenant>/<global-bucket>/<bucket>/` ab (lokal `storage/stub/stub/…`). Der ursprüngliche
  Ausschluss `storage/verification-documents` hat deshalb nichts ausgeschlossen. Ein echter
  restic-Lauf (Container `restic/restic:0.17.3`, Testdaten) zeigte die Ausweis-Datei im Snapshot.
  `docker/scripts/restic-backup.sh` schliesst jetzt `storage/*/*/verification-documents` aus.
  Ausserdem bricht das Skript ab und meldet „down" an Kuma, falls ein Snapshot trotzdem
  `/verification-documents/` enthält. Beides mit demselben Testaufbau geprüft: der Fix entfernt
  die Datei, die Schutzprüfung schlägt beim alten Muster an. **In Schritt 18 auf dem echten
  Server nochmals prüfen** (`restic ls latest | grep verification-documents` muss leer sein).
- **Schlüssel-Ablageort (wie gewünscht konkret benannt):**
  1. Das restic-Repository-Passwort liegt in `docker/.env` auf dem Server — notwendig, damit der
     automatisierte Backup-Cron-Job unbeaufsichtigt laufen kann. Schutzniveau: dasselbe wie jedes
     andere Server-Secret (kein öffentlicher Zugang ausser Tailscale, siehe Fix-Entscheidung 8).
  2. **Zusätzlich eine zweite, unabhängige Kopie** ausserhalb des Servers **und** ausserhalb von
     Exoscale — **entschieden (06.10.2026): Eintrag in Proton Pass (Tresor „drivers.one
     Infrastruktur") plus Ausdruck im Firmentresor.** Der Schlüssel wird erst in diesem Schritt
     erzeugt und Marc genau einmal zum Übertragen angezeigt. **Er erscheint nie im Repo, in einem
     Log oder im Chat-Verlauf.** Deshalb erzeugt und zeigt Marc ihn **in seinem eigenen
     Terminal** (Tailscale-SSH auf den Server), nicht über ein Claude-Code-Werkzeug — dessen
     Ausgabe würde im Sitzungsprotokoll landen. Claude liefert nur den Befehl, der den Schlüssel
     auf dem Server erzeugt, in `docker/.env` schreibt und einmal anzeigt. Danach Terminal leeren.
- **Verifizierungsdokumente (Ausweis/Selfie) — entschieden: Option A, nicht sichern (02.10.2026).**
  Diese Dokumente sind die sensibelsten personenbezogenen Daten im ganzen System (amtlicher
  Ausweis + Selfie). Datensparsamkeit spricht dagegen, davon zusätzliche, länger lebende Kopien
  in einem Backup zu halten. Fällt die primäre Storage aus, ist die Konsequenz „betroffene
  verifizierte Nutzer:innen laden ihren Ausweis einmal erneut hoch" — unangenehm, aber kein
  Geschäftsrisiko, anders als der Verlust aller Inserats-/Transaktionsdaten. (Option B — kurze
  eigene Retention — war die Alternative, falls ein Compliance-Grund dagegengesprochen hätte;
  entfällt damit.)
  - **Für die Datenschutzerklärung — Satz vorbereitet, als To-do erfasst** (siehe
    `docs/freigabekriterien-store.md` Punkt 7): Ergänzung zu Abschnitt 9 „Aufbewahrungsdauer",
    noch nicht live eingefügt, da die Produktions-Backup-Infrastruktur (dieser Schritt) selbst
    noch nicht existiert — der Satz muss erst stimmen, wenn er veröffentlicht wird:
    > „Verifizierungsdokumente (Ausweis/Selfie): werden nach Abschluss der Prüfung gelöscht,
    > keine darüberhinausgehende Aufbewahrung — auch nicht in Backups, da diese Dokumente bewusst
    > von der Backup-Sicherung ausgenommen sind."
- **Retention für alles Übrige** (DB + normale Storage-Dateien) — **entschieden: 30 Tage tägliche
  Snapshots + 12 Wochen wöchentlich** (02.10.2026, wie vorgeschlagen), restic unterstützt das
  direkt über
  `restic forget --keep-daily 30 --keep-weekly 12` + `restic prune` — bewusst einfach gehalten
  für die aktuelle Grösse, bei Bedarf später erweiterbar.

### Schritt 18 — Restore-Test, vollständig
**Vorbedingung:** Schritt 17. **Kosten:** keine. **Muss vor Go-Live grün sein.**

**Klarstellung (kein Widerspruch zu „PITR später" am Ende dieses Dokuments):** Dieser Test prüft
den **täglichen Snapshot-Restore** (Postgres-Basisbackup + WAL-Replay bis zum letzten Snapshot,
plus die Storage-Dateien aus dem restic-Repository in Genf) — das ist die Backup-Strategie, die
jetzt live geht. Point-in-Time-Recovery (Wiederherstellung auf einen beliebigen Zeitpunkt
zwischen zwei Snapshots) ist eine **spätere Erweiterung derselben WAL-Infrastruktur**, kein
Ersatz für diesen Test und nicht Voraussetzung für den Go-Live — beides schliesst sich nicht aus,
PITR kommt einfach später obendrauf.

Voller Restore **beider** Teile gegen eine frische Testumgebung, gegen das **echte** Genf-Ziel —
ein alter Test gegen die lokale Umgebung sagt nichts über die neue restic-Kette aus.

**Seit 19.10.2026 monatlich und automatisch** (Entscheid Marc; Kuma-Push-Monitore erlauben höchstens
24 Tage): `docker/scripts/restic-restore-test.sh`, Cron am 1. jedes Monats 04:30 UTC, Push an Kuma
„Restore-Test“ (Intervall 2 073 600 s), Protokoll `/var/log/driversone-restore-test.log`. Erster Lauf
19.10.2026 grün (Snapshot `51c6d281`, 15 s, 1 Wegwerf-Konto vollständig wiederhergestellt).
**Wichtig für eine echte Wiederherstellung:** Das frische `supabase/postgres`-Image legt ein älteres
`auth`- und `storage`-Schema selbst an; vor dem Laden des `pg_dumpall` beide mit
`drop schema if exists auth cascade; drop schema if exists storage cascade;` entfernen, sonst fehlen
GoTrues Tabellen (Konten). Das Skript macht es so.
(Ursprünglich: Entscheid DX26 vom 25.08.2026, vor Go-Live und danach quartalsweise; die
Datenschutzerklärung nennt die regelmässige Prüfung der Wiederherstellung.)
Ergebnis monatlich mit Datum, Snapshot-ID und Dauer in `docs/wartungskalender.md` eintragen. Zwei
Erinnerungen bzw. Alarme:

- **Kalender:** `docs/restore-test-erinnerung.ics` importieren (am 2. jedes Monats 09:00: Kuma
  prüfen, Ergebnis eintragen). Ersetzt den früheren Quartalstermin (gleiche UID, `SEQUENCE:1`).
- **Uptime Kuma:** Push-Monitor „Restore-Test“, Heartbeat-Intervall 2 073 600 s (24 Tage, Maximum
  von Kuma). Das Skript meldet `up` bzw. `down` mit Grund. Bleibt die Meldung aus, wird der Monitor
  rot. Die Push-URL (`RESTORE_TEST_PUSH_URL` in `docker/.env`) enthält ein Token: nicht ins Repo,
  nur in Kuma, `.env` und Proton Pass.

### Schritt 19 — Externe Dienste
**Vorbedingung:** Schritt 15. **Kosten:** keine zusätzlich.

- Stripe-/RevenueCat-Webhook-URLs auf die echte Produktionsdomain umstellen (aktuell ngrok).
- ~~Google-Maps-API-Key~~ — **entfällt (19.10.2026):** Google Maps wird nirgends verwendet (Web, App, Functions geprüft); Variablen entfernt.
- Separate Produktions-Keys pro Dienst (Stripe, RevenueCat, Resend, Sentry der App,
  Anthropic) — keine Dev-Keys weiterverwenden.
- Sentry `environment=production` für die App. Die Website und die Edge Functions haben kein Sentry (19.10.2026 geprüft; `SENTRY_DSN`/`NEXT_PUBLIC_SENTRY_DSN` entfernt).
- Check: keine Server-Secrets versehentlich als `NEXT_PUBLIC_*`.
- Edge-Function-Secrets auf dem Produktionsserver setzen (`supabase secrets set` o. Äquivalent).
- **Stripe-Dashboard (wartet auf Marc):** Stripe Tax aus, keine Standard-Steuersätze, keine
  MWST-Nummer im Rechnungskopf — IXIO AG ist nicht MWST-pflichtig (07.10.2026); der Code weist
  keine MWST aus (geprüft, siehe CX20-Konzept Abschnitt 13).
- **CX20 (seit 07.10.2026):** nach dem ersten Login von Marc einmalig das Superadmin-Flag per SQL
  setzen (`docs/cx20-sales-provisionen-konzept.md` Abschnitt 12). Kursabruf `fetch-fx-rates` läuft
  per pg_cron. **Monitoring:** Kuma-Alarm, wenn der neueste EZB-Kurs in `fx_rates` älter als 4 Tage
  ist (Schritt 23). **Sobald die Produktion steht (Marc, 12.10.2026, nach Schritt 24):**
  Sandbox-Freigabeliste unter `/admin/einstellungen` befüllen (App-Review-Demokonto(s), Marcs
  Testkonto); `REVENUECAT_SANDBOX_ALLOWED_USERS` in Produktion **leer** lassen.
- **Cloudflare Turnstile für die KI-Suche** (seit 06.10.2026): in Cloudflare ein Turnstile-Widget
  für die Produktionsdomain(s) anlegen. Site Key → `NEXT_PUBLIC_TURNSTILE_SITE_KEY` (Next.js,
  öffentlich, Build-Zeit), Secret → `TURNSTILE_SECRET_KEY` (`docker/.env`). 🔐 Secret in Proton
  Pass. Lokal laufen Cloudflares Test-Keys. Ohne Secret liefert `ai-search` 500 (bewusst
  gesperrt). `AI_SEARCH_DAILY_LIMIT` (Standard 300 Aufrufe/Tag) mit Marc festlegen.
- **`INTERNAL_FUNCTIONS_SECRET`** (seit 06.10.2026, siehe Übergabe „Sicherheitsfix Edge
  Functions") neu für Produktion erzeugen und an **drei** Stellen identisch setzen:
  `docker/.env`, `.env` des Next.js-Containers (server-only, nie `NEXT_PUBLIC_*`) und
  `private.hook_secrets` (`internal_functions_secret`). Fehlt einer davon, schlagen
  Mails/Sweeps mit 401 fehl. Prüfen: `pg_net`-Aufruf mit `private.internal_function_headers()`
  liefert nicht 401.
- ~~Edge-Function-Abhängigkeiten auf Lücken prüfen~~ — **erledigt 12.10.2026:**
  `docker/volumes/functions/deno.json` + `deno.lock` (gemeinsam für alle Functions, `frozen`).
  - **Gepinnt:** alle direkten Importe exakt auf die bisher laufenden und getesteten Versionen
    (vorher schwebend `supabase-js@2`, `jose@6`, `@std/encoding@1`; frisch aufgelöst wäre
    supabase-js 2.117.3 statt 2.112.4 gekommen). Dazu 121 npm-Pakete mit Prüfsummen.
    `react-dom` ist per Import in `_shared/emails/render.ts` auf 19.2.8 gepinnt, sonst würde
    19.3.0 aufgelöst, das nicht zu react 19.2.8 passt.
  - **Nachweis, dass die Edge Runtime v1.74 das Lockfile durchsetzt** (Testcontainer):
    Mit Lock wird die gepinnte Version geladen, ohne Lock die neueste. Bei falscher Prüfsumme
    startet die Function nicht. Die Datei im übergeordneten Ordner wird gefunden.
  - **Regression mit/ohne Lock identisch** (`fn_auth_tests`, `ai_search_tests`; Abweichungen
    nur durch Rate-Limits), 2FA-Reset inkl. Mail-Rendering 30/30.
  - **Hinweis:** Beim ersten Start nach dem Scharfschalten scheiterte der Boot einmal, weil
    der alte Paket-Cache eine Version nicht kannte. Docker startete neu, danach sauber.
    Auf dem frischen Produktionsserver gibt es diesen alten Cache nicht.
  - **Prüfung:** `node docker/scripts/check-edge-deps.mjs` (OSV-Datenbank inkl. GitHub
    Advisories) und GitHub Actions `edge-deps.yml` bei jeder Änderung an den Functions und
    wöchentlich. Stand 12.10.: 1 Treffer, `prismjs` 1.29.0 (mittel, DOM Clobbering, nur im
    Browser relevant), als bewertet eingetragen. Erster CI-Lauf (#1, Commit `d7c6b83`) grün, 11 s
    (Screenshot Marc, 12.10.2026).
  - **Lock neu erzeugen** nach einer Import-Änderung: im Ordner `docker/volumes/functions`
    `docker run --rm -v "$PWD:/app" -w /app denoland/deno:2.9.7 install --entrypoint */index.ts`
    (vorher `frozen` kurz auf `false`), danach die Tests.

### Schritt 19a — Launch-Pflicht: Admin-2FA und RevenueCat-Sandbox (Marc, 06.10.2026)
**Vorbedingung:** keine (Code-Arbeit, lokal). **Muss vor Go-Live grün sein.**

1. **Pflicht-2FA für den gesamten Admin-Bereich** (DX14/9l) — **erledigt 06.10.2026**, lokal belegt.
   Vier Ebenen: `/login` → `/login/2fa` (Code-Abfrage bzw. Einrichtung beim ersten Login, kein
   Deaktivieren), Proxy (`/admin/*` nur mit `aal2`), Admin-Layout/`getCurrentAdmin()` (ohne `aal2`
   keine Bereiche), Datenbank (`has_permission()` verlangt `aal2`, Migration 0042) und
   `requireAdmin` in den Edge Functions (`create-partner-user` jetzt auch darüber).
   Belege:
   - **Vorher:** Admin mit reiner Passwort-Sitzung → `has_permission` = `true`.
   - **API, 10/10:** `has_permission` für 3 Bereiche: aal1 `false`, aal2 `true`, Member `false`.
     RLS-Schreibzugriff auf `company_settings`: aal1 0 Zeilen, Member 0, aal2 1.
     `stripe-refund-event`, `create-partner-user`, `send-newsletter`: aal1 → 403 „2FA
     erforderlich.", aal2 → 400 (Prüfung bestanden).
   - **Browser (Playwright, `next dev`), 12/12 + 4/4:** Passwort → `/login/2fa`; falscher Code →
     Fehlermeldung; richtiger Code → Backoffice; aal1-Sitzung auf `/admin`, `/admin/events`,
     `/admin/marketing-content` → umgeleitet; Member → „kein Zugang"; Member-`/konto` unverändert.
     Wegwerf-Admin ohne 2FA: Einrichtung mit QR, `/admin` vor Abschluss gesperrt, danach Zugang,
     genau 1 verifizierter und 0 unverifizierte Faktoren trotz Neuladen (Konto danach gelöscht).
   - Dabei gefundener und behobener Fehler der neuen Seite: React-StrictMode rief `enroll()`
     doppelt auf (QR und Faktor passten nicht zusammen); jetzt einmalig, alte unverifizierte
     Faktoren werden vorher entfernt.
   - `test-admin` hat jetzt einen TOTP-Faktor; das Secret steht in der gitignorierten
     `docker/scripts/TEST-ACCOUNTS.md` (für Gerätetests in eine Authenticator-App übernehmen).
2. **RevenueCat-Sandbox trennen** — **erledigt 06.10.2026**, lokal belegt. `revenuecat-webhook`
   wertet `event.environment` aus. Sandbox-Events (oder fehlendes Feld) bleiben ohne Wirkung,
   ausser die User-ID steht in `REVENUECAT_SANDBOX_ALLOWED_USERS`. Was ein erlaubter Sandbox-Kauf
   freischaltet, ist markiert (`profiles.pbc_is_sandbox`, `event_tickets.is_sandbox`, Migration
   0043). Eine echte Zahlung (RevenueCat PRODUCTION oder Stripe) setzt die Markierung zurück.
   **Warum eine Freigabeliste statt „Sandbox immer ignorieren":** Apple testet In-App-Käufe beim
   App-Review in der Sandbox, auch gegen das Produktions-Backend. Ohne Freigabe für das
   Review-Demokonto könnte der Reviewer den Private Buyers Club nicht freischalten (Ablehnungsrisiko).
   **Produktion:** Liste = nur App-Review-Demokonto(s) und interne Tester (wartet auf Marc: welche
   Konten), nie `*`. Lokal steht `*`, damit Gerätetests weiter funktionieren.
   Belege, 9/9 PASS (Zustand von `test-member` vorher gesichert und exakt wiederhergestellt,
   temporäres Test-Event wieder gelöscht):
   - Liste leer: SANDBOX-Kauf, Kauf ohne `environment`, SANDBOX-Ticket → `ignored_sandbox`,
     Profil/Tickets unverändert. PRODUCTION-Kauf → `pbc|active`, nicht markiert. PRODUCTION-Ticket
     → bezahlt, nicht markiert.
   - Liste = `test-member`: SANDBOX-Kauf → frei und markiert, SANDBOX-Ticket → markiert, danach
     PRODUCTION-Verlängerung → Markierung entfernt, SANDBOX-Kauf von `test-verified` (nicht auf
     der Liste) → wirkungslos.
   - Nebenbefund, nicht geändert: `stripe-webhook` setzt bei der Aktivierung
     `pbc_payment_source` nicht auf `stripe` (bleibt z. B. `revenuecat` von früher). Für CX20
     relevant, dort einplanen.

3. **Kunden-2FA (Marc, 06.10.2026)** — **erledigt 06.10.2026** (Web + Server, App-Code fertig).
   Regeln: Wer einen verifizierten TOTP-Faktor hat, muss bei jedem Login den Code eingeben (`aal2`).
   Verified/Private Buyers Club ohne Faktor muss 2FA einrichten. Deaktivieren dürfen nur Member.
   - **Server (Migration 0044):** `public.enforce_mfa_aal()` als `PGRST_DB_PRE_REQUEST` (alle
     REST-Tabellen/-RPCs), restriktive Policies auf `messages` (Realtime) und `storage.objects`;
     `requireUser`/`mfaDenied` in den Edge Functions (inkl. `send-message`, Checkout, Kündigung).
   - **Web:** `/anmelden` → `/anmelden/2fa` (gemeinsame `TotpCodeForm` mit `/login/2fa`); Proxy
     auf allen Seiten (aal1 mit Faktor → Code-Abfrage mit `next=`, nur gleiche Website);
     Verified/Private Buyers Club ohne Faktor → `/konto/sicherheit` in `/konto`, `/nachrichten`,
     `/neues-inserat`.
   - **App:** Bildschirm `zwei-faktor` (Code bzw. Einrichtung per `otpauth://`-Link oder
     Schlüssel), Sperre im Tab-Layout vor jedem Datenzugriff, Push-Registrierung erst nach dem Code.
   Belege:
   - **API 8/8 (zweimal):** `test-verified` (hat 2FA) aal1/aal2/Member ohne 2FA: Listings, eigenes
     Profil, RPC 403/200/200; Avatar-Upload aal1 abgelehnt, aal2 erlaubt (Testdatei danach
     entfernt); RLS auf `messages` aal1 0 / aal2 15 Zeilen; `send-message`, `stripe-checkout-pbc`,
     `import-from-url` aal1 → 403 „2FA erforderlich.", aal2/Member → Prüfung bestanden.
   - **Web-Browser 17/17:** Code-Abfrage nach Passwort, falscher/richtiger Code, aal1-Sitzung auf
     `/`, `/kaufen`, `/nachrichten`, `/konto` → Code-Abfrage, `next=` führt zur Zielseite,
     `next=//evil.example` wird ignoriert, kein „Deaktivieren" für Verified, Private Buyers Club
     ohne 2FA → Einrichtung (öffentliche Seiten frei), Member und Abgemeldete unverändert.
     Admin-Regression 12/12 und Ersteinrichtung 4/4.
   - **App 20/20** (Node, mit der App-eigenen `supabase-js` 2.115.0 und derselben Aufruffolge wie
     `zwei-faktor.tsx`): Entscheidungstabelle 7/7; Code-Abfrage, Einrichtung (`test-pbc` danach
     wieder ohne Faktor), Member unverändert; Biometrie-Login: Refresh-Token einer aal2-Sitzung
     bleibt aal2, eines aus der aal1-Phase gibt keinen Zugang.
   - **Wartet auf Marc: Gerätetest** mit neuem Build (Build 12) und ngrok. `test-verified`: Secret
     aus `TEST-ACCOUNTS.md` in eine Authenticator-App, Login → Code → Tabs. `test-pbc`: Login →
     Einrichtung über „In Authenticator-App öffnen" → Code → Tabs. Biometrie-Login danach.
   - Nicht im Umfang: Wiederherstellung bei verlorenem Gerät (Backup-Codes) — heute nur über
     den Support (Faktor per Service-Role löschen).
   - **Entscheid Marc, 07.10.2026 — zweiter Faktor:** Admins (inkl. Sales) **nur
     Authenticator-App (TOTP)**. Kund:innen ab Verified **wahlweise App oder SMS**. Kein E-Mail-Code
     (das Postfach ist zugleich der Weg für „Passwort vergessen", also kein unabhängiger zweiter
     Faktor; Supabase kennt E-Mail nicht als MFA-Faktor). SMS nutzt den in Supabase eingebauten
     Telefon-Faktor über Twilio (für die Telefonverifizierung 9c ohnehin geplant). **Noch nicht
     gebaut.** Vorbedingungen: Twilio-Konto (Kosten pro SMS → HALT, Marc), Datenresidenz-Rücksprache
     (Twilio ist ein US-Anbieter; steht bereits in der Datenschutzerklärung). Statt Backup-Codes:
     **„2FA zurücksetzen" durch den Superadmin, gebaut 12.10.2026** (Migration 0051, `/admin/team`):
     nur Superadmin mit aktiver 2FA, nie die eigene; Protokoll wer/wen/wann/Begründung
     (`mfa_reset_log`, nur lesbar für den Superadmin, für niemanden schreib- oder löschbar); alle
     Faktoren und Sitzungen der Person werden entfernt; Info-Mail E8 „zurückgesetzt" an die
     Login-Adresse (aus der Datenbank per pg_net, kein Aufrufer kann sie auslassen); beim
     nächsten Login ist die Neueinrichtung Pflicht, auch für Members (`mfa_reenrollment`, erledigt
     sich mit dem neuen Faktor von selbst). Belege: API/DB-Test 30/30, Klicktest 17/17, Mail bei
     Resend als zugestellt gelesen, App-Regel 6/6. In der App wirksam ab Build 13.
   - **Gerätetest Build 12 (Android, versionCode 14, Commit `04037e2`), 07.10.2026, Marc:**
     1. `test-verified` Code-Abfrage — **ok** (Log: Login 16:28, falscher Code 16:29 abgelehnt,
        richtiger Code 16:36 akzeptiert; 0 ungelesene Nachrichten korrekt).
     2. `test-pbc` 2FA-Einrichtung in der App — **ok** (Faktor 16:39, Code bestätigt 16:44, genau
        ein verifizierter Faktor, keine Reste).
     3. `test-member` ohne 2FA — **ok**.
     4. Biometrischer Login — **wartet auf ein anderes Gerät** (Testgerät ohne Fingerabdruck/
        Gesichtsentsperrung; die App blendet den Schalter dann bewusst aus).
     5. Push + Zähler + Deep-Link — **ok** (Nachricht „hallo background" 16:52 von `test-member` im
        Web; Push kam an, Tab zeigte 1, Antippen öffnete den Chat; bestätigt auch den
        Deep-Link-Fix aus `85aee3a`).
     6. Allgemein (Tabs, Inserat mit Fotos) — **ok**.
     ngrok und Web danach gestoppt (Endpunkt antwortet 404).

### Schritt 20 — Auth-Konfiguration + Redirect-Allowlist + Mail-Flows
**Vorbedingung:** Schritt 7, 15. **Kosten:** keine.

`SITE_URL`/`URI_ALLOW_LIST` auf die Produktionsdomains + mobiles Deep-Link-Schema umstellen.
Danach alle vier E-Mail-Link-Flows (Registrierung, Team-Einladung, Partner-Konto, Legacy-Login)
echt auf Prod wiederholen.

**Sitzungsdauer (Marc, 13.10.2026):** spätestens 30 Tage nach der Anmeldung mit Passwort (und
2FA-Code) ist wieder eine volle Anmeldung nötig, auch hinter der Biometrie-Sperre der App.
`docker/.env`: `AUTH_SESSIONS_TIMEBOX=720h` (→ `GOTRUE_SESSIONS_TIMEBOX` in
`docker/docker-compose.yml`, Standardwert dort ebenfalls `720h`). Prüfung auf dem Server:
`docker exec supabase-auth printenv GOTRUE_SESSIONS_TIMEBOX` → `720h`, oder
`python tests/api/session_timebox_test.py` → `1/1 PASS`.

### Schritt 21 — Realtime-Retest auf Prod
**Vorbedingung:** Schritt 15, 20. Die real verifizierten Nachrichten-Realtime-Flows (CX18) nach
dem Prod-Deploy erneut echt durchspielen.

### Schritt 22 — Beta-Schutz
**Vorbedingung:** Schritt 15. `noindex, nofollow` + Zugangsschutz (Basic Auth/Cookie-Gate) für
`beta.drivers.one`.

### Schritt 23 — Uptime Kuma verdrahten
**Vorbedingung:** Schritt 9, 15. Monitoring vom Genf-Host gegen `https://api.drivers.one`.

**Neu (12.10.2026): Warteschlange der Function-Aufrufe.** Alarm, wenn in `private.function_calls`
ein Eintrag den Status `failed` hat oder ein `pending`-Eintrag älter als 30 Minuten ist (Mail oder
Sweep endgültig nicht zugestellt). Umsetzung zum Beispiel als Push-Monitor aus einem pg_cron-Job.

**Neu, zwei zusätzliche Monitore:**
- **Backup-Heartbeat:** der restic-Cron-Job (Schritt 17) pingt nach jedem erfolgreichen Lauf
  einen Kuma-„Push"-Monitor an; bleibt der Ping über das erwartete Intervall hinaus aus, schlägt
  Kuma Alarm — macht ein stillschweigend ausbleibendes Backup sichtbar, statt es erst beim
  nächsten Restore-Bedarf zu bemerken.
- **Speicherplatz-Alarm:** Monitor auf freien Plattenplatz des Hauptservers (Block-Storage-
  Volume) und, falls per API abfragbar, auf die Bucket-Grösse in Genf — Alarm vor einem
  „Disk full"-Ausfall, nicht erst danach.

### Schritt 24 — **HALT — Marc bestätigt:** Store-Build-Umstellung
**Vorbedingung:** Schritt 15, 20, 21. **Risiko:** betrifft laufende Store-Builds.
**Rollback:** EAS-Env-Variable zurück auf den vorherigen Wert.

`EXPO_PUBLIC_SUPABASE_URL` von ngrok auf `https://api.drivers.one` umstellen — erst jetzt.
Alle Stellen (Server-`.env`, Web, EAS inkl. neuem Anon-Key, Webhooks, App-Links) als Checkliste:
`docs/cx19-umstellung-api-domain.md` (vorbereitet 12.10.2026).

**Erledigt 22.10.2026 (Marc: „Schritt 24 abgeschlossen“).** Teilschritte a–e und Gerätetest siehe Tabelle oben
(Zeilen „Schritt 24 a/b“ bis „Push-Protokoll“): EAS production auf `https://api.drivers.one` mit Anon-Key `2de9208bbc`,
RevenueCat- und Stripe-Webhook auf api.drivers.one (Tests 200), ngrok vollständig entfernt, Build 21 (Play intern)
geprüft (`mobile/scripts/check_store_build.py` 10/10), Gerätetest: Login mit 2FA, Design, Nachricht App→Web, Push
(nach Fix 0076), Sandbox-Kauf APP-ABO (`pbc_is_sandbox`, keine Provision, Founding 0/30). Offen, verschoben:
Biometrie (Gesamttest). **Nächster Build erst vor der Store-Einreichung**, dann mit `EXPO_PUBLIC_SITE_URL =
https://drivers.one`, Abmelden mit Token-Entfernung und Build-Sperre (`docs/freigabekriterien-store.md` 12b, 15a).

### Schritt 24a — **HALT — Marc bestätigt (Kosten):** Hauptserver auf Large umstellen
**Zeitpunkt:** vor dem öffentlichen Launch, nach Store-Review. **Kosten:** Large statt Medium
(Preis im Portal prüfen). **Ausfall:** kurzer Neustart, wenige Minuten.
**Rollback:** zurück auf Medium (gleicher Ablauf).

1. Ankündigen bzw. ruhige Zeit wählen, Uptime-Kuma-Monitore für die Dauer pausieren
   (Wartungsfenster), damit kein Fehlalarm entsteht.
2. Vorher ein Backup (Schritt 17) laufen lassen und den Heartbeat in Kuma prüfen.
3. `exo compute instance stop driversone-prod-zurich --zone ch-dk-2`
4. `exo compute instance scale driversone-prod-zurich standard.large --zone ch-dk-2`
5. `exo compute instance start driversone-prod-zurich --zone ch-dk-2`
6. Prüfen: `free -h` zeigt ~8 GB, `nproc` 4, alle Container `healthy`, Tailscale verbunden,
   `https://api.drivers.one` antwortet, Kuma grün. Systemdisk und Block-Storage-Volume bleiben
   unverändert (Scale ändert nur CPU/RAM).
7. Optional jetzt das Logs-Overlay (`docker-compose.logs.yml`) dazunehmen.

### Schritt 25 — Abschluss-Check
Gegen `docs/freigabekriterien-store.md` gegenprüfen und aktualisieren.

### Folgeschritt FP1 — **HALT — Marc bestätigt:** Fix-Paket Block 1 ausspielen (nach Gesamttest 1i)

Gebaut und lokal getestet am 23.10.2026 (Commits `0341d69`, `8f8a475`, `3f7f4a9`, `b27604a`,
`3d63977`; Übersicht in `docs/spezifikation-abweichungen.md` D32/D33). Fix-Paket 2 (Clubs als
Dashboard F31, Zusammenarbeit-Formular F32, D34/D35) am 29.10.2026 dazugekommen und kommt im
selben Schritt mit. Ausspielen erst nach
Teil 1i, damit sich während des Tests nichts ändert. Ändert Produktionsdaten (Fahrzeugliste,
Spalte `vehicle_interests`) — daher Backup und Zeilenzahlen.

**Ausgespielt am 29.10.2026 (Marc OK):** Backup Snapshot `1576d49e` (Check ohne Fehler);
Server auf `a71a5a8`; vorher 105 Marken / 408 Modelle / 9 Inserate. 0078: `clean_vehicle_name`
vorhanden. 0079: NOTICE „76 Marken, 302 Modelle, davon 15 AMG-Modelle unter Mercedes-Benz“.
0080: `vehicle_interests` weg. 0081: 9 von 9 Inseraten CHF mit `price_original` = `price`.
0082: 1 Club = 1 Einladungs-Token. 0083: bestehende Anfrage (1) erhalten. 0084: Buckets wie
geplant (`club-images` 5 MB). Nur NOTICE „does not exist, skipping“ (drop if exists). Functions
neu gestartet, pg_net nach 10 s Status 200. Web gebaut (Image 14:31 UTC, healthy, neue Routen
und F34-Code im Build). F34-Kontrolle C-01 ok: Caddy 14:33:23 UTC zwei POST
`/konto/verifizierung` mit 200 (369 bzw. 799 Byte), Antrag mit Datei im Speicher.

1. Backup: `sudo sh /mnt/data/driversone/docker/scripts/restic-cron.sh`, Snapshot-ID notieren.
2. Code: `sh docker/scripts/deploy-push.sh` aus dem sauberen, gepushten `main` (Klon
   `deploy-clone`, vorher `git pull --ff-only`). Bringt auch die Edge Functions
   (`send-trigger-email` mit E41-Hinweis und neuer E44, `import-from-url`, `ai-search`).
3. Migrationen **in dieser Reihenfolge**, je mit `ON_ERROR_STOP`:
   - `0078_vehicle_entry_review.sql` (F20/F23) — Prüfung: Funktion
     `private.clean_vehicle_name` vorhanden.
   - `0079_vehicle_catalog_trim.sql` (F22/F15, eine Transaktion) — Erwartung laut Zählung
     23.10.2026: Marken **105 → 76** (28 Massenmarken + Mercedes-AMG), Modelle **408 → 302**
     (100 Alltagsmodelle + 6 AMG-Alltagsmodelle; 15 AMG-Modelle ziehen zu Mercedes-Benz um);
     1 Such-Anfrage „Mercedes-AMG“ wird Mercedes-Benz; 0 Inserate betroffen. Die Migration
     meldet die Zahlen per NOTICE; weicht etwas ab → HALT.
   - `0080_fix_package_block1.sql` (F24 Foto-Löschrecht, F7 Spalte `vehicle_interests` weg —
     1 Profil hatte Einträge —, F25, F27, F13, F6, F17, F18).
   - `0081_listing_currency.sql` (F9) — Erwartung: `price_original` = `price` für alle
     bestehenden Inserate, `currency` = CHF.
   - `0082_clubs_dashboard.sql` (Fix-Paket 2, F31 Clubs als Dashboard, eine Transaktion) —
     Erwartung: bestehende Clubs bleiben mit Zugang „offen“, jeder Nicht-System-Club hat danach
     eine Zeile in `club_invite_tokens`; neuer öffentlicher Bucket `club-images` (5 MB,
     JPG/PNG/WebP). Prüfung: `select count(*) from clubs where not is_system` =
     `select count(*) from club_invite_tokens`.
   - `0083_collab_request_form.sql` (Fix-Paket 2, F32) — neue Spalten `kind`/`message` in
     `dealer_collab_requests`, bestehende Anfragen bleiben (Spalten leer).
   - `0084_bucket_limits.sql` (F34) — Grösse und Dateityp je Speicherbereich (Fotos 15 MB,
     Profilbilder/Logos/Kampagnen 10 MB, Ausweis/Firmendokumente 15 MB inkl. PDF). Prüfung:
     `select id, file_size_limit, allowed_mime_types from storage.buckets`. Die App lädt mit
     `image/jpeg` hoch, bleibt also erlaubt.
4. Web bauen: `cd /mnt/data/driversone/docker && sh scripts/build-web.sh` (als ubuntu).
5. Kurzprüfung: `/konto/inserate`, ein Inserat bearbeiten, Inserat in EUR, `/admin/fahrzeugdaten`,
   Admin-Inserateliste, `/clubs` und eine Club-Seite, Box „Zusammenarbeit“ auf einem
   Händler-Inserat; dann Gesamttest-Schritte B-59 bis B-75, C-13, E-11 bis E-13, G-17 bis G-20,
   Q1-46 (Marc). **F34 zuerst:** NEU reicht einen Ausweis ein (C-01) — darf nicht mehr an
   Cloudflare scheitern; Kontrolle im Caddy-Protokoll `/var/log/caddy/beta-access.log` (POST
   `/konto/verifizierung` mit 200) und in Cloudflare → Security → Events (keine neue Blockierung).
6. App: Meine Inserate/Bearbeiten (F14/F24), Inseratwährung in der Anzeige (F9) und die Texte
   F3/F5/F23/F28 kommen mit dem nächsten Build — **erst nach Schritt 3** bauen und verteilen,
   weil die App die Spalten `currency`/`price_original` (0081) liest (Build-Guard und
   `check_store_build.py` wie gehabt). Ältere Builds laufen weiter (keine Spalte entfernt, die
   sie lesen).

### Folgeschritt FP3 — **HALT — Marc bestätigt:** Fix-Paket 3 ausspielen

Gebaut am 29.10.2026 (D37: F35 „Such-Anfrage“ statt „Gesuch“, F36 Ansprechperson bei Unternehmen
optional, F37 eigene Seite „Events veranstalten“). Ändert Produktionsdaten (Titel der
Such-Anfragen), daher Backup und Zählung.

**Ausgespielt am 29.10.2026 (Marc OK):** Backup Snapshot `d6114162` (Check ohne Fehler); Server auf
`7f61217`. 0085: vorher 4 Such-Anfragen, 4 mit „Gesuch: “; danach 0 mit „Gesuch: “, 0 abweichend
von „Gesucht: Marke Modell“. Functions neu gestartet, pg_net nach 10 s Status 200 (E32 im Container
mit „Veranstalter“). Web gebaut (Image 15:40 UTC, healthy, Route `/konto/veranstalter` im Build,
`/such-anfragen` mit „Such-Anfrage erstellen“ und ohne „Gesuch“).

1. Backup wie FP1, Snapshot-ID notieren.
2. Code: `deploy-push.sh` wie FP1 (bringt die Mails E15, E16, E17, E32).
3. Vorher zählen: `select count(*), count(*) filter (where title like 'Gesuch: %') from such_anfragen`.
   Dann `0085_such_anfragen_titles.sql` mit `ON_ERROR_STOP`. Erwartung danach: 0 Titel mit
   „Gesuch: “, alle Titel = `'Gesucht: ' || hersteller || coalesce(' ' || modell, '')`.
4. `docker compose restart functions`, pg_net-Prüfung wie FP1.
5. Web bauen (`build-web.sh`).
6. Prüfschritte B-76, E-13 bis E-15, G-19 (Marc). App: Registrierung ohne Namen bei Unternehmen
   und Titel „Gesucht: …“ kommen mit dem nächsten App-Build.

### Folgeschritt FP4 — **HALT — Marc bestätigt:** Fix-Paket 4 ausspielen

Gebaut am 30.10.2026 (D38: F38–F46). Ändert Produktionsdaten (neue Spalten `listings.country`/
`region`, Zuordnung bestehender Inserate, Reihenfolge der Kategorien), daher Backup und Zählung.
Lokal: `fixpaket4_web_test.js` 43/43.

**Ausgespielt am 30.10.2026 (Marc OK, inkl. FP4b):** Backup Snapshot `a2803714` (Check ohne Fehler); Server
auf `d9505b5` (deploy-push von Marc freigegeben). 0086: vorher 14 Inserate, 0 mit Land/Kanton (Spalten
fehlten); danach 14/14 mit Land und Kanton (Zug/ZG 11, Zürich/ZH 2, Luzern/LU 1), „Spezial“ sort 9.
Functions neu gestartet, pg_net Status 200. Web gebaut (Image 10:02 UTC, healthy); im Container `/club` →
307 `/pbc`, `/konto/mitgliedschaft` → 307 `/konto/pbc`, Startseite mit „Autos“-Link und Kategorie-Links.

1. Backup wie FP1, Snapshot-ID notieren.
2. Code: `deploy-push.sh` wie FP1 (Functions: Links `/pbc` in E21, Checkout-Abbruch).
3. Vorher zählen: `select count(*), count(*) filter (where location ~ '^[A-Z]{2} · ') from listings`.
   Dann `0086_listing_country_region.sql` mit `ON_ERROR_STOP`. Danach:
   `select country, region, count(*) from listings group by 1, 2 order by 3 desc` — Inserate ohne
   Land (Ort nicht in der Liste) bleiben leer; die Verkäufer:innen wählen Land und Kanton beim
   nächsten Bearbeiten. Kampagnen mit Freitext-Regionen laufen weiter über den Ortstext.
4. `docker compose restart functions`, pg_net-Prüfung wie FP1.
5. Web bauen (`build-web.sh`); danach `/club` → `/pbc` (Weiterleitung) prüfen.
6. Prüfschritte A-38 bis A-40, B-77, D-18, D-19, G-21 (Marc). FP4b (`/konto/pbc`, Founding-Abzeichen,
   Wertanalyse) kommt mit demselben Web-Build und Functions-Neustart (Links `/konto/pbc` in E21–E23). App: Land/Kanton im Inserat, „Spezial“
   zuletzt und Universal Link `/pbc` kommen mit dem nächsten App-Build.

### Folgeschritt FP5 — **HALT — Marc bestätigt:** Fix-Paket 5 ausspielen

Gebaut am 30.10.2026 (D39: Veranstalter-Events, Gutschriften, Event-Design A, G-01-Fix). Ändert das
Datenmodell (neue Spalten in `events`, neue Tabellen `event_settings`, `host_terms`,
`host_payout_details`, `host_payouts`, Speicher `event-images`), daher Backup und Zählung.
Lokal: `fixpaket5_web_test.js` 50/50 (inkl. FP5b: Rollen, Gratis-Anmeldung, Admin → Veranstalter), Mails E45–E47 im Container mit Status 200.

**Ausgespielt am 30.10.2026 (Marc OK, inkl. FP5b):** Backup Snapshot `2354aa0e` (Check ohne Fehler); Server auf
`4b89fd8`. Vorher: 2 Events (scheduled), 0 Tickets, 0 Unternehmen als Club-Mitglied. 0087 und 0088 COMMIT; danach Events
unverändert (2 scheduled), Standard-Provision 5 %, Bucket `event-images` öffentlich, 2 Veranstalter. Functions neu gestartet,
pg_net 200. Web gebaut (Image 11:44 UTC, healthy); `/events` 200, `/konto/veranstalter/events/neu` und `/admin/hosts` leiten
ohne Anmeldung weiter (307).

1. Backup wie FP1, Snapshot-ID notieren.
2. Code: `deploy-push.sh` (Functions: E45–E47, E32-Text, Webhook speichert Ticketbetrag, Checkout prüft
   Anmeldeschluss).
3. Vorher zählen: `select status, count(*) from events group by 1; select count(*), count(*) filter (where amount_chf is null) from event_tickets`.
   Vorher auch: `select count(*) from profiles where account_type='unternehmen' and pbc_status in ('active','canceling','past_due')`
   muss 0 sein (sonst stoppt 0088 nicht, aber diese Konten blieben Mitglied — vorher mit Marc klären).
   Dann `0087_host_events.sql` und `0088_roles_free_tickets.sql` (FP5b) mit `ON_ERROR_STOP`. Danach: Events unverändert (Status gleich),
   `event_tickets.amount_chf` überall gesetzt, `select default_host_commission_pct from event_settings` = 5,
   Bucket `event-images` öffentlich.
4. `docker compose restart functions`, pg_net-Prüfung wie FP1.
5. Web bauen (`build-web.sh`).
6. Prüfschritte D-20, D-21, E-16 bis E-18, G-22, G-23, Q1-47 bis Q1-49, G-01 erneut (Marc). App: Bild, Art, Ablauf,
   Inklusiv und Anmeldeschluss in den Event-Bildschirmen mit dem nächsten App-Build.

### Folgeschritt FP6 — **HALT — Marc bestätigt:** Fix-Paket 6 ausspielen

Gebaut am 30.10.2026 (D40: Unternehmens-Stufen Business/Business Pro/Business Partner, Veranstalter als
eigenes Angebot). Ändert das Datenmodell (`profiles.business_partner_since`, Schutz-Trigger, Funktionen),
keine bestehenden Daten. Lokal: `fixpaket6_web_test.js` 13/13 (inkl. G-01: Admin über „Anmelden“ landet im Admin).

**Ausgespielt am 30.10.2026 (Marc OK):** Backup Snapshot `ecba8d91` (Check ohne Fehler); Server auf `049d5a5`;
0089 COMMIT, 0 Business Partner; Web gebaut (Image 12:21 UTC, healthy), `/pbc` mit Abschnitt für Veranstalter.

1. Backup wie FP1, Snapshot-ID notieren.
2. Code: `deploy-push.sh`.
3. `0089_business_tiers.sql` mit `ON_ERROR_STOP`. Danach: `select count(*) from profiles where business_partner_since is not null` = 0.
4. Web bauen (`build-web.sh`). Functions unverändert.
5. Prüfschritte E-18 bis E-20, H-06 (Marc). App: Stufen-Namen für Unternehmen mit dem nächsten App-Build.

### Folgeschritt FP7 + Gesamttest-Fixes — **HALT — Marc bestätigt:** gesammelt ausspielen

Gesammelt seit 02.11.2026: `f590e4a` (Datum-Kachel /events), `26be1c5` (Next.js 16.4.2, Sicherheit),
`f46b385` (FP7: Überweisungsblock kopierbar, Admin-Menü gruppiert), `f3e9beb` (/autos + /teile mit
Weiterleitung von /kaufen, Vergleich, Social-Links, E19/E20 Abmelde-Hinweis, stripe-webhook Periodenende).
Keine Migration, kein Backup nötig. Lokal: fixpaket4 48/48, rundgang 51/51, getriebe_treibstoff 11/11,
fixpaket1 27/27, paket1c 8/8, hero ok, deeplink 17/17.

**Ausgespielt am 03.11.2026 (Marc OK):** Server auf `f3e9beb`; `docker compose restart functions` (healthy),
pg_net 3× 200, Warteschlange 0; Web gebaut (97 s, Image 10:05 UTC, healthy). Im Container: `/autos`, `/teile`,
`/vergleich`, `/kontakt` 200, `/kaufen` → 307 `/autos`, `/kaufen?typ=teil` → 307 `/teile`, `/autos` mit 8 Kategorien.

1. Code: `deploy-push.sh`.
2. `docker compose restart functions` + pg_net-Check.
3. Web bauen (`build-web.sh`).
4. Prüfschritte G-24, G-25, A-06, A-15, A-38–A-40, B-42, D-07, D-20 (Marc).


### Folgeschritt FP8 + Gesamttest 04.11. — **HALT — Marc bestätigt:** „Bitte alles umsetzen und ausspielen“ (04.11.2026)

Gesammelt: `f485a0a` (FP8, 0090), `2ea4d42` (A-15), `a737e22` (Firmenadresse, 0091), `759c0b8` (D-18, E-01, B-21),
`ef6dcfd` (E-02, 0092), `de7e63f` (Single Listing nach d1-16b, Werbepartner im Konto mit Selbstbedienung, 0093;
0094 geschützte Profil-Spalten), `6549c1b` (Anzeigen-Klick relative Weiterleitung).
Lokal: fixpaket1 27/27, 1b 22/22 (Einzellauf), 3 17/17, 4 49/49, 4b 12/12, 5 54/54, 6 17/17, rundgang 51/51,
getriebe_treibstoff 11/11, design_umsetzung 44/44, collab_box 9/9, direct_upload 15/15, founding_badge 9/9,
username_privacy 8/8; SQL ad_partner_self_service 35/35.

**Sicherheit (0094):** Die Policy „profiles updatable by owner“ liess angemeldete Nutzer:innen die eigene Zeile frei
ändern, auch `tier`, `verified`, `pbc_status`, `stripe_customer_id` (lokal belegt: Member setzt sich auf verified/
Club aktiv). Auf Beta gleiche Rechte vorhanden. 0094 setzt geschützte Spalten bei direkten Änderungen zurück;
Prüf-Spalten nur mit Admin-Berechtigung. Lokal belegt: Member-Änderung wirkungslos, Bio/Ort weiter änderbar,
Admin-Verifizierung wirkt.

**Ausgespielt am 04.11.2026:** restic-Backup ok (18 Snapshots, keine Fehler); vorher/nachher 20 Profile
(member 15, pbc 4, verified 1), 2 aktive Kampagnen. Server auf `de7e63f`, Migrationen 0090–0094 mit
`ON_ERROR_STOP` (Objekte geprüft: Trigger 0090, Spalte 0091, 2 Funktionen 0092, 3 Funktionen + 3 Spalten 0093,
Trigger 0094). `docker compose restart functions` (healthy), pg_net 200, Warteschlange 0 offen (116 erledigt).
Web gebaut (Image 10:36 UTC, healthy), danach `6549c1b` (Image 10:39 UTC). Im Container: `/`, `/pbc`, `/autos`,
`/werbepartner` 200; `/werbepartner/login` → 307 `/anmelden?next=/konto/werbung`; `/werbepartner/kampagnen` →
307 `/konto/werbung`; `/werbung/klick/<ungültig>` → 302 `/`; `/pbc` „CHF 29 pro Monat oder CHF 290 pro Jahr“;
Inserat mit gallery-thumbs, seller-card, similar-listings, quick-facts.

Prüfschritte (Marc, Test-Seite Gruppe „Neu und umgebaut“): F-01, F-02, F-06, G-09, F-05, F-03, F-09, F-04, B-78,
D-18, E-01, E-02, E-21, E-22, A-15.

### Folgeschritt Gesamttest 04.11. bis Nr. 60 — **HALT — Marc bestätigt:** „Ja, ausspielen“ (04.11.2026)

Gesammelt: `c83d07f` (0095 Nordschleife/Limitierung, 0096 Preisliste + Knopftext Werbung, 0097 abgesagte Events
lesbar + Tickets-Link, 0098 Zuordnung mit künftigem Austritt + Entsperren; Web: Meine Tickets, Team-Seite für
Admins, Abrechnungsmonat Provisionen; Functions: PDF-Ticket in E24, E49 mit Preis, Webhook findet Mitglied auch
über Kunde/Metadaten). Lokal: tsc, eslint, `next build` ok; SQL ad_partner_self_service 51/51,
admin_fixes 13/13, tickets_cancelled_events 7/7; Deno deeplink 18/18; Edge-Abhängigkeiten: keine neuen Befunde
(4 offene bestanden schon). Browser-E2E nicht gelaufen (lokaler Server wegen Speicher gestoppt).

**Ausgespielt am 04.11.2026:** restic-Backup ok (keine Fehler). Vorher/nachher: Stufen member 15, pbc 5,
verified 2; Kampagnen active 3, rejected 1, pending_review 1; 18 Inserate. Server auf `c83d07f`, Migrationen
0095–0098 mit `ON_ERROR_STOP` (je exit 0; geprüft: 3 Spalten + 3 Checks 0095, 3 Spalten + 3 Funktionen 0096,
Policy + `register_free_event` mit `/konto/tickets` 0097, 2 neue Funktionen + `reassign_sales_owner` mit
`left_at > now()` 0098), `notify pgrst`. `docker compose restart functions` (healthy, keine Fehler im Log),
pg_net 200, Warteschlange 0 offen. Web gebaut (97 s, Image 13:42 UTC, healthy). Im Container: `/`, `/autos`
200; 3 Auto-Inserate mit `compare-button`, „Passende Teile“ und Leer-Hinweis; `/events/<abgesagt>` 200 mit
„abgesagt“; `/konto/tickets` → 307 Anmeldung, `/admin/gesperrte-konten` → 307 `/login`,
`/admin/provisionen/csv` 403 ohne Anmeldung.

Prüfschritte (Marc, Test-Seite v13, Gruppe „Zuerst“): G-10e (entsperrt VER), I-17, I-18, I-11, I-04, I-10,
H-04, G-09, F-04, G-21, B-78, A-15, Q1-17, Q1-19, Q1-20, Q1-21.

### Folgeschritt Gesamttest 04.11., 2. Runde — **HALT — Marc bestätigt:** „checken, ausspielen und die Test-Website anpassen“ (04.11.2026)

`373d5d5`: Admin-Menü oben mit Reitern (Sales, Werbepartner, Einstellungen), Kampagnen im Menü; 0099
`my_founding_forfeited()` (Beitrittsseite bei verfallenem Founding-Platz); Provisionen mit Namen, CSV entfernt;
„Button-Text“. Lokal: eslint, tsc, `next build` ok; Browser-E2E nicht gelaufen (Speicher).
**Ausgespielt:** restic ok (keine Fehler); Server auf `373d5d5`; 0099 exit 0, Funktion vorhanden (security definer);
Stufen member 15, pbc 6 (+1 durch Marcs H-04-Test), verified 2. Functions unverändert. Web gebaut (45 s, Image
14:32 UTC, healthy). Im Container: `/`, `/autos` 200; `/pbc/beitreten` → `/anmelden`; `/admin`,
`/admin/sales?tab=inserate` → `/login`; `/admin/provisionen/csv` 404.
Prüfschritte (Test-Seite v14): G-10e, I-11, I-10.

### Folgeschritt Gesamttest 05.11. — **HALT — Marc bestätigt:** „Du kannst im Anschluss ausspielen. Aktualisiere bitte auch die Test Website“ (05.11.2026)

Stand `e466f1a` (Rückmeldungen bis Nr. 12, Rabattcodes, Mitgliedschaft schenken, Admin-Suche, Nachrichten, Sichtbarkeit für mehrere Clubs, Nordschleife-Rangliste, neues Ticket-PDF).

- Backup restic: „No errors were found“, „restic-backup: fertig.“
- Vorher: 13 veröffentlichte Inserate, davon 11 ohne Club, 2 mit Club.
- `deploy-push.sh`: Server auf `e466f1a`.
- Migrationen 0100–0105 mit `ON_ERROR_STOP` eingespielt, danach geprüft: 4 neue Tabellen (`pbc_promo_codes`, `pbc_promo_redemptions`, `pbc_grants`, `listing_clubs`), 13 Funktionen, Cron `pbc-grant-expiry-sweep`, E38-Job jede Minute, Spalten `visibility`/`visible_all_my_clubs`, Index auf `nordschleife_ms`; `notify pgrst`.
- Nachher: 11 öffentlich + 2 eingeschränkt veröffentlicht; Rolle `anon` sieht 11 (= vorher ohne Club).
- `docker compose restart functions`, Log ohne Fehler; Aufruf ohne Anmeldung: `stripe-admin-promo`, `stripe-checkout-pbc`, `send-message-notifications`, `send-trigger-email`, `send-message` 401, `stripe-webhook` 400 (keine Signatur).
- `build-web.sh`: Build ok in 46 s, web healthy.
- Rauchtest im Container: `/`, `/autos`, `/nordschleife`, `/vergleich` 200; `/admin` und `/admin/suche` → `/login`; `/pbc/beitreten` → `/anmelden`; Inserat mit Rundenzeit 200 mit „Platz …“, ohne Rundenzeit 200 ohne.
- Test-Seite Version 15, 189 offene Schritte.
- Offen: Rabattcode einmal echt gegen Stripe (Testmodus) prüfen (D-22).

### Folgeschritt Gesamttest 05.11. abends — **HALT — Marc bestätigt:** „Ok, danach bitte ausspielen und Test Website aktualisieren“ (05.11.2026)

Stand `55cf9cf` (Rückmeldungen bis Nr. 50, Alle Konten im Admin, Meine Events mit Ticket-PDF, Konto-Menü, Bildgrössen, 2FA-Feld, Mail-Fusszeile).

- Backup restic: „No errors were found“, „restic-backup: fertig.“
- `deploy-push.sh`: Server auf `55cf9cf`.
- Migrationen 0106–0109 einzeln mit `ON_ERROR_STOP`, je `rc=0`; danach geprüft: 10 Funktionen (u. a. `admin_staff_names`, `admin_make_existing_admin`, `admin_accounts_list`, `get_seller_public_info`, `report_conversation`), Tabelle `admin_password_mail_log`, alter Unique-Constraint auf `conversation_meldungen` entfernt, `check_legacy_migration_pending`/`mark_legacy_migration_sent` für anon/authenticated nicht mehr ausführbar; `notify pgrst`. Rolle `anon` sieht weiterhin 11 veröffentlichte Inserate.
- `docker compose restart functions`, Log ohne Fehler; ohne Anmeldung: `ticket-pdf`, `admin-create-accounts`, `send-trigger-email`, `send-message-notifications`, `stripe-admin-promo` 401, `ai-search` 400 (leere Anfrage).
- `build-web.sh`: Build ok in 42 s, web healthy.
- Rauchtest im Container: `/`, `/autos` 200; `/nordschleife` 200 mit Rangliste; Inserat mit Rundenzeit 200 mit Ranglisten-Link; `/inserat/ffffffff` 404 mit „Inserat nicht gefunden“; `/konto/events`, `/konto/tickets`, `/nachrichten` → `/anmelden`; `/admin/konten` → `/login`; `/sw.js` 200.
- Test-Seite Version 16, 170 offene Schritte.

### Folgeschritt Newsletter, G-21, Profil — **HALT — Marc bestätigt:** „ausspielen und Test Website aktualisieren“ (05.11.2026)

Stand `8e68441` (Newsletter-Admin mit Probeversand, Werbepartner zahlen beim Einreichen, Profil-Kontakt nur angemeldet).

- Backup restic: „No errors were found“, „restic-backup: fertig.“
- `deploy-push.sh`: Server auf `8e68441`.
- Migrationen 0110–0112 einzeln mit `ON_ERROR_STOP`, je `rc=0`; geprüft: Tabellen `newsletter_campaigns`, `newsletter_deliveries`, Cron `newsletter-sweep`, Funktionen `ad_campaign_payment_received`, `ad_campaign_billing_result`, `newsletter_skip_reason`, `get_public_profile`, Status `awaiting_payment` im Check; 4 Newsletter-Empfänger (Abo + bestätigte Adresse). Rolle `anon` sieht weiterhin 11 Inserate.
- `docker compose restart functions`, Log ohne Fehler; ohne Anmeldung: `newsletter-send`, `stripe-ad-campaign-billing`, `send-newsletter`, `stripe-checkout-partner-subscription`, `send-trigger-email` 401, `stripe-webhook` 400.
- `build-web.sh`: Build ok in 46 s, web healthy.
- Rauchtest im Container: `/`, `/autos` 200; `/admin/newsletter` → `/login`; `/konto/werbung` → `/anmelden`; Firmenprofil ohne Anmeldung 200 mit Anmelde-Hinweis, ohne „Anrufen“ und ohne Profil-WhatsApp (einziger wa.me-Link = Fusszeile).
- Test-Seite Version 17, 176 offene Schritte.
- Offen (wartet auf Marc): AGB 11.4/11.5 (Werbepartner) vom Anwalt prüfen lassen; in Stripe Kundenmails zum Ende einer Testphase ausschalten.

### Störung 09.11.2026: Daten-Platte voll, Beta down — **HALT — Marc bestätigt:** „Ja, so reparieren“ (09.11.2026)

- **Symptom:** Beta „Keine Verbindung zum Server“. `db` und `realtime` in Neustart-Schleife, `rest`/`supavisor` unhealthy; REST 503.
- **Ursache:** `/mnt/data` 100 % (98 GB), davon `volumes/db/data/pg_wal` 93 GB (5'900 Segmente `.ready`). `volumes/backup-wal` gehörte `root:root 755` → `archive_command` scheiterte seit 19.10., kein WAL wurde recycelt. `archive_timeout = 300` erzeugt auch ohne Last 16 MB alle 5 Minuten (ca. 4,6 GB/Tag). DB-Daten selbst: 70 MB.
- **Behebung:**
  1. `tune2fs -m 1 /dev/vdb` (4 GB frei).
  2. `pitr.conf` vorübergehend `archive_command = '/bin/true'`, `docker compose restart db`; `pg_stat_archiver` 5'900 archiviert, 0 Fehler; `checkpoint` als `supabase_admin` → pg_wal 5 Dateien/80 MB, Platte 1 %.
  3. `pitr.conf` aus Git wiederhergestellt, Commit `f8f8aaa` (`archive_timeout = 3600`) ausgespielt; `chown <uid:gid von volumes/db/data> volumes/backup-wal`, `chmod 700`; `restart db`; `pg_switch_wal()` → `archived_count` +2, `failed_count 0`, 1 Datei in `backup-wal`. `tune2fs -m 5`.
  4. Alle Dienste healthy; Auth/REST/Storage 200; `/`, `/autos`, `/nordschleife`, `/pbc` 200.
- **Zweiter Fund (noch nicht ausgespielt, wartet auf Marc):** `pg-backup` hat nie ein Basis-Backup erstellt: `/scripts/backup.sh` ist `:ro` gemountet, `chmod +x` scheitert → „Permission denied“ bei jedem Lauf; `volumes/backups` leer. Ausserdem schreibt `crond -d 8` die Cron-Zeile mit `POSTGRES_PASSWORD` ins Container-Log. Korrektur in `docker-compose.yml` (Start mit `sh`, Werte in `/etc/backup.env` mit 600). Danach `docker compose up -d pg-backup` und ein Basis-Backup von Hand auslösen.
- **Sicherheit:** Das Postgres-Passwort stand im Container-Log und wurde bei der Analyse in der Claude-Sitzung angezeigt → Rotation empfohlen; **erledigt 09.11.2026** (Marc, `utils/db-passwd.sh`, Prüfung in `docs/schluesselwechsel.md`).
- **Vorbeugung offen:** Warnung bei Platte über 80 % (Kuma/health-push) und bei `pg_stat_archiver.failed_count > 0`.

### 09.11.2026 – Gesamttest bis Nr. 44, D-06, pg-backup (0113–0115)

- Stand e45c01e (inkl. 83c64a2 pg-backup, 8352aea health-push). restic-Backup vorher „no errors were found“.
- Migrationen 0113, 0114, 0115 je rc=0; Funktionen delete_own_listing, admin_account_update/_set_ban/_delete_blocker, generate_username und Tabelle private.admin_account_actions vorhanden; anon sieht 11 Inserate.
- Functions neu gestartet; stripe-billing-portal, admin-delete-account, stripe-checkout-partner-subscription, admin-create-accounts antworten 401 (Anmeldung nötig).
- pg-backup neu erstellt: /etc/backup.env mit Rechten -rw-------, Cron-Zeile lädt sie. Manuelles Basis-Backup rc=0 (2026-11-09T12-43-28), Ausgabe gefiltert.
- health-push HEALTH_DRY=1: „up ok,swap_749MB“.
- build-web: Build ok in 99 s, web healthy. /, /autos, /teile, /clubs 200; /konto/pbc und /admin/* leiten auf Anmeldung um.

### 10.11.2026 – Gesamttest Nr. 1–11: Benutzernamen mit Punkt, Nordschleifen-Rekorde (0116–0117)

- Stand be3028f. restic-Backup vorher „no errors were found“.
- Migrationen 0116, 0117 je rc=0. SQL-Tests auf Beta (mit Rollback): username_dots 50 PASS / 0 FAIL, nordschleife_records 9 PASS / 0 FAIL.
- Functions neu gestartet; nordschleife-records-sync ohne Secret 401. Erster Import von Hand: 496 Zeiten aus „List of Nürburgring Nordschleife lap times“ (10.11. 09:48), Spitze Mercedes-AMG One 6:29.090; Cron `17 4 * * 1` aktiv.
- build-web: Build ok, web healthy. /nordschleife 200 mit Top-Zeit, Quellenangabe CC BY-SA und drivers.one-Liste; /profil/gibt.es.nicht 404 (Punkt-Pfad läuft durch den Proxy); Admin-/Konto-Seiten leiten auf Anmeldung um.

### 10.11.2026 – Nordschleife Top 5/zwei Spalten, CPL-Rechnung CHF 0.00 behoben

- 37ae9ec/90d9fe5 (nur Web): /nordschleife 5 offizielle Zeilen, beide Listen nebeneinander ab lg.
- 9ec1df4 stripe-create-cpl-invoice: Rechnung zuerst anlegen, Posten mit `invoice` anhängen (vorher blieb der Posten offen, Rechnung 0.00 und sofort „paid“). Erster Ausspielversuch brach ab (Arbeitskopie nicht sauber, Functions liefen noch alt) → nach Commit erneut, Server auf 9f5a1a6.
- Aufräumen Testdaten: falsche CPL-Rechnungen und eine Provision gelöscht, 3 offene Stripe-Testposten entfernt. Neu erstellt für WERBE: Stripe total 4500, amount_due 4500, status open; keine offenen Posten mehr.

### 10.11.2026 – Suchabo-Mail mit Links pro Treffer (0118)

- 70934c9: Migration 0118 rc=0, Functions neu gestartet. Probe-Lauf E18 an d1-2p9b7a 11:52, Status 200, matches als {text, url} mit /inserat/<id_short>.

### 10.11.2026 – Stripe-Ereignisse nur einmal (0120), Preis-Trenner Suchabo-Mail (0119)

- 6ae0497. restic vorher fertig. Migrationen 0119, 0120 je rc=0; Functions neu gestartet.
- 496 bisherige Stripe-Testereignisse (letzte 30 Tage) in private.stripe_webhook_events eingetragen.
- Probe: echtes checkout.session.completed (Club-Beitritt) neu signiert an stripe-webhook → 200 {"received":true,"duplicate":true}, keine Mail-Aufrufe. claim/release in Transaktion: neu true, zweites Mal false, nach Freigabe true (Rollback). anon ohne Ausführrecht. Preisformat 94'997.

### 10.11.2026 – Lösch-Mail E40 mit Erstattungs-Tabelle

- c5965a1: Functions neu gestartet. Probe-E40 an d1-2p9b7a (CHF 28.99 + CHF 159.00) 12:29, Status 200, keine Fehler im Log.

### 10.11.2026 – Erster iOS-Build (TestFlight)

- App Store Connect: App „drivers.one“ unter IXIO AG (Organisation) vorhanden, Lizenzvertrag von Marc akzeptiert. EAS legte Distribution-Zertifikat, Profil und Apple-Push-Schlüssel an.
- EAS production fehlten EXPO_PUBLIC_SENTRY_DSN, EAS_PROJECT_ID, EXPO_PUBLIC_REVENUECAT_API_KEY_ANDROID → von Marc ergänzt; Build-Schutz lokal mit EAS-Werten: iOS und Android ohne Probleme (nur Namen/True-False geprüft).
- Builds 7732aa41, 9637d39f, d0ccc464, d41917d6 brachen in „Read app config“ ohne Meldung ab (lokal mit Node 22, EAS-Werten und frisch installiertem Archiv nicht nachstellbar). Abhilfe 6bc0ac5: Build-Schutz als EAS-Hook `eas-build-post-install` (mobile/scripts/build-guard-check.js) statt `require` in app.config.ts; tests/mobile/build_guard_test.js 22/22.
- Build 4443f019 (iOS, Build-Nummer 10) FINISHED. Remote-Zähler: Android versionCode durch build:inspect auf 22 erhöht (harmlos).

### 12.11.2026 – App ↔ Web Rest (cba4595 … 911d3c3)

- Backup (restic) vor dem Ausspielen: „restic-backup: fertig.“
- Migrationen 0121 company_invite_app_mail, 0122 two_factor_notice_app,
  0123 collab_commission_mails_db, 0125 push_preferences: alle rc=0, danach `notify pgrst`.
- SQL-Tests auf Beta (Rollback): app_konto_rpcs 9/9, collab_commission_mails 7/7 (+2 ok),
  push_prefs 14/14 PASS. app_konto_rpcs: Hilfstabelle brauchte `grant … to anon` (Testfehler).
- Mails E27/E28/E29 kommen jetzt aus Datenbank-Triggern (0123); Web schickt sie nicht mehr selbst.
- Edge Functions neu gestartet (push.ts: Push-Kategorien), Website neu gebaut.
- App-Links: Apple-Team-ID 4N35BVN9GD und SHA256 des EAS-Upload-Schlüssels eingetragen;
  apple-app-site-association wird als application/json ausgeliefert (geprüft: 200, application/json).
  Offen: sobald Play-App-Signatur aktiv, deren SHA256 zusätzlich in assetlinks.json.
- Smoke: /, /registrieren (ohne Land-Feld), /auth/callback, beide .well-known-Dateien 200;
  Function-Logs 3 min nach Neustart ohne Fehler.

---

### 16.11.2026 – Off Market, Land, Club-Anfragen, Admin-Tagesmail (5c0a12f … 6b04782)

- Backup (restic) vor dem Ausspielen: Snapshot `671e409b`, „restic-backup: fertig.“
- Code per deploy-push.sh: Server auf `6b04782`.
- Probelauf 0127–0132 zusammen in einer Transaktion (Rollback): ohne Fehler.
- Migrationen 0127 username_lookalike_unique, 0128 admin_task_digest, 0129 auto_photo_required,
  0130 collab_chat_contact, 0131 offmarket, 0132 club_join_notifications: alle rc=0, Log ohne „error“.
- Objekte geprüft: offmarket_links, private.can_post_to_club, private.notify_club_join_request,
  suchabos.land, 2 neue Trigger, 1 Inserat mit pbc_exclusive.
- SQL-Tests auf Beta (Rollback): username_lookalike 9/9, admin_task_digest alle PASS, auto_photo_required 6/6,
  collab_chat_contact 12/12, offmarket (vorher f → über Link t, Gast „login“), club_join_notify (E51 + E52 eingereiht).
- Edge Functions neu gestartet (E51/E52, Push priority high, DIGEST_ONLY/E50); send-trigger-email antwortet 401 (intern) = ok.
  PUSH_TEMPLATES auf dem Server nicht gesetzt (nur Länge geprüft) → Standardliste inkl. E51/E52.
- Website gebaut (43 s, Image 11:25 UTC, healthy).
- Smoke im Container: / 200 mit „Besondere Autos“; /autos?land=CH 200 mit Inseraten, ?land=IT 200 ohne
  (einziges IT-Inserat abgelehnt, korrekt); /events 200 mit „Private Buyers Club“; /off-market/<unbekannt> 200
  „Link nicht gefunden“; /konto/inserate 307 → /anmelden?next=…; /clubs 200.
- Inserat-Canonical: /inserat/7c3d5c68 → 308 auf vollen Slug → 200, keine Schleife. App-Teile erst mit Build 12.

---

### 18.11.2026 – Aufräumen Web, Zusammenarbeit abschaltbar, Pinnwand, Screenshot-Import, Server-Updates (8951bfb … b4ec8a4)

- Backup (restic): Snapshot `012d678c`, „restic-backup: fertig.“
- Ubuntu-Updates (apt-get upgrade, force-confold): durch, `dpkg --audit` leer; 2 Pakete bleiben (gestaffelt/ESM).
  Die Tailscale-SSH-Sitzung brach während des Updates ab (Tailscale-Paket), apt lief weiter und endete sauber.
- Neustart des Servers 10:04: nach 10 s erreichbar, alle 13 Container gesund, kein Neustart mehr nötig.
- Code per deploy-push.sh: Server auf `b4ec8a4`.
- Migrationen 0133 collab_opt_out, 0134 pbc_board_suchabo_hits: rc=0 (Probeläufe vorher ok). Objekte geprüft:
  profiles.collab_requests_allowed, public.collab_allowed, public.my_suchabo_hit_count.
- SQL-Proben: offmarket (ANNA sieht F50 schon über ihren Link vom 16.11., gültig 7 Tage), club_join_notify (E51/E52 eingereiht, Rollback).
- Edge Functions neu gestartet: import-from-screenshots 401 (neu), send-trigger-email 401, import-from-url 401, ai-search 400 ohne Text;
  Anthropic-Schlüssel gesetzt (neuer Schlüssel seit 18.11., alter gelöscht).
- Website gebaut (97 s, Image 09:08 UTC, healthy).
- Smoke im Container: / mit Besondere Autos, Neue Inserate, Nordschleife; /autos mit Filter; /autos?kategorie=Coupé;
  /neues-inserat → Anmeldung (307, korrekt); /inserat/<unbekannt> 404 mit Hinweis „nur für angemeldete …“; /pbc, /events 200;
  /off-market/<unbekannt> „Link nicht gefunden“; /inserat/3c819969 308 → Slug → 200.
- Testkonten am 18.11. bereinigt (8 Inserate „Test KONTO …“), Fotos der 20 gelöschten per Storage-API entfernt (39/39).

---

### 18.11.2026 (Nachmittag) – Fixes aus dem Web-Test Q16 (3e71d90)

- Backup (restic): Snapshot `adb0a2d0`, „restic-backup: fertig.“
- Code per deploy-push.sh: Server auf `3e71d90`.
- Migration 0135 collab_company_verified: Probelauf ok, dann rc=0; request_dealer_collab enthält company_verified (t).
- Edge Functions unverändert (kein Neustart).
- Website gebaut (43 s, Image 11:26 UTC, healthy).
- Smoke im Container: / 200 mit Abschnitt Nordschleife; /autos 200, Land-Auswahl „Alle Länder“ + Schweiz; /pbc 200; /teile 200.

---

### 18.11.2026 (Nachmittag 2) – Off-Market-Vorschau (6b3daf7)

- Backup: Snapshot `adb0a2d0` vom selben Nachmittag (0136 fügt nur eine Funktion hinzu).
- Code per deploy-push.sh: Server auf `6b3daf7`.
- Migration 0136 offmarket_teasers: Probelauf ok (anon: 2 Vorschauen), dann rc=0.
- Website gebaut (41 s, Image 11:43 UTC, healthy).
- Smoke im Container: /autos 200, Abschnitt „Nur für Mitglieder des Private Buyers Club“ mit 2 Karten (Ferrari F50, Mercedes-Benz AMG E 63), ohne CHF und ohne Bild.

---

### 18.11.2026 (Abend) – Private Buyers Club als Dashboard (72fefea)

- Backup (restic): Snapshot `e0638986`, „restic-backup: fertig.“
- Code per deploy-push.sh: Server auf `72fefea`.
- Migration 0137 pbc_dashboard_feed: Probelauf ok (Zahlen 2/3/3, bestehende Beiträge unverändert), dann rc=0.
  Geprüft: club_posts.kind (2 × post), Bucket club-post-photos privat.
- Website gebaut (42 s, Image 12:10 UTC, healthy).
- Smoke im Container (abgemeldet): /pbc 200 mit Werbeseite (Zahlen, Vorteile, Preise, graue Vorschau); /pbc/off-market und /pbc/feed 307 → /pbc; /clubs, /autos 200.
  Dashboard für Mitglieder: nur mit Anmeldung, testet Marc (Q16-08, Q16-10).

---

### 18.11.2026 (Abend 2) – Admins im Private Buyers Club, Feed-Fotos gross (1cf1074)

- Backup (restic): Snapshot `02ed7cd1`, „restic-backup: fertig.“
- Code per deploy-push.sh: Server auf `1cf1074`.
- Migration 0138 pbc_admin_access: Probelauf ok (3 aktive Admins), dann rc=0; is_club_member enthält is_active_admin (t).
- Website gebaut (44 s, Image 13:03 UTC, healthy).
- Smoke im Container: /pbc 200 (Werbeseite), /pbc/off-market und /pbc/feed 307 → /pbc (abgemeldet), /clubs und /autos 200.

---

### 18.11.2026 (Abend 3) – Knopf Gesamtliste Nordschleife (9d462c0)

- Nur Web, keine Migration (Backup 02ed7cd1 von 13:00 deckt ab).
- Code per deploy-push.sh: Server auf `9d462c0`; Website gebaut (43 s, Image 13:16 UTC, healthy).
- Smoke im Container: / enthält „Gesamtliste Nordschleife“.

---

### 18.11.2026 (Abend 4) – Konto-Menü (91ce1b3)

- Nur Web, keine Migration. Server auf `91ce1b3`; Website gebaut (42 s, Image 13:19 UTC, healthy).
- Smoke im Container: /, /autos, /pbc 200. Menü selbst nur angemeldet sichtbar → Q16-13 (Marc).

---

### 18.11.2026 (Abend 5) – Unternehmen ohne „Mitglied werden“ (cfe2982)

- Nur Web, keine Migration. Server auf `cfe2982`; Website gebaut (41 s, Image 13:25 UTC, healthy).
- Smoke im Container: /, /autos, /pbc, /events 200. Firmenansicht nur angemeldet → Q16-13/Q16-14 (Marc).

---

### 26.11.2026 – Rückmeldung 26.11.: Paket A, Paket B, Business-Netzwerk (0597fc0, 7b36347, 5342015)

- Backup vorher: restic-Snapshot `d952af3d`.
- Server auf `a0c54b8` (deploy-push.sh aus frischem Klon).
- Migrationen 0139 (Mail zu ungelesener Nachricht nur einmal) und 0140 (business_directory,
  my_pending_collab_count): Probelauf in einer Transaktion mit Rollback ok, danach eingespielt.
  Alle drei Funktionen in pg_proc vorhanden.
- tests/sql/messages_e38_tests.sql: 7/7 PASS (inkl. „0139: keine tägliche Wiederholung“);
  tests/sql/business_directory_tests.sql: 5/5 PASS.
- Website gebaut (Image 2026-11-26T09:34:33, healthy).
- Smoke im Container: / und /suche 200 (hub-classic, hub-ai, hub-requests vorhanden), /autos mit
  search-make-model, Inserat /inserat/ferrari-dino-oldtimer-0403dbbc mit listing-id und
  listing-location, /such-anfragen 200; /konto/business und /club ohne Anmeldung 307 (erwartet).
- E2E-Tests username_privacy_web_test.js und collab_box_web_test.js nicht gelaufen (brauchen lokalen
  Dev-Server) → Q17-01..13 (Marc).

---

### 26.11.2026 (2) – Fahrzeugdaten aus ASTRA Open Data (5b914fb … 867056a)

- Backup vorher: restic-Snapshot `b71b9610`. Server auf `867056a`.
- Migration 0141 (vehicle_types_ch, vehicle_vin_ch, vehicle_stnr_ch, vehicle_lookup): Probelauf mit
  Rollback ok, eingespielt, 4 Funktionen vorhanden.
- Import `cd docker && sudo sh scripts/fahrzeugdaten/fahrzeugdaten-import.sh` (lädt ASTRA-OGD nach
  /mnt/data/fahrzeugdaten): drei Anläufe scheiterten in der Transaktion (dash-echo schnitt `\copy` ab;
  CRLF vor der COPY-Endmarke; leerer Herstellercode als NULL) und wurden zurückgerollt; behoben in
  71c3bd1, 70296f7, 867056a. Vierter Lauf: types 199701, vin 203828, stnr 2690699.
- tests/sql/vehicle_lookup_tests.sql: 8/8 PASS (inkl. echte Daten 1PF302 = Porsche 911).
  Fahrgestellnummer-Abfrage WP0ZZZ99ZTS312345: 8 Treffer, 681 ms.
- Website gebaut (Image 2026-11-26T10:14:44, healthy); Text „amtlichen Fahrzeugdaten“ im Build.
  /, /autos 200, /neues-inserat ohne Anmeldung 307 → Q17-14..16 (Marc).
- Aktualisieren der Daten: dasselbe Skript erneut ausführen (ersetzt alles in einer Transaktion).

---

### 26.11.2026 (3) – Ubuntu-Updates und Neustart (Marc: „Server-Updates ja“)

- Backup vorher: restic-Snapshot `47cb86cd`. Alle 13 Container mit Restart-Policy `unless-stopped`,
  docker und tailscaled `enabled`.
- `apt-get upgrade --with-new-pkgs` (confold): 19 Pakete (u. a. docker-ce 29.x, systemd, udev,
  libsqlite3, libtiff6), danach 0 offen.
- Neustart 10:53 UTC per `systemd-run --on-active=3 systemctl reboot`; Server nach ca. 30 s zurück.
  Kernel 6.8.0-149 → 6.8.0-151, `/var/run/reboot-required` weg, /mnt/data gemountet.
- Nach dem Start: 12 Container healthy (realtime nach 42 s), pg-backup läuft (ohne Healthcheck).
  Im Container /, /suche, /autos 200; Kong/Auth und Functions antworten (401 ohne Schlüssel, erwartet).
  fail2ban, tailscaled, docker aktiv; Backup-Cron /etc/cron.d/driversone-backup vorhanden.
  https://beta.drivers.one → 401 Basic Auth von Caddy über Cloudflare (Beta-Zugangsschutz, erwartet).

---

### 26.11.2026 (4) – Next.js 16.4.6, Nacharbeit 19.11., Migration 0142 (63d47e1 … 95efd0e)

- Backup vorher: restic-Snapshot `e04a354d`. Server auf `95efd0e`.
- Migration 0142 (claim_push_token): Probelauf mit Rollback ok, eingespielt;
  tests/sql/claim_push_token_tests.sql 4/4 PASS.
- Website gebaut (Image 2026-11-26T12:13:17, healthy), Next.js im Container 16.4.6.
- Smoke im Container: /, /suche, /autos, /teile, /nordschleife 200; Startseite mit Überschrift
  „Nordschleife“; /neues-inserat ohne Anmeldung 307.

---

### 26.11.2026 (5) – Mitteilungen: Pushs gesammelt (c7adee7)

- Backup vorher: restic-Snapshot `30bf85b8`. Server auf `c7adee7`.
- Migration 0143 (notifications, my_notifications, my_unread_notification_count,
  mark_notifications_read, Cron `notifications-cleanup` 03:30 UTC, löscht > 90 Tage): Probelauf mit
  Rollback ok, eingespielt; tests/sql/notifications_tests.sql 5/5 PASS.
- Functions neu gestartet (`_shared/lib/push.ts` speichert jeden Push in notifications): healthy;
  send-trigger-email und send-message antworten 401 ohne Schlüssel (geladen, erwartet).
- Kein Web-Build nötig (nur App, Build 14).

### 02.12.2026 (4) – Mitgliedschafts-Daten TT.MM.JJJJ (cc5daa8)

- Backup vorher: restic-Snapshot `7ee7a2c4`. Server auf `cc5daa8`; nur Web.
- Web gebaut (Image 14:47 UTC, healthy). Seite mit „Nächste Abrechnung“ enthält das Format `2-digit`.

### 02.12.2026 (3) – Off Market über Link nur auf der geteilten Liste, Grafik ohne „k“ (f82b087)

- Backup vorher: restic-Snapshot `842bd19e`. Server auf `f82b087`.
- Migration 0149 (public.offmarket_link_only(listings), berechnetes Feld): Probelauf mit Rollback ok,
  eingespielt. Prüfung als ANNA (Link-Zugriff von FIRMA bis 04.12.): F50 in Listen 0, Inserat direkt 1;
  vorher Probelauf: MEM und FIRMA nicht betroffen.
- Web gebaut (Image 14:27 UTC, healthy), /autos 200; Build enthält offmarket_link_only. App-Teil
  (listedOnly, Grafik ausgeschrieben) mit Build 18.

### 02.12.2026 (2) – Stripe-Webhook: Mail bei fehlgeschlagener Zahlung (956834c)

- Backup vorher: restic-Snapshot `22317d5e`. Server auf `956834c`; nur Functions neu gestartet.
- Ursache EI-18/D-06: `invoice.payment_failed` las die Abo-ID nur aus `invoice.subscription`; neuere
  Stripe-API-Versionen liefern sie unter `parent.subscription_details.subscription` → kein Mitglied
  gefunden → keine Mail E23 (der rote Hinweis kam von `customer.subscription.updated`).
- Test im Stripe-Testmodus (Schlüssel geprüft: sk_test, nur True/False ausgegeben) mit MEM:
  Ablehnungs-Testkarte, sofortige Abrechnung → 14:12:48 UTC `invoice.payment_failed`, 14:12:49
  `send-trigger-email` aufgerufen, Mail bei Marc angekommen; danach Karte 4242 im Portal →
  14:15 `invoice.paid`, MEM wieder aktiv. (Der Direktaufruf um 14:09 war nur ein Vorab-Test der Mail.)

### 02.12.2026 (1) – Rückmeldungen 02.12., Partnerschaftsanfrage im Chat, App-Links Beta (4358b6b)

- Backup vorher: restic-Snapshot `dd78026f`. Server auf `4358b6b`.
- Migration 0148 (private.open_dealer_collab_conversation: ursprüngliche Anfrage als erste Chat-
  Nachricht; Definition vorher mit prod verglichen): Probelauf mit Rollback ok, eingespielt.
  tests/sql/collab_first_message_tests.sql 3/3 PASS.
- Functions neu gestartet: E18 „Neue Inserate für dich“ im Container.
- Caddy: `docker/Caddyfile.prod` – `/.well-known/apple-app-site-association` und
  `/.well-known/assetlinks.json` ohne Basic Auth. `systemctl reload caddy` → „load complete“;
  Beta `/` weiter 401, beide Dateien 200 `application/json`. (Hinweis: `caddy validate` von Hand
  meldet fehlenden Hash, weil `/etc/caddy/caddy.env` nur im Dienst geladen wird – kein Fehler.)
- Web gebaut (Image 13:53 UTC, healthy). Build enthält „Dein Private Buyers Club“ und
  „erscheint nicht im Inserat“; „am schnellsten“ und „Vergleichsfahrzeuge“ nicht mehr enthalten.
- Build 17 gestartet: Android 9273cbcb (versionCode 29), iOS 1b2eb1b7 (buildNumber 17).

### 27.11.2026 (8) – Web: Diesel ans Ende, Import-Knopf; Build 16 (5198b78)

- Backup vorher: restic-Snapshot `cca25162`. Server auf `5198b78`; keine Migrationen, keine Functions.
- Web gebaut (Image 13:46 UTC, healthy). Build enthält „Link auslesen“ und die Treibstoff-Liste mit
  Diesel am Ende.
- Build 16 gestartet: Android c57f99d4 (versionCode 28), iOS 9ad21117 (buildNumber 16); iOS wird nach
  dem Build per eas submit an App Store Connect geschickt.
- Build 16 fertig, iOS an App Store Connect übertragen; AAB versionCode 28 bereit (Marc lädt hoch).

### 27.11.2026 (7) – Build-14-Rückmeldungen: Import-Funktion, Partnerschafts-Schalter, Vergleich (506ed32)

- Backup vorher: restic-Snapshot `7888937b`. Server auf `506ed32`; keine Migrationen.
- Functions neu gestartet: import-from-url antwortet 401 ohne Anmeldung (ok), neue Version enthält
  PLACEHOLDER („unknown“ → leer, code `empty`).
- Web gebaut (Image 12:43 UTC, healthy). Build enthält collab-requests-moved (Profil-Hinweis) und
  business-collab-allowed (Schalter im Business-Netzwerk).
- Build 15 gestartet: Android 89a30864 (versionCode 27), iOS b92048e6 (buildNumber 15).
- 14:05 beide Builds fertig; iOS per eas submit an App Store Connect.

### 27.11.2026 (6) – Club-Seite „Für Mitglieder“ / „Für Anbieter“, Vorschau ohne kaputtes Bild (fea7ee6)

- Backup vorher: restic-Snapshot `5edaa4f2`. Server auf `fea7ee6`; keine Migrationen.
- Web gebaut (Image 10:20 UTC, healthy). /pbc enthält pbc-audience, pbc-offer-offmarket,
  pbc-offer-events, pbc-features.

### 27.11.2026 (5) – Erklärseite Private Buyers Club, Kampagnen-Vorschau mit Feldern (e1294a4)

- Backup vorher: restic-Snapshot `a4690ba1`. Server auf `e1294a4`; keine Migrationen.
- Web gebaut (Image 10:10 UTC, healthy). /pbc (abgemeldet) enthält pbc-features, pbc-faq und
  /images/pbc/pbc-2.jpg; 5 Bilder unter public/images/pbc (Unsplash: noir, Tristan Balmaceda, Carl Gelin,
  Wes Tindel, Christopher Politano); pbc-intro-link für Mitglieder; preview-logo-slot im Client.

### 27.11.2026 (4) – Club-Karte mit Logo/Stichpunkten, Kampagnen-Vorschau (1851c89)

- Backup vorher: restic-Snapshot `972ecbe7`. Server auf `1851c89`; keine Migrationen.
- Web gebaut (Image 09:49 UTC, healthy). Build enthält ad-fallback-pbc-points (Server) und
  campaign-live-preview (3 Client-Chunks).

### 27.11.2026 (3) – Hand-Zeiger, Event-Knöpfe, Logo auf drivers.one-Karten; Testdaten Q21-02 (aa4d6c9)

- Backup vorher: restic-Snapshot `4760dc01`. Server auf `aa4d6c9`; keine Migrationen.
- Web gebaut (Image 09:37 UTC, healthy). Build enthält ad-fallback-logo und die Regel
  `button:not(:disabled)… {cursor:pointer}`.
- Testdaten (Marc 27.11. „Testkampagne ändern“): Kampagne `f7ed74d5` „F-07 Test (pro Anfrage)“
  zeigt für Q21-02 auf die fehlenden Dateien von „test abb“ (image_path
  `971ed26b-…/9e0e2e4d-….jpg`, logo_path `971ed26b-…/4f1d26c3-….jpg`); erscheint auf „Test ANNA
  BMW M3“. **Nach dem Test zurücksetzen:** image_path = `bf765c46-63fc-4599-a3d8-f0f490fcdc12.jpg`,
  logo_path = null.
- 27.11. ~10:50: Q21-02 von Marc ok → Kampagne `f7ed74d5` zurückgesetzt (image_path wie vorher, logo_path null).

### 27.11.2026 (2) – Nacharbeit Web-Test 27.11., Verzeichnis ohne Admins (5ef21b2)

- Backup vorher: restic-Snapshot `365a2c30`. Server auf `5ef21b2`.
- Migration 0147 (business_directory ohne aktive Admins; Definition aus 0140, prod-Fingerabdruck
  vorher gleich): Probelauf mit Rollback ok, eingespielt. tests/sql/business_directory_tests.sql
  6/6 PASS (neu: „aktive Admins fehlen (0147)“).
- Web gebaut (Image 09:20 UTC, healthy). Build enthält pbc-kampagne.jpg (123 KB), „Wo ist das Auto
  zugelassen“, my-event-details-link, business-directory-reset, Karten min-h-[2.75em].
- App-Teile (Anbieter-Karte, Land CH/DE, Zurücksetzen, ca., Bild Club-Karte) mit Build 14.

### 27.11.2026 (1) – Box „Partnerschaft anfragen“, Kampagnenbilder ohne kaputtes Symbol (bc918ca)

- Backup vorher: restic-Snapshot `f7745a96`. Server auf `1155237`, dann `bc918ca`; keine Migrationen.
- Web zweimal gebaut (Image 07:58 und 08:05 UTC, healthy). Build enthält „Kennst du jemanden, der
  dieses Auto kaufen“ (SSR-Chunk) und SafeImg (naturalWidth in 12 Client-Chunks); „Ohne Bild und
  Logo“ nicht mehr enthalten.
- Prüfung Kampagnen-Dateien: 19 Pfade HTTP 200, 4 fehlen (400) – Bild und Logo von „test abb“
  (awaiting_payment) und „TEST STAR ONE SUPER“ (rejected), Konto PARTNER; Ursache des kaputten Bilds.
  Neu blendet SafeImg ein nicht ladendes Bild ganz aus.
- App-Teil (Box, Texte, onError in AdCard) kommt mit Build 14.

### 26.11.2026 (6) – Web-Test Nachmittag, Wertprognose Verified, Founding ohne Admins, eDatenblatt (2f4299f)

- Backup vorher: restic-Snapshot `1c93cdff`. Server auf `2f4299f`.
- Migrationen 0144 (get_value_analysis: Verified + trend_10y_pct), 0145 (claim_founding_membership
  lehnt aktive Admins ab), 0146 (vehicle_vin10_ch, vehicle_lookup 'vin' zuerst eDatenblatt):
  gemeinsamer Probelauf mit Rollback ok, einzeln eingespielt.
- Fahrzeugdaten-Import neu (jetzt inkl. ASTRA eDatenblatt.csv): types 199701, vin 203828,
  stnr 2690699, vin10 48780.
- SQL-Tests: vehicle_lookup 14/14 PASS (Echtdaten-Zeile eDatenblatt angepasst: WP0ZZZ987R hat
  mehrere 718-Ausführungen, häufigste Spyder RS), founding_no_admins 3/3, claim_push_token 4/4,
  notifications 5/5.
- Web gebaut (Image 14:48 UTC, healthy). Smoke im Container: /, /autos, /events, /suche, /pbc 200;
  Lupe href=/suche; Build enthält „Mit Fahrzeugdaten“, „Partner finden“, ad-fallback-pbc.
- Functions unverändert. Probedateien /tmp/edbconv entfernt.

---

## Spätere Erweiterungen (bewusst nicht Teil von Version 3)

- **Next.js-Build ausserhalb des Servers** (z. B. GitHub Actions) — für jetzt baut Next.js direkt
  auf dem Produktionsserver (Schritt 15). Kein Launch-Blocker.
- **Point-in-Time-Recovery** — für jetzt tägliche restic-Snapshots (Schritt 17/18), PITR ist eine
  spätere Erweiterung derselben WAL-Infrastruktur, kein Widerspruch (siehe Klarstellung in
  Schritt 18) und kein Launch-Blocker.

---

## Anhang A — Instanzgrösse, real gemessen

(`docker stats --no-stream`, lokaler Stack im Leerlauf, 29.–30.09.2026)

| Container | RAM |
|---|---|
| kong | 641 MB |
| studio | 271 MB |
| realtime | 206 MB |
| pooler (supavisor) | 214 MB |
| storage | 153 MB |
| uptime-kuma | 160 MB |
| meta | 133 MB |
| imgproxy | 85 MB |
| db | 130 MB |
| rest | 33 MB |
| edge-functions | 28 MB |
| auth | 9 MB |
| pg-backup | 2 MB |
| analytics (Logflare, Logs-Overlay) | 529 MB |
| vector (Logs-Overlay) | 26 MB |
| **Summe (inkl. Logs-Overlay)** | **≈ 2.6 GB** |

Reiner Leerlauf ohne reale Last.

### Nachmessung 06.10.2026 und Bewertung „Medium" (4 GB, 2 vCPU)

Gemessen auf dem lokalen Stack (`docker stats --no-stream`, nach dem Testlauf des
Sicherheitsfixes, also mit geladenen Edge-Function-Workern) plus Next.js im Produktionsmodus:

| Posten | gemessen 06.10. | Annahme für Medium in Zürich |
|---|---|---|
| edge-functions | 664 MB (nach Last; im Leerlauf 28 MB) | 664 MB (Spitze angesetzt) |
| kong | 604 MB bei **8** Workern (je ~86 MB RSS, Master 49 MB) | ~200–250 MB: Kong startet einen Worker pro CPU, auf 2 vCPU also 2 (**Schätzung, nicht gemessen**) |
| studio | 273 MB | 273 MB (oder bei Bedarf stoppen) |
| realtime | 218 MB | 218 MB |
| pooler | 207 MB | 207 MB |
| storage | 155 MB | 155 MB |
| meta | 134 MB | 134 MB |
| db | 133 MB | 133 MB (wächst mit Daten/Cache) |
| imgproxy | 87 MB | 87 MB |
| rest, auth, pg-backup | 34 + 10 + 2 MB | 46 MB |
| uptime-kuma | 166 MB | 0 (läuft in Genf) |
| Logs-Overlay (analytics, vector) | 555 MB (29.09.) | 0 (auf Medium weggelassen) |
| Next.js `next start` | 127 MB Working Set nach 6 Seitenaufrufen | ~130–200 MB |
| **Summe Container + Next.js** | | **≈ 2.3–2.4 GB** |
| OS, Docker, Tailscale, Caddy | nicht gemessen | ~0.4–0.5 GB (**Annahme**) |
| **Gesamt Dauerbetrieb** | | **≈ 2.7–2.9 GB von 4 GB** |
| `next build` (Spitze, gemessen) | **1 083 MB** Working Set aller Build-Prozesse | kommt beim Build obendrauf |

**Bewertung:** Medium reicht für den Test- und Store-Review-Betrieb (wenige gleichzeitige
Nutzer:innen), mit rund 1 GB Reserve im Dauerbetrieb. **Knapp wird es beim Next.js-Build auf dem
Server** (Schritt 15): Dauerbetrieb plus 1,1 GB Build-Spitze liegt bei ≈ 3.8–4.0 GB. Deshalb
**Bedingungen für Medium:**
1. **4-GB-Swapfile** direkt nach dem Anlegen (fängt die Build-Spitze ab, verhindert OOM-Kills
   laufender Container).
2. **Kein Logs-Overlay** (spart ~0.55 GB).
3. Beim Build Studio vorübergehend stoppen (−0.27 GB) oder den Build ausserhalb machen (siehe
   „Spätere Erweiterungen").
4. Speicher beobachten: Kuma-Monitor auf freien RAM bzw. Swap-Nutzung (Schritt 23). Dauerhafte
   Swap-Nutzung im Normalbetrieb ist das Signal, Schritt 24a vorzuziehen.

CPU: 2 vCPU reichen für geringe Last; der Build dauert länger. Für den öffentlichen Launch bleibt
**Large** die Empfehlung (Schritt 24a): Postgres-Cache, Edge-Function-Worker und Realtime wachsen
mit echter Last, und erst dann kann das Logs-Overlay sinnvoll dazukommen.

## Anhang B — Resend-Domain-Verifizierung, geprüft

Echt geprüft (Resend-API + öffentlicher DNS-Lookup, 30.09.2026): DKIM, SPF, DMARC — alle drei
bereits korrekt eingerichtet bei Hostpoint. Müssen beim Cloudflare-Umzug 1:1 mitgenommen werden.

## Anhang C — Monatskosten (korrigiert 06.10.2026, Werte laut Exoscale-Portal)

Exoscale rechnet in **EUR**, nicht in CHF. Die früheren CHF-Werte stammten aus einer
automatisierten Web-Abfrage und waren zu niedrig: Disks und Block Storage kommen separat dazu.
Instanzpreise unten hat Marc im Portal geprüft. Disk-, Volume- und Storage-Posten sind nur
Grössenordnungen, genaue Werte zeigt das Portal beim Anlegen.

| Posten | Grösse/Zone | ca. EUR/Monat |
|---|---|---|
| Hauptserver (Supabase + Next.js), bis Schritt 24a | Medium, 4 GB/2 vCPU, Zürich | im Portal prüfen |
| Hauptserver ab Schritt 24a | Large, 8 GB/4 vCPU, Zürich | ~68 (Portal) |
| Systemdisk Hauptserver | 50 GB, Zürich | separat (Portal) |
| Block-Storage-Volume (Postgres + Storage) | 100 GB, Zürich | separat (Portal) |
| Uptime-Kuma-Host | Micro, 512 MB, Genf | ~5 (Portal) |
| Systemdisk Kuma | kleinste, Genf | separat (Portal) |
| Object Storage (Backup: DB + Storage-Dateien) | wenige GB anfangs, privat, Genf | nach Volumen |
| Cloudflare | Free-Plan | 0 |
| Tailscale | Free-Plan | 0 |
| restic | Open Source, keine Lizenzkosten | 0 |
| Ausgehender Traffic | abhängig vom Volumen | schwer vorab zu beziffern |
| **Summe mit Large (realistisch, laut Marc)** | | **~85–100 EUR/Monat** |

Bis zur Anlage (pausiert, siehe oben) fallen **keine** Exoscale-Kosten an (geprüft 06.10.2026,
alle acht Zonen leer). Mit Medium bis Schritt 24a entsprechend weniger; den Medium-Preis zeigt
das Portal, er ist hier bewusst nicht geschätzt.
