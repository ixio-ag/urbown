# UB05 – Arbeitsauftrag Claude Code, Block 3: Korrekturen, Netzwerke in einer App, App-Shell, Staging

Stand: 29.11.2026 · Projekt «urbown.com 2.0» · Repository `ixio-ag/urbown`
Teil 1 ist für Marc (Vorbereitung), Teil 2 die Nachricht an Claude Code, Teil 3 der Auftrag (Claude Code liest ihn im Repository).

---

## Teil 1 – Vorbereitung durch Marc (ca. 20 Min., plus Phase A)

1. **Grundlagen aktualisieren** in `docs/grundlagen/` (aus dem Projektwissen herunterladen, alte Fassungen ersetzen):
   - `urbown-master.md` (Version 8.5), `UB05-netzwerke.md`, `UB05-claude-code-block3.md` (diese Datei)
   - `UB01-architektur.md` und `UB02-design.md` prüfen, ob die aktuelle Fassung da ist (unverändert seit 13./18.11.)
2. **Vorlagen von drivers.one** in `docs/vorlagen/` ablegen (nur nach eigener Kontrolle: keine Schlüssel, Passwörter, Tokens, Push-URLs; **nicht** `TEST-ACCOUNTS.md`, nicht `.env`):
   - `drivers-one-CLAUDE.md` (die `CLAUDE.md` von drivers.one, K17)
   - `driversone/cx19-produktions-deployment.md`
   - `driversone/scripts/`: `deploy-push.sh`, `build-web.sh`, `prod-env-init.sh`, `prod-env-set.sh`, `set-env-secret.sh`, `put-origin-cert.sh`, `set-beta-password.sh`, `health-push.sh`, `rotate-secret.sh` (nur als Muster)
   - `driversone/Caddyfile.prod`, `driversone/docker-compose.prod.yml`, `driversone/cloud-init-zurich.yaml` (mit Platzhaltern, ohne Auth-Key), Abgleich-Skript der Security Group falls vorhanden
3. **Phase A aus `UB05-netzwerke.md` Abschnitt 4.1–4.3** (Resend-Domain, Cloudflare: SSL-Modus, Weiterleitungsregel, `kurztest`, Turnstile; Proton Pass; Tailscale-Policy). Kann parallel zu Block 3 laufen; das Ergebnis von `curl -sI https://kurztest.urbown.com` an Claude Code geben.
4. Claude Code im Repository starten (`cd C:\dev\urbown`, `claude`) und die Nachricht aus Teil 2 einfügen.
5. **Nach Teil F1** meldet Claude Code «HALT – Exoscale». Dann Phase B und C (`UB05-netzwerke.md` 4.4, 4.5), danach Claude Code mit «Weiter mit F2» fortsetzen lassen.

---

## Teil 2 – Nachricht an Claude Code (kopieren)

```
Block 3 – urbown 2.0 (UB05): Korrekturen aus der Abnahme von Block 2, Netzwerke als Mandanten in einer App, App-Shell, Superadmin «Netzwerke», Vorbereitung und erstes Deployment der Landingpage auf staging.urbown.com.
Lies zuerst docs/grundlagen/UB05-claude-code-block3.md (dein Auftrag), dann docs/grundlagen/UB05-netzwerke.md (Abnahme, Korrekturliste K12–K17, Abschnitte 2, 4, 5, 6), den aktualisierten urbown-master.md (8.5), UB01-architektur.md (2.3, 4, 6) und UB02-design.md (7.1, 8.11, 8.13, 8.17, 9).
Arbeite die Teile A bis G der Reihe nach ab, je Teil mindestens ein Commit (Autor Marc Klein <info@ixio.ch>, Präfix «UB05:»). Push auf main ist erlaubt.
HALT-Regel: Teil A–E und F1 nur lokal. Server, DNS, Exoscale, Cloudflare, Resend und Konten fasst du erst in F2/F3 an, und nur nach meiner ausdrücklichen Freigabe je Schritt. Kosten oder DNS-Änderungen machst du nie selbst.
Lies nie Dateien mit Zugangsdaten und gib keine geheimen Werte aus (nur Länge und Fingerabdruck). Werte von mir kommen nur über die Zwischenablage-Skripte.
Jeder als erledigt gemeldete Punkt braucht einen Beleg (Test, Abfrage, Befehl mit Ergebnis, Commit). Was nur ich prüfen kann, markierst du «wartet auf Marc».
Produktfragen sammeln und am Ende stellen, technische Kleinentscheide in docs/claude-code-uebergabe.md festhalten.
Am Ende: Bericht nach Teil 3, Abschnitt «Abschluss».
```

---

## Teil 3 – Auftrag Block 3

### Ziel
- Korrekturen K12–K17 aus der Abnahme von Block 2 sind umgesetzt.
- Netzwerke laufen lokal als Mandanten in einer App: Adressen `app.localhost:3100/[netzwerk]`, Kurzadressen `[kürzel].localhost:3100`, vorläufiger Login mit automatischer Weiterleitung und Netzwerk-Auswahl, Netzwerk-Wechsel, Sichtbarkeit und Rechte über RLS (mit Tests), Vorlage-Netzwerk, «Neue Stadt anlegen», «Netzwerk klonen», Branding.
- Die App-Shell nach UB02 (Sidebar, Kopfzeile Handy, Tab-Leiste mit «Erstellen», Menü) steht mit Platzhaltern für alle Module.
- Die Landingpage läuft auf `staging.urbown.com` (Server `urbown-prod`), hinter Cloudflare, Caddy und Basic-Auth, mit echtem Mailversand über Resend.

### Quellen und Vorrang
1. dieser Auftrag · 2. `UB05-netzwerke.md` · 3. `UB01-architektur.md` (Datenmodell) · 4. `UB02-design.md` mit Nachträgen `UB04-kommunen.md` 6 und `docs/design-ergaenzungen.md` · 5. Prototyp `netzwerk-app.html` · 6. Vorlagen von drivers.one (`docs/vorlagen/`) für Betrieb und Skripte.

### Grenzen (nicht in Block 3)
Login mit 6-stelligem Code, «Passwort vergessen», 2FA, Pflicht-`aal2` für den Superadmin, Mailvorlagen (UB06/UB07) · Einladungen (UB07) · Inhalte der Module (ab UB11) · Superadmin ausser «Netzwerke» (UB08) · Admin-Bereich der Stadt (UB10) · Supabase-Stack, `app`/`api` auf dem Server, Backups (UB06, Block 4) · Demodaten (UB24). **Die App kommt in Block 3 nicht auf den Server.**

### Teil A – Korrekturen aus der Abnahme (UB05-netzwerke.md 1.6)
1. **K12** `typo()`: «E-Mail»/«E-Mails» nie am Bindestrich trennen; «E-Mail-Adresse» nur nach «E-Mail-». Test: auf keiner Route endet eine gerenderte Zeile mit «E-» (320, 360, 640, 768, 1280 px; z. B. über `Range.getClientRects()` je Textknoten).
2. **K13** `/netzwerke`: unter 680 px Kartenliste, ab 680 px Tabelle; eine Datenquelle (`web/src/content/networks-public.ts`). axe und Überlauf-Test.
3. **K14** `/staedte` Hero: h1 bei 1280 px höchstens 4 Zeilen (zuerst Spaltenverhältnis wie `/eigentuemer`, sonst `--text-display-1-form`). Zeilenzahl im Bericht.
4. **K15** Abnahme-Skript: vor jeder Aufnahme scrollen und auf alle Bilder warten (`complete` + `decode()`), sonst Abbruch. Alle Abnahme-Bilder neu.
5. **K16** `status`/`clock`: Pfade vergleichen; gleich → `status` als Alias, Tafel-Vermerk «= clock».
6. **K17** `CLAUDE.md` mit `docs/vorlagen/drivers-one-CLAUDE.md` abgleichen: allgemeine Regeln übernehmen (Einzelnachweis, «wartet auf Marc», HALT vor Kosten/DNS, Werte nur per Zwischenablage-Skript, keine interaktive Sitzung für Eingaben, Gitleaks-Hinweise), urbown-Regeln behalten. Abweichungen im Bericht.

### Teil B – Datenmodell, Rechte, RLS (UB05-netzwerke.md 2.5–2.7, 2.12; UB01 4.1)
1. Migrationen (fortlaufend nummeriert, je Datei eine Aufgabe, lokal mit `migrate-local.sh` und auf leerer DB lauffähig):
   - `networks` (UB01 4.1 + `is_template`, `created_by`, `created_at`, `updated_at`), `private.reserved_slugs` (Liste 2.1), Prüfung Kürzel-Format und reservierte Kürzel per Check/Trigger.
   - `profiles` (1:1 zu `auth.users`, Anlage per Trigger bei neuem Auth-Konto), `memberships`, `private.audit_log`, `categories`, `posts` (Grundform, 2.12).
   - Hilfsfunktionen aus 2.6 (`security definer`, `stable`, `set search_path = ''`), Policies für `networks`, `profiles`, `memberships`, `categories`, `posts`; `private.apply_content_policies(regclass)` für alle späteren Inhaltstabellen; View `network_directory`; Funktion `get_network_login_info(slug)` für `anon`.
   - **Schutz-Trigger** für `profiles`, `memberships`, `networks` und Inhalte (2.6). Grundsatz: lieber ablehnen (Fehler mit klarer Meldung) als still zurücksetzen; Ausnahme Service-Rolle.
   - Vorlage-Netzwerk `vorlage` mit Kategorien und Standard-Einstellungen (2.7); `private.copy_network_structure(quelle, ziel)` mit Kopierfunktion je Modul (Block 3: Kategorien, Einstellungen).
   - RPCs: `touch_network_visit(network_id)` (2.4, höchstens alle 30 Min.), `log_superadmin_enter(network_id)`, `my_networks()` (zugängliche Netzwerke mit Rolle, Badge, `last_visit_at`).
   - Speicherbereich `network-branding` (öffentlich lesen; Logo PNG/JPG/WebP max. 1,5 MB, Titelbild JPG/WebP max. 5 MB; schreiben nur Admin des Netzwerks/Superadmin, Pfad `network_id/…`).
2. **RLS-Tests** (`tests/sql/`, Ausführung in einer Transaktion mit Rollback, wie drivers.one): Personen anon · Mitglied Mannheim · Mitglied Demo · Mitglied beider · Admin Mannheim · Moderator Mannheim · Superadmin · Mitgliedschaft gesperrt · Konto gesperrt · Admin eines Netzwerks «in Vorbereitung». Je Person: Netzwerke, Profile (mit `netz`/`alle`), Mitgliedschaften, Posts (`netz`/`alle`, `live`/`wartet`/`ausgeblendet`, gelöscht), Speicherbereich. **Angriffstests:** Mitglied setzt `is_superadmin`, eigene Rolle, eigenen Status, `network_id` eines Posts, `moderation`; Admin ändert Kürzel/Status/Vertrag; Admin entfernt den letzten Admin; Mitglied schreibt in fremdes Netzwerk; anon liest `networks`. Ergebnis als Tabelle im Bericht (Erwartung/Ist).
3. **Lokale Testdaten** nur über ein Skript, das auf dem Server nicht läuft (`docker/scripts/seed-local.sh`, bricht ab, wenn `NODE_ENV=production` oder Host nicht lokal): Netzwerke `mannheim` (aktiv), `demo` (aktiv, Vertrag demo), `heidelberg` (in Vorbereitung), `gesperrt-test` (gesperrt); Testkonten je Persona aus B2 über die GoTrue-Admin-API (`create-test-account.sh` wie drivers.one), Passwörter nur in der gitignorierten `docker/scripts/TEST-ACCOUNTS.md`; einige Posts mit `netz`/`alle`.

### Teil C – Adressen, Login, Weiterleitung, Wechsel (UB05-netzwerke.md 2.1–2.4)
1. **`proxy.ts`:** App-Host wie bisher; Kurzadressen-Rückfall (2.2) für `*.urbown.com` und lokal `*.localhost` → 302 `app…/[kürzel]`, feste Namen ausgenommen. Test: `mannheim.localhost:3100/irgendwas` → `app.localhost:3100/mannheim`; `app.localhost` und `localhost` unverändert.
2. **Vorläufiger Login** (UB02 8.17, Schritte E-Mail → Passwort, `@supabase/ssr`, Sitzung im Cookie, «Angemeldet bleiben» noch ohne Wirkung ausser Cookie-Dauer): Meldungen neutral («E-Mail oder Passwort stimmen nicht.»), unbekannte Adressen gehen ebenfalls in den Passwort-Schritt. Hinweis im Code und im Bericht: wird in UB06 ersetzt.
3. **Weiterleitung nach dem Login** genau nach 2.3 (Reihenfolge `next` → Superadmin → 0/1/2+ Netzwerke); `next` nur App-Pfade. Seiten `/auswahl` (grosse Zeilen, «Zuletzt besucht»), `/kein-netzwerk`, «Kein Zugang» (404, ein Text für alle Fälle), Abmelden per POST.
4. **Netzwerk-Kontext:** Layout `/[netzwerk]` lädt das Netzwerk über RLS; kein Zugang → «Kein Zugang»-Seite. `touch_network_visit` beim Betreten. Superadmin ohne Mitgliedschaft: Leiste «Als urbown.com in [Stadt]» + «Verlassen», `log_superadmin_enter` einmal je Sitzung.
5. **Netzwerk-Wechsel** nach 2.4: Liste von Links (kein sofort navigierendes `select`), gleiches Modul im Ziel, `admin` nur mit Recht. Desktop aufklappbar, Handy als Sheet.
6. **Login-Seite mit Kurzadresse:** `?next=/mannheim` und Netzwerk aktiv → Zeile «Anmelden bei urbown Mannheim» (über `get_network_login_info`); sonst generisch.

### Teil D – App-Shell (UB05-netzwerke.md 2.11, UB02 7.1, 8.13)
1. `components/app/`: `AppShell`, `Sidebar`, `MobileTop`, `TabBar`, `CreateSheet`, `MenuSheet`, `NetworkSwitch`, `NetworkHeader` (Branding-Card), `SuperadminBar`, `PageHeader`. Nur Grundbausteine und Tokens; neue Tokens/Bausteine in `docs/design-ergaenzungen.md` (Abschnitt «Block 3»).
2. Alle Modul-Routen aus 2.1 als Platzhalter mit Seitenkopf und leerem Zustand; Dashboard mit `NetworkHeader`. Erstellen-Sheet: 9 Kacheln → Platzhalterseiten. Menü-Sheet: alle übrigen Ziele, Netzwerk-Wechsel, Abmelden.
3. Verwaltung in der Sidebar nur mit Recht (`Admin [Stadt]` für Admins des Netzwerks, `urbown.com` für den Superadmin) – serverseitig entschieden, nicht nur ausgeblendet.
4. Seitentitel «[Bereich] – urbown [Stadt]», `lang="de"`, Sprunglink, Landmarken, `aria-current`, `scroll-padding` für Kopfzeile und Tab-Leiste, Safe-Area.
5. App ohne Archivo 900; Leistung: Login und Dashboard-Platzhalter mobil Lighthouse ≥ 90 / ≥ 95 / ≥ 90 (SEO entfällt, `noindex`).

### Teil E – Superadmin «Netzwerke» (UB05-netzwerke.md 2.8–2.10)
1. `/superadmin` mit Reiter «Netzwerke» (übrige Reiter als Platzhalter für UB08): Tabelle (Kartenliste unter 680 px) mit Stadt, Adresse `app.urbown.com/…`, Kurzadresse, Land, Vertrag, Status, Pilot-Ende, Mitglieder (View), Aktionen «Betreten», «Logo & Website», «Klonen», Status ändern (mit Bestätigungsdialog).
2. **«Neue Stadt anlegen»** (Modal, Felder 2.8, Kürzel-Vorschlag und Live-Prüfung) → Edge Function `create-network` (nur Superadmin, eine Transaktion, Admin-Konto ohne Mail über die GoTrue-Admin-API, `first_login_pending = true`, Audit-Log). Ziel: unter 5 Minuten inkl. Branding (Klicktest mit Zeitangabe im Bericht).
3. **«Netzwerk klonen»** (2.9) über dieselbe Kopierfunktion, Häkchen «Logo und Website übernehmen» (Dateien kopieren). Kein «Mit Demodaten füllen».
4. **«Logo & Website»** (2.10): Organisation, Logo, Website (https:// ergänzen), Button-Text (max. 30), Titelbild; Upload mit Dropzone (UB02 8.2), Vorschau, Fehler am Feld.
5. Tests: Kürzel reserviert/doppelt/ungültig; anlegen → Netzwerk in Vorbereitung, Kategorien aus der Vorlage, Admin hat Zugang, Mitglied nicht; aktiv setzen → Mitglieder haben Zugang; klonen ohne Personendaten (Zählung Mitglieder/Posts im Klon = 0); Nicht-Superadmin erhält 403 von der Edge Function.

### Teil F – Deployment-Vorbereitung und erstes Deployment (UB05-netzwerke.md 4, 5, 6)
**F1 – lokal, ohne Server (vor dem HALT):**
1. `docker/cloud-init-urbown.yaml` nach dem Muster von drivers.one (Tailscale mit Platzhalter `__TS_AUTHKEY__`, Tag `tag:urbown-prod`, `sshd`-Härtung, 4-GB-Swap, `swappiness` 10, Zeitzone UTC, unattended-upgrades). Kein Schlüssel im Repository.
2. Skripte unter `docker/scripts/` aus den Vorlagen angepasst und lokal getestet, wo möglich: `deploy-push.sh` (nur gepushter, sauberer `main`, git bundle + SHA-256, Ziel `/mnt/data/urbown`), `build-web.sh`, `prod-env-init.sh`, `prod-env-set.sh` (CR-Entfernung mit echter CR-Eingabe testen), `put-origin-cert.sh`, `set-basic-auth.sh`, `health-push.sh` (Swap ab 3 GB, Platte ab 80 %, Container, Caddy; Push-URL aus `.env`), `sg-check.sh` (Security Group gegen die aktuelle Cloudflare-Liste).
3. `docker/Caddyfile.prod` für `staging.urbown.com` (Origin-Zertifikat, Basic-Auth-Hash aus Umgebungsvariable, `X-Robots-Tag: noindex, nofollow`, `trusted_proxies` Cloudflare, `header_up X-Real-IP {client_ip}`, JSON-Log mit `client_ip`, 14 Tage). Blöcke für `app`/`api` vorbereitet, aber auskommentiert.
4. Web-Container für Produktion: nur `127.0.0.1:3000`, keine `.env` im Image (Prüfung im Build), Rate-Limit des Kontaktformulars liest die echte IP nur aus `X-Real-IP` (Test mit gefälschtem `X-Forwarded-For`).
5. **Runbook `docs/produktions-deployment.md`** nach dem Muster CX19: Tabelle Schritt · Stand · Beleg, HALT-Punkte, Rollback, Update-Ablauf; Phasen A–D und S0–S9 aus `UB05-netzwerke.md`.
6. **HALT – Exoscale:** Melde «F1 fertig, bitte Phase B und C (UB05-netzwerke.md 4.4, 4.5)». Warte auf «Weiter mit F2».

**F2 – Server einrichten (nur nach Freigabe, Zugang über Tailscale-SSH):** Schritte S1–S2 aus `UB05-netzwerke.md` 5, je mit Beleg im Runbook. Von aussen prüfen: nur 443 aus Cloudflare erreichbar (IPv4/IPv6).

**F3 – Landing auf Staging (nur nach Freigabe):** Schritte S3–S9. Werte setzt Marc mit `prod-env-set.sh NAME` bzw. `put-origin-cert.sh`/`set-basic-auth.sh`; du zeigst nur Länge und Fingerabdruck. Prüfungen S7 vollständig, inkl. Mailtest (Marc bestätigt Eingang und `dkim=pass`) und Lighthouse gegen Staging (FCP/LCP). Kuma-Monitore anlegen ist «wartet auf Marc».

### Teil G – Tests und Abnahme-Material
1. **Playwright** (neu und bestehende grün): Kurzadresse lokal; Login → 1 Netzwerk direkt, 2 Netzwerke → `/auswahl`, `next` wirkt, `next=//evil.example` ignoriert; bestehende Sitzung → zuletzt besuchtes Netzwerk; Netzwerk ohne Mitgliedschaft und unbekanntes Kürzel → dieselbe 404-Seite; Netzwerk in Vorbereitung: Admin ja, Mitglied nein; Wechsel behält das Modul; Superadmin-Leiste; Sidebar ohne Verwaltung für Mitglieder; Handy: Tab-Leiste, Erstellen-Sheet, Menü-Sheet per Tastatur, Fokus bleibt im Sheet, `Esc` schliesst; axe auf Login, Auswahl, Dashboard, je einer Modulseite, Superadmin «Netzwerke», «Neue Stadt anlegen».
2. **SQL-Tests** aus B2 mit Ergebnis-Tabelle.
3. **Lighthouse** wie bisher für die 7 Landing-Seiten (lokal) plus Login und Dashboard der App (mobil, mit FCP/LCP/TBT/CLS); auf Staging Start und `/staedte`.
4. **Abnahme-Bildschirmfotos** `tests/output/abnahme/`: die 7 Landing-Seiten (360/768/1280) neu; App: Login, Auswahl, Dashboard mit Netzwerk-Kopf, Erstellen-Sheet, Menü-Sheet, Netzwerk-Wechsel offen, Superadmin «Netzwerke», «Neue Stadt anlegen» – je 360 und 1280 px.
5. Manuell: Tastatur-Durchgang App-Shell, Zoom 200 %, 320 px.

### Abschluss (Bericht an Marc)
Kurz und auf Deutsch, auch in `docs/claude-code-uebergabe.md`:
1. Was gebaut ist (je Teil A–G ein Satz) und **letzter Commit** (Hash).
2. Korrekturliste K12–K17 mit Status und Beleg.
3. RLS-Testtabelle (Personen × Prüfungen, Erwartung/Ist) und Angriffstests.
4. Lighthouse-Tabellen (Landing lokal, App lokal, Staging) mit FCP/LCP/TBT/CLS; axe-Ergebnis; Anzahl Tests.
5. Runbook-Auszug Staging: jeder Schritt S1–S9 mit Beleg oder «wartet auf Marc».
6. Abweichungen von UB05/UB02 mit Grund; neue Tokens/Bausteine.
7. Offene Fragen an Marc.
8. Was Marc prüfen soll: `app.localhost:3100` (Testkonten aus `TEST-ACCOUNTS.md`), `mannheim.localhost:3100`, Superadmin «Neue Stadt anlegen» mit Stoppuhr, `https://staging.urbown.com` (Basic-Auth), Kontaktformular auf Staging, Kuma.
