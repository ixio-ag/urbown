# Claude Code – Übergabe

Laufend gepflegt von Claude Code. Stand, Befehle, Entscheide und offene Fragen an Marc.

## Stand Block 3 (UB05) – abgeschlossen bis auf Prüfungen durch Marc (04.12.2026)

| Teil | Inhalt | Status | Beleg |
|---|---|---|---|
| Vorab | Vorlagen drivers.one nach `docs/vorlagen/` | ✅ | `97a1d39` (HTTPS-Klon, gelesen, Gitleaks 0, IPs ersetzt, Klon gelöscht) |
| A | K12–K17 | ✅ | `21fe57a` |
| B | Datenmodell, RLS, Schutz-Trigger, Seed | ✅ | `4791d35`, `cb491f6` (0013); `sh tests/sql/run.sh` → 116 PASS / 0 FAIL |
| C | Adressen, Login, Weiterleitung, Zugang | ✅ | `a4d76b3` |
| D | App-Shell | ✅ | `484616f` |
| E | Superadmin «Netzwerke» | ✅ | `3a3d452`, `cb491f6`; Edge Functions 21/21, Superadmin-Tests 3/3, Playwright gesamt 65/65 |
| F1 | Deployment-Vorbereitung (lokal) | ✅ | `f3d2109`; Runbook `docs/produktions-deployment.md` mit Belegen |
| F2/F3 | Server, Staging, Überwachung | ✅ | Runbook Phase D S0–S9 mit Belegen je Schritt (Freigaben Marc 04.12.2026); staging.urbown.com live hinter Basic-Auth, Kuma auf `urbown-monitor-geneva`; letzter Server-Stand `3c13807` |
| G | Tests, Lighthouse, Abnahme-Material, Bericht | ✅ | `c3de769`; Bericht Block 3 unten |

**Antworten und Entscheide Marc (03.12.2026)**
1. Kürzel-Vorschlag «ä/ö/ü» → «ae/oe/ue», «ß» → «ss» gilt überall: eine Funktion `networkSlug()` (`web/src/lib/slug.ts`) für Adress-Kasten und «Neue Stadt anlegen», Test `interaktion.spec.ts` (Zürich → `zuerich`, Bad Säckingen → `bad-saeckingen`, Köln → `koeln`).
2. Titel vorläufig: Login ohne bekannte Stadt «Das Netzwerk Ihrer Innenstadt», «Noch kein Netzwerk», «Kein Zugang» (bzw. h1 «Dieses Netzwerk ist nicht verfügbar»); endgültige Texte in UB06.
3. **Abweichung (angenommen):** «Kein Zugang» liefert echten Status 404, den Inhalt zeigt Next 16.4 mit `cacheComponents` aber nur mit JavaScript (vorgerenderte Seite mit `notFound()` → Fehlergerüst, Inhalt im Browser). Das Kontaktformular der Landingpage funktioniert ohne JavaScript weiter (Test «ohne JavaScript» grün, Landing-Routen bleiben statisch ○). Prüfung in UB06.
4. `last_visit_at` bei jedem Besuch, «neu seit Ihrem letzten Besuch» (`prev_visit_at`) höchstens alle 30 Minuten: angenommen.
5. Phase-A-Ergebnis im Runbook eingetragen.
6. Kürzel `teilen`, `gesuch`, `gesuche` reserviert (Migration 0013, SQL-Test).
7. Klein starten: `urbown-prod` als `standard.small` (2 GB, 4 GB Swap), Systemdisk 20 GB, Volume 10 GB, Backup-Bucket erst in UB06 (Runbook, cloud-init, `health-push.sh` RAM 200 MB, `build-web.sh` prüft Swap, Build mit 1,5 GB Node-Speicher).
8. Getrennt von drivers.one: eigener Überwachungs-Server `urbown-monitor-geneva` (ch-gva-2, `standard.micro`, Tag `tag:urbown-monitor`, Kuma nur 127.0.0.1:3001 + `tailscale serve`), keine Tailscale-Regel zu drivers.one-Tags, exo-Profil `urbown2` in allen Befehlen.

## Bericht Block 3 (UB05, 04.12.2026)

### 1. Was gebaut ist
- **A** K12–K17 umgesetzt (`21fe57a`).
- **B** Datenmodell Netzwerke, Profile, Mitgliedschaften, Inhalte; RLS auf jeder Tabelle mit Hilfsfunktionen in `private`, Schutz-Trigger, Vorlage-Netzwerk, Speicher für Logos/Titelbilder; Migrationen 0002–0013 (`4791d35`, `cb491f6`).
- **C** Adressen (`app.urbown.com/[kürzel]`, Kurzadresse `[kürzel].urbown.com` → 302), Login in zwei Schritten, Weiterleitung nach Rolle und letztem Besuch, «Noch kein Netzwerk», «Kein Zugang» (`a4d76b3`).
- **D** App-Shell: Sidebar, Handy-Tab-Leiste mit Sheets «Erstellen» und «Menü», Netzwerk-Wechsel, Modul-Platzhalter (`484616f`).
- **E** Superadmin «Netzwerke»: anlegen (Klicktest), klonen ohne Personendaten, Logo & Website, Status; Edge Functions `create-network`, `clone-network` (`3a3d452`, `cb491f6`).
- **F** Deployment: Runbook, Server-Skripte, Caddy, cloud-init (F1 `f3d2109`); Server `urbown-prod`, Staging hinter Basic-Auth, Kuma auf `urbown-monitor-geneva` (F2/F3, Runbook Phase D, Server-Stand `3c13807`).
- **G** Volle Testläufe, Lighthouse Landing/App/Staging, Abnahme-Aufnahmen Landing und App, Design-Ergänzungen, dieser Bericht (`c3de769`). Dabei behoben: Superadmin-Tabelle bei 1280 px abgeschnitten (Aktionen in einer Zeile erzwungen) und Adressen mitten im Wort umbrochen.

### 2. Korrekturliste K12–K17
| Nr. | Status | Beleg |
|---|---|---|
| K12 «E-Mail» nie am Bindestrich trennen | ✅ | `typo()` schützt «E-Mail(s)», auch in `FieldError`; Test `layout.spec.ts` «Keine Zeile endet mit «E-»» auf allen Routen bei 320, 360, 640, 768, 1280 px grün |
| K13 `/netzwerke` Karten unter 680 px | ✅ | eine Quelle `content/networks-public.ts`; Überlauf-Test (`layout.spec.ts`) und axe (`routes.spec.ts`) grün |
| K14 `/staedte` h1 ≤ 4 Zeilen bei 1280 px | ✅ | `Hero wide` (1,8 : 1); Aufnahme `staedte-1280.png`: **4 Zeilen** («Ein Netzwerk / für alle, die Ihre / Innenstadt / besitzen.») |
| K15 Abnahme wartet auf alle Bilder | ✅ | `loadAllImages()` (scrollen, `complete` + `decode()`, sonst Abbruch); alle Abnahme-Bilder am 04.12.2026 neu (21 Landing + 14 App + Icon-Tafel) |
| K16 `status` = `clock` | ✅ | gleicher Pfad → Alias `ICON_ALIASES`, Icon-Tafel vermerkt «= clock» |
| K17 `CLAUDE.md` abgeglichen | ✅ | Einzelnachweis, «wartet auf Marc», Kosten/DNS nie selbst, Zwischenablage-Skripte, keine interaktive Sitzung, Länge + Fingerabdruck, Gitleaks-Hook (`21fe57a`) |

### 3. RLS-Tests (`sh tests/sql/run.sh`: 116 PASS / 0 FAIL, davon 25 Angriffe)
Personen: `anon`, Mitglied Mannheim (M_MA), Mitglied Demo (M_DE), Mitglied beider (M_BOTH), Admin Mannheim (A_MA), Moderator Mannheim (MOD_MA), Superadmin (SA), Mitgliedschaft gesperrt (GESP_MS), Konto gesperrt (GESP_KONTO), Admin Heidelberg in Vorbereitung (A_HD), Mitglied Heidelberg (M_HD).

| Person | Netzwerke sichtbar (Erwartung = Ist) | Profile | Posts | Prüfungen |
|---|---|---|---|---|
| anon | keine (ERR) | keine | keine | 8 |
| M_MA | Mannheim | 5 aktive Mitglieder Mannheim | live (Netz + alle), eigener wartender | 33 |
| M_DE | Demo | 2 | live Demo + «alle» | 6 |
| M_BOTH | Demo, Mannheim | 5 | live beider + eigener ausgeblendeter | 5 |
| A_MA | Mannheim | 7 inkl. gesperrter | alle Zustände Mannheim | 18 |
| MOD_MA | Mannheim | 7 | alle Zustände Mannheim | 7 |
| SA | alle inkl. Vorlage | alle 10 | alle | 15 |
| GESP_MS, GESP_KONTO | keine | nur eigenes | keine | je 5 |
| A_HD | Heidelberg (in Vorbereitung) | 3 | Heidelberg + «alle» | 6 |
| M_HD | keine (Netz in Vorbereitung) | nur eigenes | keine | 7 |

Angriffstests (alle abgewiesen): eigenes `is_superadmin`/Kontostatus/Rolle setzen; letzten Admin entfernen oder herabstufen (auch als Superadmin); `network_id` eines Posts ändern; eigenen Post freigeben; Sichtbarkeit fremder Posts als Moderator; fremden Post weich löschen; `soft_delete_content` auf andere Tabelle; endgültig löschen; Admin ändert Kürzel/Status/Vertrag; Post in fremdes Netzwerk oder als andere Person; Mitgliedschaft selbst anlegen; Mitglied in der Vorlage; anon liest Netzwerke; `network_stats`, Audit-Log lesen; Struktur kopieren; Superadmin-Eintritt protokollieren; Kürzel-Prüfung als Mitglied. Dazu Speicher (Logo nur eigenes Netzwerk, ≤ 1,5 MB, Titelbild nur JPG/WebP), Kürzel reserviert (`teilen`, `gesuch`, `gesuche`, `admin`, `vorlage`), Besuch merken (30-Minuten-Regel).

### 4. Lighthouse (mobil) und Tests
**Landing lokal** (`next start`, `SITE_INDEXABLE=true`, 04.12.2026)

| Seite | Perf. | A11y | Best Pr. | SEO | FCP | LCP | TBT | CLS |
|---|---|---|---|---|---|---|---|---|
| / | 99 | 100 | 100 | 100 | 1,1 s | 1,1 s | 92 ms | 0,00 |
| /eigentuemer | 99 | 100 | 100 | 100 | 0,9 s | 0,9 s | 127 ms | 0,00 |
| /staedte | 99 | 100 | 100 | 100 | 1,1 s | 1,1 s | 101 ms | 0,00 |
| /funktionen | 99 | 100 | 100 | 100 | 1,1 s | 1,1 s | 96 ms | 0,00 |
| /preise | 98 | 100 | 100 | 100 | 0,9 s | 0,9 s | 168 ms | 0,00 |
| /netzwerke | 97 | 100 | 100 | 100 | 0,9 s | 0,9 s | 192 ms | 0,00 |
| /kontakt | 99 | 100 | 96 | 100 | 0,9 s | 0,9 s | 102 ms | 0,00 |

**App lokal** (`node tests/lighthouse/app.mjs`, app.localhost, immer noindex → SEO ohne Ziel)

| Seite | Perf. | A11y | Best Pr. | SEO | FCP | LCP | TBT | CLS |
|---|---|---|---|---|---|---|---|---|
| Login `/` | 99 | 100 | 100 | 54 | 1,1 s | 1,1 s | 108 ms | 0,00 |
| Dashboard `/mannheim` (angemeldet) | 95 | 100 | 100 | 54 | 1,6 s | 1,6 s | 236 ms | 0,00 |

**Staging** (über Cloudflare, Basic-Auth, noindex → SEO tief gewollt)

| Seite | Perf. | A11y | Best Pr. | SEO | FCP | LCP | TBT | CLS |
|---|---|---|---|---|---|---|---|---|
| / | 95 | 100 | 100 | 61 | 1,1 s | 1,1 s | 261 ms | 0,00 |
| /staedte | 95 | 100 | 100 | 61 | 1,1 s | 1,1 s | 268 ms | 0,00 |

**axe** (WCAG 2.2 AA): 0 Verstösse auf allen 11 Landing-Routen, `/_styleguide`, App (Login, Auswahl, Dashboard, Modulseite, Kein Zugang), Superadmin Tabelle und Kartenliste.
**Tests:** Playwright 65/65 · SQL 116/116 · Edge Functions 21/21 · Server-Skripte 37 PASS · Abnahme 29 Tests (21 Landing, Icon-Tafel, 7 App-Tests mit 14 Aufnahmen; erster Lauf 28/29, Selektor für die Handy-Kartenliste korrigiert, danach 2/2) · Lint und Typecheck ohne Fehler.

### 5. Runbook Staging (Auszug, Belege in `docs/produktions-deployment.md`)
| Schritt | Stand |
|---|---|
| S0 Voraussetzungen | erledigt (Phase A–C; B3 `sg-check.sh` nach UB06 verschoben, Entscheid Marc) |
| S1 Server-Grundlage | erledigt: Volume `/mnt/data` ext4/UUID/nofail, Swap 4 GB, sshd nur Schlüssel; Neustart-Test S2b bestanden |
| S2 Docker und Caddy | erledigt: Docker 29.10.1, Compose v5.8.1, Caddy v2.11.9 |
| S3 Code | erledigt: Bundle mit SHA-256, Server = `origin/main` |
| S4 Werte | erledigt: Länge + Fingerabdruck je Wert, CR 0 |
| S5 Origin-Zertifikat | erledigt: bis 30.11.2041, Schlüssel passt; Rechtefehler `/etc/caddy/certs` behoben |
| S6 Web und Caddy | erledigt: Build 69 s, `healthy`, 0 `.env` im Image; Logdatei-Rechte behoben |
| S7 Prüfen von aussen | erledigt: 401/200 je Route, Downloads, HSTS + X-Robots-Tag je 1×, Server direkt zu (IPv4/IPv6), `client_ip` echt, Testmail `dkim=pass`/`dmarc=pass` (Marc); Cloudflare-Cache-Lücke gefunden und behoben |
| S8a Kuma | erledigt: 2.5.13-slim, nur Tailnet, 2FA (Marc) |
| S8b Überwachung | erledigt: drei Monitore UP, Cron alle 5 Min. belegt |
| S9 Abschluss | erledigt |

### 6. Abweichungen und neue Bausteine
- «Kein Zugang» 404 mit Inhalt nur mit JavaScript (angenommen 03.12., Prüfung UB06).
- Kein Exoscale-Bucket, `standard.small` statt Medium (Entscheid «klein starten»; UB06).
- HSTS ohne `includeSubDomains`/`preload` (Entscheid 41); Staging verbietet Cloudflare das Zwischenspeichern (`Cloudflare-CDN-Cache-Control: no-store`), entfällt beim Go-Live.
- Rate-Limit nur lokal belegt (F1), nicht auf Staging (Entscheid Marc: eine Testmail).
- Keine neuen Tokens; neue Bausteine siehe `docs/design-ergaenzungen.md` Abschnitt «Block 3».

### 7. Offene Fragen an Marc
Keine Produktfragen offen. Ausstehend: gespeicherte Tailscale-Policy (mit urbown-Tests, SSH «check») zum Ablegen.

### 8. Was Marc prüfen soll
- `http://app.localhost:3100` mit den Testkonten aus `docker/scripts/TEST-ACCOUNTS.md` (Login, Auswahl, Wechsel, Sheets am Handy).
- `http://mannheim.localhost:3100` → Weiterleitung auf `app.localhost:3100/mannheim`.
- Superadmin «Neue Stadt anlegen» mit Stoppuhr (automatisiert gemessen im Test `superadmin.spec.ts`).
- `https://staging.urbown.com` mit Basic-Auth: alle Seiten, Downloads, Kontaktformular.
- Kuma `http://urbown-monitor-geneva:3001`: drei Monitore grün, Test-Benachrichtigung per E-Mail.
- Abnahme-Bilder `tests/output/abnahme/` (Landing 360/768/1280, App 360/1280, `icons.png`).

## Stand Block 2

**Block 2 (UB04) abgeschlossen am 26.11.2026** – Bericht unten im Abschnitt «Bericht Block 2». Block 1 (UB03) abgeschlossen am 20.11.2026, abgenommen mit Korrekturen am 26.11.2026.

| Teil | Inhalt | Status |
|---|---|---|
| A | Korrekturen K1–K11 aus der Abnahme von Block 1 | ✅ (K11 entfällt, keine Vorlage) |
| B | Seite «Für Städte & Ämter» nach UB04 Abschnitt 4 | ✅ |
| C | Downloads mit Metadaten und Kopfzeilen | ✅ |
| D | Design-Ergänzungen nachgeführt | ✅ |
| E | Tests, Lighthouse, Abnahme-Bildschirmfotos | ✅ 41 Tests grün, Lighthouse ≥ Ziel |

## Bericht Block 2

### 1. Was gebaut ist
Letzter Code-Commit: **`02c10cd`** (danach nur noch dieser Bericht; dessen Hash steht in der Nachricht an Marc).
- **A:** Silbentrennung in Titeln aus (`hyphens: manual`), `<Brand>`/`<Nowrap>`/`typo()` für alle Inhaltstexte, Kontakt-h1 mit `--text-display-1-form` (4 Zeilen bei 1280 px), Hinweis «Bitte JavaScript aktivieren» im `<noscript>` und als Server-Antwort, `RuleGrid fillLast` auf `/funktionen`, Icon-Tafel, 5 Einblick-Bilder neu (ohne Prototyp-Hinweis, ohne «ß», mit Dezimalkomma).
- **B:** `/staedte` neu nach 4.1–4.11 in der vorgegebenen Reihenfolge, Texte wörtlich; Inhalte als Daten in `funding.ts` (mit `stand`), `downloads.ts`, `faq-staedte.ts`, `reference.ts`; neue Bausteine `DownloadCard`, `CtaBand`, `TaskSplit`, `SquareList`, `DownloadLink`. Keine zusätzlichen Client-Komponenten.
- **C:** 5 Dateien in `web/public/downloads/`, `scripts/download-meta.mjs` (pdf-lib) als `prebuild` → `downloads.meta.json` («PDF · 8 Seiten · 206 KB»), Kopfzeilen nach C3. **CSP:** Downloads kommen aus eigener Quelle (`default-src 'self'`), keine Änderung nötig – bestätigt. Kein Sitemap-Eintrag.
- **D:** `docs/design-ergaenzungen.md`: Block 1 als «angenommen in UB04 6.1» markiert, Einträge aus Block 2 ergänzt.
- **E:** neuer Test `staedte.spec.ts` (axe, eine h1, Reihenfolge der h2, 11 FAQ per Tastatur, Hero-Button, Unterlagen, 5 Downloads mit 200/Content-Type/Kopfzeilen), Tests für K1 (hyphens, «urbown» in Titeln), K5 und K10; Überlauf-Test jetzt 320/360/640/768/1280 px; Tastatur-Durchgang auch auf `/staedte`; Lighthouse mit FCP/LCP/TBT/CLS; Abnahme-Bildschirmfotos 7 × 3 + `icons.png`.

### 2. Lighthouse (mobil, `next start`, `SITE_INDEXABLE=true`) und axe

| Seite | Performance | Accessibility | Best Practices | SEO | FCP | LCP | TBT | CLS |
|---|---|---|---|---|---|---|---|---|
| / | 99 | 100 | 100 | 100 | 1,1 s | 1,1 s | 95 ms | 0,00 |
| /eigentuemer | 98 | 100 | 100 | 100 | 0,9 s | 0,9 s | 175 ms | 0,00 |
| /staedte | 99 | 100 | 100 | 100 | 1,1 s | 1,1 s | 94 ms | 0,00 |
| /funktionen | 99 | 100 | 100 | 100 | 1,1 s | 1,1 s | 129 ms | 0,00 |
| /preise | 94 | 100 | 100 | 100 | 0,9 s | 0,9 s | 288 ms | 0,00 |
| /netzwerke | 97 | 100 | 100 | 100 | 0,9 s | 0,9 s | 208 ms | 0,00 |
| /kontakt | 99 | 100 | 96 | 100 | 0,9 s | 0,9 s | 108 ms | 0,00 |

Lokal gemessen (Lighthouse-Drosselung «mobil»); Performance schwankt je Lauf um einige Punkte. FCP und LCP liegen überall unter 1,5 s (Master-Vorgabe). Best Practices 96 auf `/kontakt` wie in Block 1: Meldung aus dem Turnstile-Iframe von Cloudflare.
**axe:** 0 Verstösse (WCAG 2.2 AA) auf allen 11 Routen, `/_styleguide` und dem App-Platzhalter. **Tests:** 41 Playwright-Tests grün (Block 1: 31).

### 3. Korrekturliste K1–K11

| # | Status | Umsetzung |
|---|---|---|
| K1 | ✅ erledigt | `hyphens-auto` entfernt, Basis `h1–h3 { hyphens: manual }`; `<Brand>` über `typo()` in allen Landing-Texten (Lead, Titel, Kacheln, FAQ, Listen, Fusszeile, Impressum); weicher Trennstrich nur in «weiter&shy;machen.» (`/preise`). Test: h1/h2 auf allen Routen nicht `auto`, «urbown» in Titeln `nowrap`; Überlauf 320/360/640/768/1280 px grün. |
| K2 | ✅ erledigt | `--text-display-1-form`; Kontakt-h1 bei 1280 px: 4 Zeilen. |
| K3 | ✅ erledigt | Prototyp-Hinweis unter der Karte im Skript ausgeblendet. |
| K4 | ✅ erledigt | Textknoten vor jeder Aufnahme korrigiert («ß» → «ss», «11.5 m» → «11,5 m», «4.2 m» → «4,2 m»; Daten TT.MM.JJJJ unberührt). Das Skript bricht ab, falls danach noch «ß» oder ein Dezimalpunkt mit Einheit im Seitentext steht. Alle 5 Bilder neu erzeugt: **im Text kein «ß» und kein Dezimalpunkt mehr.** Ausnahme: Strassennamen *in den OpenStreetMap-Kacheln* von `karte.png` (z. B. «Kunststraße») sind Teil des Kartenbilds und per DOM nicht änderbar (Frage 3). |
| K5 | ✅ erledigt | `<noscript>`-Hinweis (Text 4.13, Baustein `Note`) über dem Formular; ohne JS (kein Token und kein Feld `js`, das nur das hydrierte Formular sendet) antwortet der Server mit demselben Hinweis. Mit JS und fehlgeschlagener Prüfung bleibt die Turnstile-Meldung. Turnstile bleibt `interaction-only`. |
| K6 | ✅ erledigt | `<Nowrap>` für «6-stelligen», «2-Faktor» u. ä. über `typo()`. |
| K7 | ✅ erledigt | `RuleGrid fillLast`; auf `/funktionen` spannt Kachel 13 über drei Spalten, Linien geschlossen. |
| K8 | ✅ erledigt | Styleguide-Abschnitt «Icon-Tafel» (24 + 48 px, Namen, Badge «neu» für die 9 neu gezeichneten); `npm run abnahme` speichert `tests/output/abnahme/icons.png`. |
| K9 | ✅ erledigt | Letzter Commit und FCP/LCP/TBT/CLS im Bericht. |
| K10 | ✅ erledigt | `aria-current="page"` war bereits seit Block 1 gesetzt (auch für `?anliegen=` und `/kontakt/[anliegen]`, im ausgelieferten HTML geprüft); jetzt durch einen Test abgesichert. |
| K11 | – entfällt | `docs/vorlagen/drivers-one-CLAUDE.md` liegt nicht vor. |

### 4. Abweichungen von UB04/UB02 und neue Bausteine
- **«PDF ansehen» ohne `download`-Attribut** (UB04 6.2 verlangt es für alle Links): Mit dem Attribut würde der Browser die Datei speichern statt sie anzuzeigen – das widerspricht der Beschriftung und `Content-Disposition: inline`. Die Links «… herunterladen» und der Hero-Button tragen `download`. → Frage 1.
- **Datenschutz & Sicherheit ohne Split:** Titel oben, Raster g3 über die volle Breite (wie «Nutzen»). Drei Spalten in der rechten Split-Spalte wären bei 1280 px nur rund 225 px breit. → Frage 2.
- **Mono-Zeile der Download-Kachel direkt unter dem Titel** (UB04 4.9) statt unter dem Text (Reihenfolge in 6.2). Bei Kacheln mit zwei Dateien zeigt sie die erste Datei (Word); Typ und Grösse jeder Datei stehen im zugänglichen Namen des jeweiligen Buttons.
- **Förderlisten** mit demselben quadratischen Aufzählungszeichen wie die Aufgabenteilung (`SquareList`).
- **Aufgabenteilung:** Spaltentitel als h3 im Label-Aussehen (Navigation mit Screenreader; Aussehen wie Label).
- **«z. B.», «u. a.», «d. h.»** werden mit geschütztem Leerzeichen zusammengehalten (Text unverändert).
- Neue Tokens und Bausteine: siehe [`design-ergaenzungen.md`](design-ergaenzungen.md), Einträge «Block 2».

### 5. Offene Fragen an Marc
1. **«PDF ansehen»:** im Browser öffnen (so umgesetzt) oder wie in UB04 6.2 ebenfalls herunterladen?
2. **Datenschutz & Sicherheit:** volle Breite mit drei Spalten (so umgesetzt) statt Split mit Titelspalte – in Ordnung?
3. **Karte im Einblick:** Die Strassennamen in den OSM-Kacheln zeigen «ß» (deutsche Kartendaten). Bis zu den Demo-Bildern (UB24) so lassen, oder Ausschnitt/Zoom ändern?
4. **Referenz Mannheim (UB04 7, Punkt 2):** Der Lead «… zu Leerständen, Immobilien, Baustellen und gemeinsamen Aktionen …» ist wörtlich eingebaut – bitte bestätigen, sonst streiche ich ihn.

### 6. Lokal prüfen
```sh
cd C:\dev\urbown
npm run build                                   # erzeugt auch downloads.meta.json
npm run dev                                     # http://localhost:3100
```
- http://localhost:3100/staedte – neue Seite; Hero-Button «Infopaket herunterladen» und die 5 Links unter «Unterlagen» öffnen
- http://localhost:3100/kontakt mit ausgeschaltetem JavaScript: Hinweis über dem Formular, nach «Anfrage senden» derselbe Hinweis
- http://localhost:3100/_styleguide#icon-tafel (mit `ENABLE_STYLEGUIDE=true`) und `tests/output/abnahme/icons.png`
- `tests/output/abnahme/` – 21 Seitenbilder + `icons.png` (nicht eingecheckt); `tests/output/lighthouse/ergebnis.md`
- `web/src/assets/screens/` – 5 neue Einblick-Bilder (eingecheckt)

## Bericht Block 1

*(Abgenommen mit Korrekturen in UB04 am 26.11.2026; Antworten auf die Fragen in `UB04-kommunen.md` 1.5.)*

### 1. Was gebaut ist
- **A:** Repository nach UB01 6.4 mit `CLAUDE.md` (Anhang A), README, Gitleaks als Pre-Commit-Hook (über Docker, Test mit Fake-Schlüssel: blockiert) und GitHub Action, Dependabot (npm web/tests, Actions, Docker; wöchentlich, Minor/Patch gruppiert), CI (install, lint, typecheck, build, Playwright + axe mit Mailpit-Dienst).
- **B:** `docker/compose.yml` (Projekt `urbown`) nach offiziellem Supabase-Self-Hosting, Versionen gepinnt: PostgreSQL 17.6, GoTrue, PostgREST, Kong 3.9, Storage, imgproxy, meta, Studio, Functions, Mailpit, Web-Container (Profil `prod`). Ports 8100/5433/3101/8125/1125/3102, alle frei, nur 127.0.0.1. Erweiterungen `pg_cron`, `pg_net`, `pg_trgm`, `unaccent` über `supabase/migrations/0001_extensions.sql`. Skripte: `gen-local-env.sh`, `migrate-local.sh`, `reset-local.sh`.
- **C:** Next.js 16.4.6, React 19, Tailwind 4, TypeScript strikt, `output: standalone`; `proxy.ts` (App-Host → Platzhalter, `/app-intern` sonst 404, `/_styleguide` nur mit `ENABLE_STYLEGUIDE`, `X-Robots-Tag` ohne `SITE_INDEXABLE`), Sicherheits-Kopfzeilen, `.env.example`, Turnstile-Testschlüssel ausserhalb production, Startabbruch in production ohne Schlüssel.
- **D:** `fonts.ts`/`globals.css` nach UB02 4 (Ergänzungen getrennt am Ende), `<Logo>` inline, 48 Icons, Favicons/PWA-Icons/OG-Bild per `make-icons.mjs`, `manifest.ts`, alle 31 Grundbausteine in `components/ui`, Seite `/_styleguide`.
- **E:** Alle Seiten aus UB03 3 statisch (Start, Eigentümer, Städte & Ämter, Funktionen, Preise, Netzwerke & Login, Kontakt, Impressum, Datenschutz, AGB, 404), Texte wörtlich, 5 Fotos in Graustufen, Bereich «Einblick» mit Bildschirmfotos aus dem Prototyp, Kontaktformular (Server Action, zod, Honigtopf, Turnstile, Rate-Limit 5/h, Mailpit/Resend, Vorauswahl `?anliegen=`, auch ohne JavaScript), Metadaten, Canonical, Open Graph, `robots.ts`, `sitemap.ts`, JSON-LD. JavaScript nur Menü, Adress-Kasten, Kontaktformular (+ Turnstile auf `/kontakt`).
- **F:** Playwright in `tests/` (31 Tests: alle Routen mit axe WCAG 2.2 AA, Menü per Tastatur, Adress-Kasten, Kontaktformular inkl. Mailpit und ohne JS, Styleguide 404/200, `app.localhost`, noindex, Kopfzeilen, Sitemap, Überlaufen 320/360/640 px, Tastatur-Durchgang), Lighthouse-Skript, Abnahme-Bildschirmfotos.

### 2. Lighthouse (mobil, `next start`, `SITE_INDEXABLE=true`) und axe

| Seite | Performance | Accessibility | Best Practices | SEO |
|---|---|---|---|---|
| / | 94 | 100 | 100 | 100 |
| /eigentuemer | 99 | 100 | 100 | 100 |
| /staedte | 99 | 100 | 100 | 100 |
| /funktionen | 99 | 100 | 100 | 100 |
| /preise | 98 | 100 | 100 | 100 |
| /netzwerke | 98 | 100 | 100 | 100 |
| /kontakt | 98 | 100 | 96 | 100 |

Lokal gemessen, Performance schwankt je Lauf um einige Punkte. Best Practices 96 auf `/kontakt`: Meldung im Chrome-«Issues»-Panel aus dem Turnstile-Iframe von Cloudflare (nicht in unserem Code).
**axe:** 0 Verstösse (WCAG 2.2 AA) auf allen 11 Routen, `/_styleguide` und dem App-Platzhalter.

### 3. Abweichungen von UB02/UB03
- Archivo 900 als eigene Instanz nur im Landing-Layout (Entscheid 6); `archivo` lädt 500/700/800.
- Neue Tokens/Utilities und Bausteine: siehe [`design-ergaenzungen.md`](design-ergaenzungen.md) (Schriftgrössen Schritte/Referenz/Adresse/FAQ, `font-display-black`, `animate-sheet-in`, `ButtonLink`, `StatGrid` u. a.; 9 Icons neu gezeichnet).
- Überschriften-Abstand: `tracking-tight` (−0,025 em) statt −0,02 em auf der Landingpage (keine Sonderwerte).
- `/funktionen` und `/preise`: unsichtbare h2 («Alle Funktionen», «Pilot und Angebot»), damit die Überschriften nicht von h1 auf h3 springen. Hero-Kasten «Nur auf Einladung» als h2 im h3-Aussehen.
- Silbentrennung (`hyphens-auto`) bei h1/h2: bei 320 px passte «weitermachen.» sonst nicht.
- Fusszeilen-Links mit 44-px-Trefferfläche, dadurch etwas höher als im Prototyp.
- Vorauswahl `?anliegen=` ohne JavaScript: `proxy.ts` schreibt intern auf `/kontakt/[anliegen]` um (5 statisch vorgerenderte Varianten, Canonical `/kontakt`).
- Bildschirmfotos «Einblick»: Prototyp-Leiste ausgeblendet, Viewport-Meta ergänzt (fehlt im Prototyp), Kacheln und Kartenquelle in Graustufen.

### 4. Offene Fragen an Marc
1. **Turnstile ohne JavaScript:** Das Formular prüft und zeigt Fehler auch ohne JS, der Versand braucht aber das Turnstile-Token (nur mit JS möglich). Ohne JS erscheint «Die Sicherheitsprüfung hat nicht geklappt …». So lassen?
2. **Turnstile sichtbar oder unsichtbar:** umgesetzt als «interaction-only» (erscheint nur, wenn Cloudflare eine Prüfung verlangt). Passt das?
3. **Neu gezeichnete Icons** (`download`, `edit`, `trash`, `filter`, `location`, `calendar-plus`, `lock`, `external`, `crosshair`): bitte im Styleguide ansehen und freigeben.
4. **Beispieldaten im Prototyp** enthalten «ß» («Gastronomiefläche mit Außenbereich») und «11.5 m» statt «11,5 m»; sie erscheinen in den Einblick-Bildschirmfotos. Bis UB24 so lassen oder Prototyp-Daten im Skript ersetzen?
5. **OG-Bild** (`web/public/og-image.png`): Gestaltung so in Ordnung?
6. **Absender `MAIL_FROM`:** vorläufig «urbown <no-reply@urbown.com>» (endgültig UB07).
7. **drivers.one-`CLAUDE.md`:** lag nicht unter `docs/vorlagen/` – Abgleich nicht gemacht. Bei Bedarf ablegen.

### 5. Lokal prüfen
```sh
cd C:\dev\urbown
docker compose -f docker/compose.yml up -d     # Stack (docker/.env ist erzeugt)
cd web && npm run dev                          # http://localhost:3100
```
- http://localhost:3100 – Landingpage · http://app.localhost:3100 – Platzhalter App
- http://localhost:3100/_styleguide – Styleguide (lokal mit `ENABLE_STYLEGUIDE=true` in `web/.env.local`, `next dev` ohne diese Variable zeigt 404)
- http://localhost:8125 – Mailpit (Kontaktformular mit `MAIL_TRANSPORT=smtp` und `SMTP_URL=smtp://localhost:1125`)
- http://localhost:3101 – Supabase Studio · http://localhost:3102 – Web-Container `prod` (`docker compose -f docker/compose.yml --profile prod up -d --build web`)
- Tests: `npm run build` und danach `npm run test:e2e`, `npm run lighthouse`, `npm run abnahme`

Hinweis: Auf dem PC läuft Node 26 (`.nvmrc` und CI: 24 LTS); Build und Tests laufen mit beiden.

### 6. Abnahme-Bildschirmfotos
`tests/output/abnahme/` (nicht eingecheckt): 7 Seiten × 360/768/1280 px = 21 Dateien, z. B. `start-360.png`. Für UB04 genügen 360 und 1280 px. Lighthouse-Tabelle und JSON: `tests/output/lighthouse/`.

## Lokal starten

Siehe [`README.md`](../README.md), Abschnitte «Einmalig einrichten» und «Lokal starten».

## Befehle

Siehe [`README.md`](../README.md), Abschnitt «Befehle».

## Ordner

Siehe [`README.md`](../README.md), Abschnitt «Ordner».

## Entscheide

Technische Kleinentscheide von Claude Code (Produktentscheide trifft Marc).

| # | Datum | Entscheid | Grund |
|---|---|---|---|
| 1 | 20.11.2026 | Gitleaks läuft im Hook über Docker (`ghcr.io/gitleaks/gitleaks:v8.30.1`), wenn keine lokale `gitleaks`-Binärdatei da ist. | Keine Installation auf dem PC nötig, Docker läuft ohnehin. |
| 2 | 20.11.2026 | GitHub Action ruft Gitleaks als Container auf statt `gitleaks/gitleaks-action`. | Die Action verlangt für Organisations-Repositories einen Lizenzschlüssel (wäre ein neues Secret, HALT-Regel). |
| 3 | 20.11.2026 | Docker: Kong aus dem offiziellen Override (`docker-compose.kong.yml`) statt des neuen Standard-Gateways Envoy; Supavisor, Realtime, Analytics/Vector aus. Postgres direkt auf Host-Port 5433. Alle Ports nur auf 127.0.0.1. Daten in benannten Volumes (`urbown_db-data` …) statt Bind-Mounts. | Auftrag nennt Kong; Supavisor braucht lokal niemand; benannte Volumes vermeiden Rechteprobleme unter Windows. |
| 4 | 20.11.2026 | GoTrue lokal: `DISABLE_SIGNUP=true`, OTP 6 Stellen / 900 s, Sitzung max. 720 h, Mails an Mailpit. | Vorgaben UB01 2.4 und Master 2 schon im Stack. |
| 5 | 20.11.2026 | Ein Root-Layout (`app/layout.tsx`, `body.site`) statt mehrerer Root-Layouts. App-Platzhalter und `/_styleguide` setzen `bg-paper` selbst. | Mehrere Root-Layouts bräuchten für die 404-Seite das experimentelle `global-not-found`. Ab UB05 neu beurteilen. |
| 6 | 20.11.2026 | Archivo 900 als eigene Instanz `archivoBlack` nur im Landing-Layout, Utility `font-display-black`; `archivo` lädt 500/700/800. | UB02 4.1 lädt 900 global, UB02 11 und Auftrag D1 nur im Landing-Layout – der Auftrag hat Vorrang. |
| 7 | 20.11.2026 | `cacheComponents` und `partialPrefetching` (Standard von create-next-app 16.4) bleiben an. | Next-16-Standard, alle Seiten bleiben statisch. |
| 8 | 20.11.2026 | CSP mit `script-src 'unsafe-inline'`. | Statisch vorgerenderte Seiten können keine Nonces tragen. |
| 9 | 20.11.2026 | `TURNSTILE_ALLOW_TEST_KEYS=true` erlaubt die öffentlichen Testschlüssel auch mit `next start` (production) – nur lokal, CI und Web-Container `prod`. Auf Servern nie setzen. | Startabbruch ohne Schlüssel in production (Auftrag C4), lokale Prüfung trotzdem möglich. |
| 10 | 20.11.2026 | SMTP-Versand (Mailpit) über `nodemailer`. | Resend-SDK kann kein SMTP; Mailpit lokal verlangt SMTP. |
| 11 | 20.11.2026 | `typecheck` = `next typegen && tsc --noEmit`. | Routentypen (`LayoutProps` usw.) existieren sonst vor dem ersten Build nicht. |
| 12 | 20.11.2026 | OG-Bild: Schriften aus `@fontsource` (devDependency), WOFF wird im Skript temporär in TTF umgewandelt. | sharp/Pango liest kein WOFF; keine Fremdschriften zur Laufzeit. |
| 13 | 20.11.2026 | Tests als eigenes npm-Paket in `tests/`, Stamm-`package.json` leitet `test:e2e`, `lighthouse`, `screenshots` weiter. | `web/` bleibt schlank (Docker-Build). |
| 14 | 26.11.2026 | `typo()` wird in den Bausteinen angewendet (Lead, H2, H3, Hero-h1, FeatureTile, Faq, Steps, PriceBlock, RefStats, GlanceList, SquareList, Fusszeile) statt jede Zeichenkette in den Inhaltsdaten umzuschreiben. | Inhaltsdaten bleiben reiner Text (wörtlich aus UB03/UB04); neue Texte werden automatisch richtig gesetzt. |
| 15 | 26.11.2026 | K5: Das hydrierte Formular sendet ein verstecktes Feld `js=1`. Fehlen Token und `js`, antwortet der Server mit dem Hinweis «Bitte JavaScript aktivieren» (vor dem Rate-Limit). | Unterscheidet «ohne JavaScript» sicher von «Turnstile fehlgeschlagen». |
| 16 | 26.11.2026 | Test «ohne JS» prüft das `<noscript>`-Markup (vor dem Formular) statt der Sichtbarkeit. | Playwright schaltet nur die Skriptausführung ab; Chromium rendert `<noscript>` dann nicht. |
| 17 | 26.11.2026 | Testserver Port 3100 mit `ENABLE_STYLEGUIDE=false`. | Eine lokale `web/.env.local` mit `ENABLE_STYLEGUIDE=true` liess den 404-Test scheitern. |
| 18 | 26.11.2026 | Download-Metadaten: `prebuild`-Skript **und** eingecheckte `downloads.meta.json`. KB = 1024 Byte, aufgerundet wie im Datei-Explorer («206 KB», «17 KB»); Dezimalkomma über `de-DE` (`de-CH` liefert einen Punkt), auch in der Lighthouse-Tabelle. | Build ist immer aktuell; `dev` und `typecheck` funktionieren ohne Build. |
| 19 | 26.11.2026 | `pdf-lib` 1.17.1 als devDependency (Seitenzahl). | Kleine, reine JS-Bibliothek; im Docker-Build vorhanden (`npm ci` mit devDependencies). |
| 20 | 26.11.2026 | Download-Links als `DownloadLink` (normales `<a>`), nicht `next/link`. | Kein Prefetch und kein Client-Routing auf Dateien. |
| 21 | 26.11.2026 | Kopfzeilen `/downloads/*` in `next.config` (Content-Disposition, Cache-Control, noindex der Vorlagen); noindex des Infopakets setzt `proxy.ts` zur Laufzeit, solange `SITE_INDEXABLE` nicht `true` ist. | `headers()` wird beim Build ausgewertet, `SITE_INDEXABLE` gilt zur Laufzeit. Geprüft: mit `SITE_INDEXABLE=true` hat das Infopaket kein noindex, die Vorlagen schon. |
| 22 | 26.11.2026 | Icon-Tafel als Abschnitt im Styleguide, Bild über das Playwright-Projekt `abnahme` (Port 3103). | Eine Quelle für Styleguide und Abnahme-Bild, kein eigenes Render-Skript. |
| 23 | 26.11.2026 | Grundlagen von Marc (Master 8.4, UB04-Dateien, Downloads inkl. `infopaket-quelle/`) unverändert eingecheckt (Commit `d02cddd`). | Die Quelle des Infopakets soll im Repository liegen (Master, UB04 C5). |
| 24 | 02.12.2026 | Vorlagen drivers.one per HTTPS-Klon (Freigabe Marc), Server-/Tailnet-/Client-IPs im Runbook durch Platzhalter ersetzt. | SSH-Klon scheiterte (Host-Schlüssel); keine Server-IPs im Repository. |
| 25 | 02.12.2026 | `migrate-local.sh` führt `private.schema_migrations`, jede Datei in einer Transaktion. | Mehrfach lauffähig; leere DB geprüft (Reset + 11 bzw. 13 Migrationen). |
| 26 | 02.12.2026 | Schutz-Trigger laufen als aufrufende Rolle (`private.is_privileged()` = nicht anon/authenticated), Nachschlagen über kleine `security definer`-Hilfen; Policies rufen nur `security definer`-Funktionen in `private` (keine gegenseitige RLS-Rekursion). | Service-Rolle, Migrationen und RPCs sind ausgenommen, API-Rollen nie. |
| 27 | 02.12.2026 | Weiches Löschen über `public.soft_delete_content(tabelle, id)` (Tabellen aus `private.content_tables`). | PostgreSQL prüft beim UPDATE auch die neue Zeile gegen die Lese-Policy; gelöschte Inhalte sind unlesbar. |
| 28 | 02.12.2026 | `TRUNCATE`, `REFERENCES`, `TRIGGER` für anon/authenticated entzogen (0011). | Supabase-Standardrechte enthalten TRUNCATE (umgeht RLS). |
| 29 | 02.12.2026 | Zugang und Weiterleitung der App entscheidet `proxy.ts` vor dem Rendern (Sitzung auffrischen, `my_networks`); Seiten lesen über RLS. | `cacheComponents`: Seiten mit Sitzung streamen in `Suspense`, dort gäbe es keine echten 302/404. |
| 30 | 02.12.2026 | «Kein Zugang»: `proxy.ts` → `/app-intern/kein-zugang` (`notFound()`), Inhalt in `app-intern/not-found.tsx`; Status 404, Inhalt nur mit JavaScript (Abweichung, von Marc angenommen). | Eine host-abhängige Root-404 hätte alle Landing-Seiten dynamisch gemacht und das Kontaktformular ohne JavaScript gebrochen. |
| 31 | 02.12.2026 | Die Web-App spricht nur serverseitig mit Supabase (`SUPABASE_URL`, `SUPABASE_ANON_KEY`); Logos lädt der Browser aus dem öffentlichen Speicher (`SUPABASE_PUBLIC_URL`, in `img-src` der CSP). Lokal setzt `docker/scripts/link-web-env.sh` die Werte ohne Anzeige. | Kein Supabase-Client im Browser, kein Schlüssel im JavaScript. |
| 32 | 02.12.2026 | Testkonten nur über `seed-local.sh` (bricht auf Servern ab); Passwörter zufällig in `docker/scripts/TEST-ACCOUNTS.md` und `tests/.test-accounts.json` (beide gitignoriert). | Playwright braucht die Passwörter, ohne dass sie angezeigt werden. |
| 33 | 02.12.2026 | Edge Functions `create-network`/`clone-network` ohne Fremdpakete (nur `fetch` gegen Kong); Datenbank-Arbeit je Vorgang in EINER Funktion (`admin_create_network`, `admin_clone_network`), ein neu angelegtes Konto wird bei Fehler wieder gelöscht. | Eine Transaktion; Konto-Anlage über GoTrue liegt ausserhalb der DB. |
| 34 | 02.12.2026 | Neues Admin-Konto: GoTrue legt intern einen zufälligen Passwort-Hash an; Anmeldung per Passwort ist nicht möglich (Test: leer und geraten → 400). | Entspricht «ohne Passwort»; erster Login über Code (UB06). |
| 35 | 03.12.2026 | Bestätigungsdialoge setzen den Startfokus über `data-autofocus` nach `showModal()`. | Reacts `autoFocus` greift vor `showModal()`, das den Fokus auf «Schliessen» setzt (UB02 8.11 verlangt «Abbrechen»). |
| 36 | 03.12.2026 | Server Actions bis 6 MB (`experimental.serverActions.bodySizeLimit`). | Titelbild bis 5 MB (UB05 2.10). |
| 37 | 03.12.2026 | Produktion Block 3: eigene `docker/compose.prod.yml` nur mit dem Web-Container (Projekt `urbown`), öffentliche Werte als Build-Argumente aus `web/.env.production`, Server-Werte nur zur Laufzeit (`env_file`). | Supabase-Stack kommt erst mit UB06; keine Geheimnisse im Image. |
| 38 | 03.12.2026 | Rate-Limit Kontaktformular nur über `X-Real-IP` (setzt Caddy aus `client_ip`); `X-Forwarded-For` wird ignoriert. | Ein Browser kann `X-Forwarded-For` selbst setzen (Test: 6 Versuche mit wechselndem Wert → 6. abgewiesen). |
| 39 | 04.12.2026 | Server-Schritte S1/S2 als wiederholbare Skripte `docker/scripts/server-s1.sh` und `server-s2.sh`, per `tailscale ssh … "sudo sh -s" <` übergeben (keine interaktive Sitzung). S1 formatiert das Volume nur, wenn genau eine Zusatzplatte von 9–11 GiB ohne Dateisystem da ist. | Kein Datenverlust bei Wiederholung oder falscher Platte; Befehle vorher lesbar im Repository. |
| 40 | 04.12.2026 | Caddyfile-Symlink erst in S6 statt S2. | In S2 liegt der Code noch nicht auf dem Server; ein Symlink ins Leere verhindert den Start von Caddy. |
| 41 | 04.12.2026 | HSTS in Caddy (`staging.urbown.com`): `max-age=31536000`, ohne `includeSubDomains` und ohne `preload`. Caddy setzt `X-Robots-Tag` und HSTS sofort (gilt auch für die 401) und entfernt die `X-Robots-Tag` von Next.js mit `header_down`. | UB03 verlangt HSTS über Caddy. `includeSubDomains` würde `mannheim.urbown.com` (Hostpoint) und künftige Subdomains binden; `preload` ist praktisch nicht rückgängig zu machen. Verzögerte Kopfzeilen (`>`) fehlen bei der 401 von `basic_auth` (lokal geprüft). |

## Offene Fragen an Marc

Keine offenen Produktfragen (Antworten vom 03.12.2026 oben eingearbeitet).

## Nächster Schritt

Teil G (Tests, Lighthouse Landing/App, Abnahme-Screenshots, Bericht nach «Abschluss»). Von Marc: gespeicherte Tailscale-Policy (mit urbown-Tests und SSH «check») zum Ablegen. In UB06: `sg-check.sh` gegen die echte Security Group nachholen (Runbook B3, Entscheid Marc 04.12.2026).
