# UB05 – Abnahme Block 2 · Netzwerke in einer App · Infrastruktur und Staging

Stand: 29.11.2026 · Projekt «urbown.com 2.0» · Ergebnis UB05
Grundlage: Master-Datei Version 8.4, `claude/UB01-architektur.md` (2.3, 4.1, 6), `claude/UB02-design.md` (7.1, 8.13), `claude/UB04-kommunen.md` (1.4, 4, 6), `claude/UB04-claude-code-block2.md`, Bericht von Claude Code zu Block 2 (`docs/claude-code-uebergabe.md`, 26.11.2026, letzter Code-Commit `02c10cd`), `docs/design-ergaenzungen.md`, 14 Abnahme-Bildschirmfotos (7 Seiten × 360/1280 px), `icons.png`, Cloudflare-Export der Zone urbown.com vom 29.11.2026, CX19-Runbook und `CLAUDE.md` von drivers.one.
Zielgruppe: **Marc** (Abschnitte 3–5: Anleitung neue Stadt, Exoscale, Cloudflare, Resend, Staging) und **Claude Code** (Umsetzung Block 3, Auftrag `claude/UB05-claude-code-block3.md`).

**Kernentscheide UB05**
1. **Block 2 ist abgenommen mit kleinen Korrekturen** (K12–K17, kommen in Block 3). Die 9 neu gezeichneten Icons sind **endgültig freigegeben**.
2. **Netzwerke sind Mandanten in einer Datenbank.** Rechte nur über RLS mit wenigen Hilfsfunktionen. Geschützte Spalten werden von Anfang an per Trigger gesichert (Lehre aus drivers.one, Migration 0094).
3. **Kurzadressen per Cloudflare-Weiterleitung**, zusätzlich als Rückfall in `proxy.ts`. Bis zum Go-Live mit einer Testadresse `kurztest.urbown.com` geprüft; der Altbestand (WordPress, Mail, Wildcard) bleibt unverändert.
4. **Die Netzwerk-App kommt erst nach UB06 auf den Server** (dann mit Pflicht-2FA für den Superadmin). Block 3 baut sie lokal. Auf den Server kommt in Block 3 nur die Landingpage, unter `staging.urbown.com` hinter Basic-Auth.
5. **Eigener Server `urbown-prod`** (Exoscale Zürich, Medium) nach dem Muster von drivers.one; jede Kosten- und DNS-Änderung nur nach Marcs ausdrücklicher Freigabe (HALT).

---

## 1. Abnahme Block 2

### 1.1 Ergebnis
**Abgenommen mit Korrekturen (29.11.2026).** Teile A–E sind umgesetzt. K1–K10 erledigt, K11 war übersprungen (Vorlage fehlte). `/staedte` folgt UB04 Abschnitt 4 in der vorgegebenen Reihenfolge, die Downloads sind mit Metadaten und Kopfzeilen eingebaut. Die neuen Befunde sind klein und kommen in Block 3 (1.6).

**Eigene Prüfung im Browser (Marc):** In der Startnachricht nicht eingetragen (Platzhalter). Behandelt als «keine eigenen Befunde». Fällt dir noch etwas auf, ergänze es vor dem Start von Block 3 in Abschnitt 1.6.

### 1.2 Geprüft
| Prüfpunkt | Ergebnis |
|---|---|
| Lighthouse mobil (7 Seiten) | Performance 94–99, Accessibility 100, Best Practices 100 (Kontakt 96, Turnstile-Iframe, wie Block 1), SEO 100. Ziel ≥ 90 / ≥ 95 / ≥ 90 / ≥ 90 überall erreicht ✓ |
| Ladezeit (Master «< 1,5 s mobil») | FCP und LCP 0,9–1,1 s auf allen Seiten ✓; TBT 94–288 ms (höchster Wert `/preise`), CLS 0,00 ✓. Lokal gemessen; echte Werte über das Netz folgen auf Staging (Abschnitt 5, S7) |
| axe WCAG 2.2 AA | 0 Verstösse auf 11 Routen, Styleguide, App-Platzhalter ✓ |
| Tests | 41 Playwright-Tests grün (vorher 31), neu u. a. `staedte.spec.ts`, Überlauf 320/360/640/768/1280 px ✓ |
| K1 Silbentrennung | Kein getrennter Titel mehr auf den 14 Bildschirmfotos; «gemeinsam» (Start 360), «Innenstadt» (Start/Städte 1280), «weitermachen.» (Preise) ganz ✓ |
| K2 Kontakt-h1 | 1280 px: 4 Zeilen ✓ |
| K3/K4 Einblick-Bilder | Prototyp-Hinweis unter der Karte weg ✓; kein «ß», Dezimalkomma ✓ (Strassennamen in den OSM-Kacheln ausgenommen, siehe 1.4) |
| K7 Funktionen-Raster | «Mein Portfolio» spannt über drei Spalten, Linien geschlossen ✓ |
| `/staedte` | Hero mit «Auf einen Blick» (6 Zeilen), Bildband, Nutzen g3, Ablauf mit Aufgabenteilung, Referenz mit Lead und «Stand November 2026», Kosten mit Hinweis «Budget», Förderung g2 mit Tags, Datenschutz g3 volle Breite, Unterlagen mit 3 Download-Kacheln und Mono-Zeile, 11 FAQ, Abschlussband ✓ |
| Downloads | 5 Dateien, Test prüft 200, `Content-Type`, `Content-Disposition`, `noindex` der Vorlagen ✓; CSP unverändert ✓; nicht in der Sitemap ✓ |
| Design-Ergänzungen | Block 1 als angenommen markiert, Block 2 sauber nachgetragen ✓ |

### 1.3 Abweichungen und technische Entscheide (Bericht Abschnitt 4, Übergabe 14–23) – Entscheid
| Abweichung / Entscheid | Entscheid UB05 |
|---|---|
| «PDF ansehen» ohne `download`-Attribut | ✓ (Marc, 26.11.): öffnet im Browser |
| «Datenschutz & Sicherheit» volle Breite mit 3 Spalten | ✓ (Marc, 26.11.) |
| Mono-Zeile direkt unter dem Titel; bei zwei Dateien zeigt sie die erste (Word) | ✓ angenommen; Typ und Grösse jeder Datei stehen im zugänglichen Namen |
| Förderlisten mit `SquareList` | ✓ |
| Aufgabenteilung: Spaltentitel als h3 im Label-Aussehen | ✓ |
| «z. B.», «u. a.», «d. h.» mit geschütztem Leerzeichen | ✓ |
| Entscheide 14–23 (`typo()` in Bausteinen, `js=1` für K5, `<noscript>`-Test, Port 3100 ohne Styleguide, Download-Metadaten mit `prebuild` + eingecheckter JSON, `pdf-lib`, `DownloadLink`, Kopfzeilen + `proxy.ts` für noindex, Icon-Tafel im Styleguide, Grundlagen eingecheckt) | ✓ alle angenommen |

### 1.4 Antworten auf die Fragen von Claude Code (Marc, 26.11.2026)
| Frage | Antwort |
|---|---|
| 1 «PDF ansehen» | im Browser öffnen (so lassen) |
| 2 Datenschutz & Sicherheit | volle Breite, 3 Spalten (so lassen) |
| 3 «ß» in den OSM-Kacheln | bleibt: echte Kartendaten, auch nach UB24. Gilt nur für das Kartenbild, nicht für unsere Texte |
| 4 Lead Referenz Mannheim | bestätigt |

### 1.5 Icon-Tafel (K8) – Abnahme
Alle 48 Icons in 24 und 48 px geprüft. Die **9 neu gezeichneten** (`download`, `edit`, `trash`, `filter`, `location`, `calendar-plus`, `lock`, `external`, `crosshair`) passen im Stil: 24er-Raster, Linie 1,7, runde Enden, keine Füllung, in 24 px gut erkennbar. **Endgültig freigegeben (29.11.2026).** Einziger Befund: `status` und `clock` sehen gleich aus (K16).

### 1.6 Korrekturliste (für Block 3)
| # | Ort | Befund (Bildschirmfoto) | Korrektur | Gewicht |
|---|---|---|---|---|
| **K12** | `/eigentuemer` 1280, Kachel «Sie behalten die Kontrolle» (und alle Texte mit «E-Mail») | Zeilenumbruch «E-» / «Mails erhalten.» | `typo()` hält «E-Mail» und «E-Mails» zusammen (`Nowrap`). Zusammensetzungen wie «E-Mail-Adresse» dürfen nur nach «E-Mail-» umbrechen. Test: auf keiner Route endet eine Textzeile mit «E-» (320–1280 px) | mittel |
| **K13** | `/netzwerke` 360 | Tabelle «Diese Städte sind dabei»: Adresse abgeschnitten («…/ihrestadt»), Spalten Kurzadresse, Status und der Button «So starten Sie» nur per seitlichem Wischen erreichbar, ohne sichtbaren Hinweis | Unter 680 px als Kartenliste (je Stadt: Name als h3, Netzwerk, Kurzadresse in Mono, Status-Badge bzw. Button), ab 680 px Tabelle wie heute. Gleiche Daten aus einer Quelle | mittel |
| **K14** | `/staedte` 1280, Hero | h1 läuft über 5 Zeilen («Ein Netzwerk / für alle, / die Ihre / Innenstadt / besitzen.»), der Lead rutscht tief | Höchstens 4 Zeilen bei 1280 px, wie K2. Zuerst Spaltenverhältnis wie `/eigentuemer` prüfen; reicht das nicht, `--text-display-1-form` verwenden. Im Bericht Zeilenzahl nennen | klein |
| **K15** | Abnahme-Bildschirmfotos `/eigentuemer` 360 | Beide Fotos nur als Unschärfe-Platzhalter, weil das Lazy-Loading bei der Aufnahme noch nicht geladen hat | Skript scrollt vor der Aufnahme durch die Seite und wartet, bis jedes `img` geladen und dekodiert ist (`complete` + `decode()`); Prüfung bricht sonst ab. Im Browser selbst laden die Bilder (bitte im Bericht bestätigen) | klein |
| **K16** | Icon-Tafel | `status` und `clock` zeigen dasselbe Symbol | Sind die Pfade gleich: `status` als Alias von `clock` führen (ein Pfad), auf der Tafel mit «= clock» kennzeichnen. Sind sie verschieden: so lassen und im Bericht sagen | klein |
| **K17** | `CLAUDE.md` | K11 übersprungen; die Vorlage liegt jetzt vor (`CLAUDE.md` von drivers.one, in diesem Chat hochgeladen) | Marc legt sie als `docs/vorlagen/drivers-one-CLAUDE.md` ab. Claude Code übernimmt die allgemeinen Regeln (Einzelnachweis statt Sammelzeile, «wartet auf Marc», HALT vor Kosten/DNS, Werte von Marc nur per Zwischenablage-Skript, keine interaktive Sitzung) und behält die urbown-Regeln; Abweichungen im Bericht | klein |

### 1.7 Design-Ergänzungen Block 2 – angenommen
Alle Einträge «Block 2» aus `docs/design-ergaenzungen.md` sind **angenommen (UB05, 29.11.2026)**: `--text-display-1-form`, `h1–h3 { hyphens: manual }`, `Brand`/`Nowrap`/`typo()`, `RuleGrid fillLast`, `DownloadCard`, `CtaBand`, `DownloadLink`, `SquareList`, `TaskSplit`, `RefStats note`, `PriceSection children`, `NoJsNote`, `Icon` 48 px, Styleguide «Icon-Tafel». Sie gelten zusammen mit UB04 Abschnitt 6 bis zum nächsten UB02-Update. Neue Bausteine aus Block 3 (App-Shell) trägt Claude Code wieder in `docs/design-ergaenzungen.md` ein (Abschnitt «Block 3»).

---

## 2. Netzwerke in einer App

Ergänzt UB01 Abschnitte 2.3 und 4.1. Bei Widerspruch gilt diese Datei.

### 2.1 Adressen und Routen
| Adresse | Inhalt | Zugriff |
|---|---|---|
| `app.urbown.com/` | Login; mit gültiger Sitzung Weiterleitung (2.3) | öffentlich |
| `app.urbown.com/auswahl` | Netzwerk-Auswahl nach dem Login (ab 2 Netzwerken) | angemeldet |
| `app.urbown.com/kein-netzwerk` | Hinweis, wenn das Konto keinem zugänglichen Netzwerk angehört | angemeldet |
| `app.urbown.com/superadmin` | Superadmin «urbown.com» (Block 3: Reiter «Netzwerke»; Rest UB08) | Superadmin |
| `app.urbown.com/[netzwerk]` | Dashboard des Netzwerks | Mitglied |
| `app.urbown.com/[netzwerk]/{flaechen, immobilien, forum, news, events, dokumente, gruppen, karte, mitglieder, nachrichten, portfolio, einladen}` | Module (Namen = Typ-Schlüssel des Prototyps) | Mitglied |
| `app.urbown.com/[netzwerk]/admin` | Admin [Stadt] (UB10) | Admin des Netzwerks, Superadmin |
| `[kürzel].urbown.com` | **nur Weiterleitung** auf `app.urbown.com/[kürzel]` | öffentlich |

**Kürzel (Slug) – Regeln**
- Nur `a–z`, `0–9` und `-`, 3–40 Zeichen, beginnt und endet mit Buchstabe oder Ziffer, kein doppelter Bindestrich. Vorschlag aus dem Stadtnamen: klein, «ä/ö/ü» → «ae/oe/ue», «ß» → «ss», Leerzeichen → «-» (z. B. «Frankfurt am Main» → `frankfurt-am-main`).
- **Gesperrte Kürzel** (Tabelle `private.reserved_slugs`, Prüfung in der Datenbank): alle Routen der obersten Ebene (`auswahl`, `kein-netzwerk`, `superadmin`, `anmelden`, `abmelden`, `auth`, `api`, `admin`, `login`, `konto`, `hilfe`, `offline`, `datenschutz`, `impressum`, `agb`, `downloads`, `static`, `assets`, `_next`), DNS-Namen (`www`, `app`, `api`, `staging`, `staging-app`, `mail`, `smtp`, `imap`, `pop`, `mx`, `send`, `bounce`, `autoconfig`, `autodiscover`, `lists`, `webmail`, `ftp`), dazu `vorlage`, `kurztest`, `test`, `null`, `undefined`.
- **Unveränderlich**, sobald das Netzwerk «aktiv» ist (Flyer und Briefe tragen die Kurzadresse). Solange «in Vorbereitung», darf der Superadmin es korrigieren.

### 2.2 Kurzadressen
**Bei Cloudflare (verbindlich ab Go-Live, Test vorher):** eine Weiterleitungsregel (Rules → Redirect Rules, «Single Redirect», dynamisch) für alle Hosts unter `urbown.com` ausser den festen Namen.
- Bedingung (eigener Ausdruck): `(http.host wildcard "*.urbown.com" and not http.host in {"app.urbown.com" "api.urbown.com" "staging.urbown.com" "www.urbown.com"})`
- Ziel (dynamisch): `wildcard_replace(http.request.full_uri, r"https://*.urbown.com/*", r"https://app.urbown.com/${1}")`
- Status **302 bis zum Go-Live** (Browser speichern 301 dauerhaft, Tests bleiben so korrigierbar), **301 ab Go-Live** (UB26). Pfad und Abfrage werden nicht übernommen: `mannheim.urbown.com/irgendwas` → `app.urbown.com/mannheim`.
- Die Regel wirkt nur auf Namen mit Proxy («orange Wolke»). Heute sind alle Einträge «DNS only» → die Regel tut nichts, bis ein Name mit Proxy existiert. Darum der Test mit `kurztest.urbown.com` (Abschnitt 4.5).
- Universal SSL deckt `urbown.com` und `*.urbown.com` (eine Ebene) ab. `www.mannheim.urbown.com` und `www.demo.urbown.com` (zwei Ebenen) deckt es nicht ab → am Go-Live entfernen oder «DNS only» lassen (UB26).
- Mehrstufige Namen (`a.b.urbown.com`) liefert die Regel als `a.b` weiter; die App kennt kein solches Kürzel und zeigt den Login (kein Fehler).

**In der App (Rückfall):** `proxy.ts` erkennt `^[a-z0-9-]+\.urbown\.com$` (und lokal `*.localhost`), schliesst die festen Namen aus und leitet mit 302 auf `app.urbown.com/[kürzel]`. Damit funktioniert die Kurzadresse auch, falls die Cloudflare-Regel fehlt, und lokal ist sie testbar (`mannheim.localhost:3100`).

**Unbekanntes Kürzel:** landet auf `app.urbown.com/[kürzel]`. Ohne Anmeldung → Login (generisch, ohne Netzwerknamen). Angemeldet → Seite «Kein Zugang» (2.3).

### 2.3 Login und automatische Weiterleitung
Der eigentliche Login (E-Mail → Passwort bzw. 6-stelliger Code, Passwort vergessen, 2FA) ist UB06. Block 3 baut einen **vorläufigen Login in zwei Schritten (E-Mail → Passwort)** nach UB02 8.17 ohne Code und ohne 2FA, damit Weiterleitung und Rechte testbar sind.

**Ziel nach erfolgreicher Anmeldung** (Server, in dieser Reihenfolge):
1. `next` (nur Pfade der App: beginnt mit `/`, nicht mit `//`, kein Schema) und die Person darf die Seite sehen → dorthin.
2. Superadmin ohne Mitgliedschaft → `/superadmin`.
3. Zugängliche Mitgliedschaften (2.5) zählen:
   - **0** → `/kein-netzwerk`: «Ihr Konto ist noch keinem Netzwerk zugeordnet. Bitte wenden Sie sich an die Administration Ihrer Stadt oder an info@urbown.com.» + «Abmelden».
   - **1** → `/[kürzel]`.
   - **2 oder mehr** → `/auswahl` (Master 2: «wählt nach dem Login»). Liste der Netzwerke als grosse klickbare Zeilen (UB02 8.17), zuletzt besuchtes zuoberst mit Vermerk «Zuletzt besucht».

**Besuch von `app.urbown.com/` mit bestehender Sitzung** (kein frischer Login): direkt ins **zuletzt besuchte** zugängliche Netzwerk (`memberships.last_visit_at`), sonst Regel 3.

**Besuch von `app.urbown.com/[kürzel]…` ohne Sitzung** → `/?next=/[kürzel]…`. Existiert das Netzwerk und ist es «aktiv», zeigt der Login dezent «Anmelden bei urbown [Name]» (Netzwerknamen sind öffentlich, siehe Landing «Diese Städte sind dabei»). Mitgliedschaften verrät der Login nie.

**Angemeldet, aber kein Zugang** (Kürzel unbekannt, gesperrt, in Vorbereitung ohne Admin-Rolle, nicht Mitglied): **dieselbe** Seite mit Status 404: «Dieses Netzwerk gibt es nicht, oder Sie sind dort nicht Mitglied.» + Links «Zu meinem Netzwerk» und «Abmelden». Keine Unterscheidung der Fälle.

**Abmelden:** POST, Sitzung beenden, zurück auf `app.urbown.com/`.

### 2.4 Netzwerk-Wechsel
- **Desktop (Sidebar, UB02 8.13):** unter dem Logo der Netzwerkname in Mono. Ab 2 Netzwerken ist er ein Button mit `chevron-down`, der eine Liste der Netzwerke als **Links** aufklappt (aktives mit `aria-current="page"` und `check`). **Anpassung zu UB02 8.13:** kein `select`, das beim Ändern sofort navigiert (WCAG 3.2.2 «Bei Eingabe»).
- **Handy (Kopfzeile):** Netzwerkname als Button mit `chevron-down` → Sheet «Netzwerk wechseln» mit derselben Liste; zusätzlich im Menü-Sheet.
- **Ziel beim Wechsel:** gleiches Modul im neuen Netzwerk (`/mannheim/flaechen` → `/demo/flaechen`), nie eine Detailseite (IDs gehören zum alten Netzwerk). `admin` nur, wenn die Person auch dort Admin ist, sonst Dashboard.
- Beim Betreten eines Netzwerks setzt die App `last_visit_at` (und schiebt den alten Wert nach `prev_visit_at`), höchstens einmal je 30 Minuten (Grundlage für «neu seit Ihrem letzten Besuch», UB11).
- Superadmin: zusätzlich Eintrag «urbown.com» (→ `/superadmin`). Betritt er ein Netzwerk ohne eigene Mitgliedschaft, erscheint die Leiste «Als urbown.com in [Stadt]» + «Verlassen» (UB02 8.13) und einmal je Sitzung ein Eintrag im Audit-Log.

### 2.5 Status eines Netzwerks und Zugang
| Status | Mitglieder | Admins des Netzwerks | Superadmin | Kurzadresse |
|---|---|---|---|---|
| `in_vorbereitung` | kein Zugang (Seite «Kein Zugang») | voller Zugang (Netzwerk einrichten) | voller Zugang | leitet weiter, Login generisch |
| `aktiv` | Zugang | Zugang | Zugang | leitet weiter, Login mit Netzwerkname |
| `gesperrt` | kein Zugang | kein Zugang | Zugang (Leiste) | leitet weiter, Login generisch |

Eine gesperrte Mitgliedschaft (`memberships.status = 'gesperrt'`) zählt wie keine. Ein gesperrtes Konto (`profiles.status = 'gesperrt'`) hat nirgends Zugang (auch keine urbown-weiten Inhalte). Das Vorlage-Netzwerk (2.7) ist nie zugänglich, ausser im Superadmin.

### 2.6 Sichtbarkeit und RLS
**Hilfsfunktionen** (SQL, `stable`, `security definer`, `set search_path = ''`, Aufruf in Policies als `(select …)` für die Leistung):
| Funktion | Bedeutet |
|---|---|
| `is_superadmin()` | `profiles.is_superadmin` und Konto aktiv. **Block 3 ohne 2FA-Prüfung; UB06 ergänzt `aal2`**, bevor die App auf den Server kommt |
| `is_member(network_id)` | aktive Mitgliedschaft, Konto aktiv, Netzwerk `aktiv` – oder `in_vorbereitung` mit Rolle `admin` |
| `is_network_admin(network_id)` | wie oben mit Rolle `admin` |
| `is_network_moderator(network_id)` | Rolle `admin` oder `moderator` |
| `is_urbown_member()` | Konto aktiv und mindestens eine zugängliche Mitgliedschaft |
| `shares_network(user_id)` | beide sind Mitglied in mindestens einem gemeinsamen zugänglichen Netzwerk |
| `can_read_content(network_id, visibility, moderation, author_id, deleted_at)` | Regel für alle Inhaltstabellen (unten) |

**Inhalte (Vorlage für alle Module, UB11–UB21)** – jede Inhaltstabelle trägt die Standardspalten aus UB01 4 und erhält die Policies über `private.apply_content_policies('tabelle')`:
- **Lesen:** nicht gelöscht **und** (
  (a) `is_member(network_id)` und (`moderation = 'live'` oder eigene Inhalte oder Moderator/Admin des Netzwerks), **oder**
  (b) `visibility = 'alle'` und `moderation = 'live'` und `is_urbown_member()`, **oder**
  (c) `is_superadmin()`).
- **Erstellen:** `author_id = auth.uid()` und `is_member(network_id)`. `moderation` setzt ein Trigger (`wartet`, wenn das Netzwerk «Neue Inserate vor Veröffentlichung prüfen» aktiviert hat und der Typ ein Inserat ist; sonst `live`). `visibility` Standard `netz`.
- **Ändern:** Autor:in, Moderator/Admin des Netzwerks, Superadmin. Schutz-Trigger: `network_id`, `author_id`, `created_at` unveränderlich; `moderation`, `hidden_by`, `hidden_at` nur Moderator/Admin/Superadmin; `visibility` nur Autor:in (und Superadmin).
- **Löschen:** Mitglieder löschen weich (`deleted_at`); endgültiges Löschen nur Superadmin bzw. Aufräum-Job.
- **Gruppen** (UB18): `group_id` bleibt bis dahin leer (Check). UB18 erweitert die Lese-Regel um geschlossene Gruppen.
- Stadt-Admins sehen und moderieren freigegebene Inhalte **ihres** Netzwerks (Regel a). Urbown-weite Inhalte anderer Netzwerke sehen sie nur lesend (Regel b).

**Netzwerke (`networks`)**
- Lesen: alle Spalten, wenn `is_member(id)` oder Superadmin. Für alle angemeldeten urbown-Mitglieder zusätzlich die View `network_directory` (id, slug, name, org_name, logo_path; nur `aktiv`, nie Vorlage) – nötig für die Herkunft urbown-weiter Beiträge («Netzwerk Heidelberg»). Für Besucher ohne Login nur die Funktion `get_network_login_info(slug)` (Name, Logo; nur `aktiv`).
- Ändern: Admin des Netzwerks **nur** Branding und Einstellungen (`org_name`, `logo_path`, `website_url`, `website_label`, `cover_path`, `require_listing_review`, `require_admin_2fa`); alles andere (Kürzel, Name, Land, Währung, Vertrag, Status, Pilot-Ende, Demo/Vorlage, Klon-Herkunft) nur Superadmin. Durchgesetzt per Schutz-Trigger, nicht nur in der Oberfläche.
- Anlegen, Klonen, Löschen: nur über Funktionen bzw. Edge Function für den Superadmin (2.8, 2.9).

**Personen (`profiles`)**
- Lesen: eigenes Profil; Profile von Personen mit gemeinsamem Netzwerk (`shares_network`); Profile mit `profile_visibility = 'alle'` für jedes urbown-Mitglied; Superadmin alle. Admins sehen die Mitglieder ihres Netzwerks ohnehin über `shares_network`.
- Ändern: eigenes Profil; **geschützt** (nur Superadmin/Service-Rolle): `is_superadmin`, `legacy_import`, `first_login_pending`, `status`, `last_login_at`. Test wie drivers.one 0094: Ein Mitglied, das sich per API zum Superadmin machen will, ändert nichts.

**Mitgliedschaften (`memberships`)**
- Lesen: eigene; alle des Netzwerks für Mitglieder dieses Netzwerks; Mitgliedschaften von Personen mit `profile_visibility = 'alle'` für jedes urbown-Mitglied (Grundlage «Alle Netzwerke», UB13); Superadmin alle.
- Ändern (`role`, `badge`, `status`): Admin des Netzwerks und Superadmin. Niemand ändert seine eigene Rolle oder seinen eigenen Status. Das letzte aktive Admin-Mitglied eines aktiven Netzwerks kann nicht entfernt oder herabgestuft werden.
- Anlegen: Superadmin und (ab UB07) die Annahme einer freigegebenen Einladung.

**Direktnachrichten** (UB13): `dm_from` wie UB01 4.6. **Mein Portfolio → Sichtbarkeit** (UB22) nutzt `profile_visibility` und `dm_from`; Standard jeweils `netz`.

### 2.7 Vorlage-Netzwerk
- Ein Netzwerk mit Kürzel `vorlage`, `is_template = true`, Status `in_vorbereitung`, nie Mitglieder, angelegt per Migration (auch auf dem Server).
- Enthält die Standard-Struktur: Kategorien Forum (Leerstand · Verkehr · Sauberkeit & Sicherheit · Veranstaltungen · Allgemein), City News (Allgemein · Förderung · Zahlen · Recht & Steuern · Stadtentwicklung), Karte (Idee · Problemstelle · Baustelle · Leerstand · Treffpunkt), Standard-Einstellungen (`require_listing_review = true`, `require_admin_2fa = false`, `website_label = «Zur Website»`). Ordnerstruktur der Dokumente kommt mit UB17.
- Gepflegt im Superadmin (ab UB08 als eigene Ansicht; bis dahin per Migration).
- **Kopierfunktion erweiterbar:** `private.copy_network_structure(quelle, ziel)` ruft je Modul eine Kopierfunktion auf (Block 3: Kategorien und Einstellungen; UB17 hängt Ordner an, UB19 Karten-Themen usw.). Kopiert wird **nie** etwas mit Personenbezug (Mitglieder, Inhalte, Nachrichten, Einladungen, Dateien von Personen).

### 2.8 «Neue Stadt anlegen» (Superadmin)
Formular nach Prototyp (Modal, UB02 8.11):
| Feld | Regel |
|---|---|
| Stadt | Pflicht, z. B. «Heidelberg» (`name`) |
| Kürzel | Pflicht, Vorschlag aus «Stadt» (2.1), Live-Anzeige «app.urbown.com/heidelberg · Kurzadresse heidelberg.urbown.com», Fehler «Dieses Kürzel ist schon vergeben.» bzw. «Dieses Kürzel ist reserviert.» |
| Land | DE / CH; setzt die Währung (EUR / CHF), änderbar unter «Weitere Angaben» |
| Vertrag | Pilot / Lizenz (`demo` nur über «Klonen») |
| E-Mail Stadt-Admin | Pflicht |
| Pilot: 6 Monate kostenlos, danach Angebot | Häkchen (Standard an bei «Pilot») → `pilot_ends_at` = heute + 6 Monate |
| Weitere Angaben (optional) | Währung, Name der Organisation, «seit» (Jahr) |

Ablauf in **einer** Transaktion (Edge Function `create-network`, nur Superadmin):
1. Netzwerk anlegen, Status `in_vorbereitung`, `created_by`.
2. Struktur aus `vorlage` kopieren (2.7).
3. Admin-Konto: Gibt es die E-Mail schon → Mitgliedschaft `admin`, Badge `mitarbeiter_stadt`. Sonst Konto über die GoTrue-Admin-API **ohne Passwort und ohne Mail** anlegen, `first_login_pending = true`, gleiche Mitgliedschaft. Der erste Login läuft dann über den 6-stelligen Code (UB06).
4. Audit-Log-Eintrag.
5. Erfolgsmeldung mit nächsten Schritten (Abschnitt 3): «Netzwerk angelegt. Jetzt Logo und Website eintragen, dann auf «aktiv» stellen.»

Eine Mail an den Stadt-Admin verschickt Block 3 noch nicht (Mailvorlagen kommen mit UB06/UB07). Bis dahin informiert der Superadmin persönlich.

### 2.9 «Netzwerk klonen» (Superadmin)
- Quelle: jedes Netzwerk (typisch Mannheim → Demo). Eingabe: neues Kürzel, Name, Vertrag (Standard `demo` bei Kürzel `demo`).
- Kopiert Struktur und Einstellungen über `private.copy_network_structure`, **auf Wunsch** das Branding (Häkchen «Logo und Website übernehmen», Dateien werden kopiert, nicht verlinkt). Setzt `cloned_from`. **Keine Personendaten.**
- «Mit Demodaten füllen» (Prototyp) kommt mit UB24; Block 3 zeigt das Häkchen noch nicht.

### 2.10 Branding je Netzwerk
- Felder: Name der Organisation, Logo, Website-Adresse, Button-Text (max. 30 Zeichen, Standard «Zur Website»), Titelbild.
- **Logo: PNG, JPG oder WebP, max. 1,5 MB.** Abweichung von UB01 (dort auch SVG): Ein hochgeladenes SVG kann Skripte enthalten, wenn jemand die Datei direkt öffnet. Bereinigung wäre zusätzlicher Code für wenig Nutzen. Liefert eine Stadt nur SVG, wandeln wir es vorher in PNG um. **Titelbild:** JPG oder WebP, max. 5 MB.
- Speicherbereich `network-branding` (öffentlich lesbar, weil Logo und Name schon auf dem Login erscheinen), Grösse und Dateityp in der Datenbank begrenzt (Lehre drivers.one 0084). Schreiben: Admin des Netzwerks und Superadmin, Pfad beginnt mit der `network_id`.
- Anzeige: **Netzwerk-Kopf im Dashboard** (UB02 8.13): Logo max. 48 px hoch, Name der Organisation, Button `secondary` mit `external`-Icon, zugänglicher Name «Zur Website (öffnet neues Fenster)». Nie neben dem urbown-Logo in der Navigation.
- Pflege in Block 3 im Superadmin («Logo & Website» je Netzwerk); Stadt-Admins erhalten die Maske in UB10 (die Rechte sind schon da).

### 2.11 App-Shell (UB02 7.1 und 8.13)
- **Desktop ab 900 px:** Sidebar 248 px mit Logo Web 26 px, Netzwerk-Wechsel (2.4), Gruppen Netzwerk · Persönlich · Verwaltung (Admin nur für Admins, «urbown.com» nur für den Superadmin), unten Person + «Abmelden». Inhalt auf `paper`, `max-w-app`.
- **Handy:** Kopfzeile (Logo 24 px · Netzwerkname/Wechsel · Avatar → Mein Portfolio), Tab-Leiste Start · Flächen · **Erstellen** · Nachrichten · Menü; Sheets «Erstellen» (9 Kacheln) und «Menü».
- Sprunglink, Landmarken, `aria-current`, Fokus nicht hinter Kopfzeile/Tab-Leiste (UB02 9.2).
- **Module als Platzhalter:** jede Route aus 2.1 existiert mit Seitenkopf (Label Netzwerk + h1) und einem leeren Zustand «Dieser Bereich kommt bald.»; die Kacheln im Erstellen-Sheet führen zu diesen Seiten. Dashboard zeigt den Netzwerk-Kopf (2.10) und darunter den Platzhalter. Seitentitel «[Bereich] – urbown [Stadt]».
- Archivo 900 wird in der App nicht geladen (UB02 11).

### 2.12 Datenmodell – Ergänzungen zu UB01 4.1
| Tabelle | Ergänzung |
|---|---|
| `networks` | `is_template bool` (Standard false), `created_by`, `created_at`, `updated_at`; Check auf Kürzel-Format; Kürzel nicht in `private.reserved_slugs` |
| `private.reserved_slugs` | `slug` (Primärschlüssel), `reason` |
| `categories` | wie UB01 4.4 (`network_id`, `area` `forum`/`news`/`karte`, `name`, `position`) – schon in Block 3, weil die Vorlage sie braucht |
| `posts` | nur die Grundform (`type = 'post'`, `text` + Standardspalten), damit Sichtbarkeit und RLS echt getestet werden; UB11 ergänzt Bild, Video, Status, Umfrage |
| `private.audit_log` | wie UB01 4.1 |
| Index | `memberships (user_id) where status = 'aktiv'`, `memberships (network_id, role)`, `networks (slug)` eindeutig |

---

## 3. Anleitung: Neue Stadt anlegen (Superadmin, unter 5 Minuten)

Gilt ab dem Moment, in dem die App auf dem Server läuft (nach UB06). Vorher identisch lokal testbar.

1. **app.urbown.com/superadmin** → Reiter **Netzwerke** → **Neue Stadt anlegen**.
2. Stadt, Kürzel (Vorschlag prüfen; später nicht mehr änderbar), Land, Vertrag, E-Mail der Person, die das Netzwerk bei der Stadt verwaltet. Häkchen «Pilot» bei Pilotstädten. **Anlegen.**
3. In der Liste beim neuen Netzwerk **Logo & Website**: Organisation (z. B. «Stadt Heidelberg, Amt für Wirtschaftsförderung»), Logo (PNG/JPG/WebP), Website-Adresse, Button-Text. Speichern.
4. **Kurzadresse prüfen:** `https://[kürzel].urbown.com` im Browser öffnen → landet auf dem Login von `app.urbown.com/[kürzel]`. Keine DNS-Arbeit nötig.
5. **Netzwerk betreten** («Als Admin betreten») und Dashboard ansehen: Netzwerk-Kopf mit Logo und Button.
6. Status auf **aktiv** stellen, wenn der Kick-off ansteht (vorher sehen nur Admins das Netzwerk).
7. Stadt-Admin informieren: Adresse `app.urbown.com`, E-Mail eingeben, 6-stelliger Code kommt per Mail (ab UB06/UB07 automatisch mit Einladungsmail).
8. **Pilot-Ende** in den Kalender (wird im Superadmin angezeigt); Angebot früh senden (Master 2, Pricing).

Was nicht nötig ist: DNS-Eintrag, Zertifikat, Server, Neustart, Code-Änderung.

---

## 4. Infrastruktur Schritt für Schritt (Marc)

### 4.0 Reihenfolge und HALT-Punkte
| Phase | Was | Wer | Kosten / DNS | Wann |
|---|---|---|---|---|
| **A** | Resend-Domain, Cloudflare-Einträge für Resend, SSL-Modus, Turnstile, Weiterleitungsregel + `kurztest`, Proton Pass, Tailscale-Policy | Marc | DNS (nur neue Namen) → **HALT, Marc bestätigt** | sofort, vor Block 3 |
| **B** | Exoscale (bestehende Organisation der IXIO AG): API-Schlüssel, Security Group, Instanz, Volume, Bucket | Marc (mit `exo`), Claude Code liefert vorher die Cloud-Init-Vorlage (Block 3 Teil F1) | **HALT Kosten** | nach Block 3 Teil F1 |
| **C** | DNS `app`, `api`, `staging` → Server | Marc | **HALT DNS** | nach B |
| **D** | Server einrichten, Landing auf `staging.urbown.com` | Claude Code über Tailscale, Marc gibt Werte per Skript ein | je Schritt Freigabe | Block 3 Teil F2/F3 |

Alles Geheime (Schlüssel, Passwörter, Tokens) geht **nur** in Proton Pass (Tresor «urbown Infrastruktur») und über die Skripte auf den Server – nie in den Chat, ins Repository oder in ein Protokoll.

### 4.1 Phase A1 – Resend-Domain (Region Irland)
1. resend.com → Konto (dasselbe wie drivers.one) → **Domains → Add Domain** → `urbown.com`, **Region: Ireland (eu-west-1)**. Die Region lässt sich danach nicht ändern; falsch gewählt = Domain löschen und neu anlegen.
2. Resend zeigt drei Einträge. Erwartet (die Werte immer aus Resend kopieren):

| Typ | Name (in Cloudflare) | Inhalt | Priorität | Proxy |
|---|---|---|---|---|
| MX | `send` | `feedback-smtp.eu-west-1.amazonses.com` | 10 | DNS only |
| TXT | `send` | `v=spf1 include:amazonses.com ~all` | – | DNS only |
| TXT | `resend._domainkey` | `p=…` (Schlüssel aus Resend) | – | DNS only |

   Im MX-Wert muss `eu-west-1` stehen. Steht `us-east-1`, ist die Region falsch.
3. In Cloudflare (Zone urbown.com → DNS → Records → Add record) die drei Einträge anlegen. Beim Namen nur `send` bzw. `resend._domainkey` eintragen, nicht den vollen Namen.
4. **Nichts am Bestand ändern:** MX von `urbown.com` (Hostpoint), SPF `v=spf1 redirect=spf.mail.hostpoint.ch`, DKIM-Einträge von Hostpoint, `_dmarc` bleiben. Resend nutzt für SPF den eigenen Namen `send.urbown.com`, darum gibt es keinen Konflikt mit Hostpoint. DMARC (`p=quarantine`) besteht über die DKIM-Signatur von Resend (`d=urbown.com`).
5. Resend → **Verify**. Bis «Verified» kann es einige Minuten dauern.
6. In den Domain-Einstellungen **Open Tracking und Click Tracking aus** (Datenschutz, UB25).
7. **API-Schlüssel:** Resend → API Keys → Create: Name `urbown-staging`, Permission **Sending access**, Domain **urbown.com**. Wert sofort in Proton Pass («Resend API urbown-staging»). Auf den Server kommt er erst in Phase D per Skript.
8. **Test (nach Phase D):** Kontaktformular auf Staging senden → Mail kommt bei info@urbown.com an; im Kopf `dkim=pass header.d=urbown.com`, `spf=pass` (für `send.urbown.com`), `dmarc=pass`. Zusätzlich einmal an mail-tester.com.

Hinweis Kontingent: Der Gratisplan von Resend gilt je Konto (drivers.one + urbown zusammen). Für Kontaktformular und Tests reicht er; der Pro-Plan kommt mit dem Newsletter (UB01 6.1, UB09).

### 4.2 Phase A2 – Cloudflare (Zone urbown.com)
**Stand vor UB05 (Export 29.11.2026):** 57 Einträge, alle «DNS only», Nameserver `curt`/`nucum` aktiv. Falls der Test nach der Nameserver-Umstellung (Websites aufrufen, Mail senden und empfangen) noch nicht protokolliert ist: jetzt nachholen und in Master 9 abhaken.

1. **SSL/TLS → Overview → «Full (strict)».** Wirkt nur auf Namen mit Proxy; heute gibt es keinen, also ändert sich am Bestand nichts.
2. **SSL/TLS → Edge Certificates:** «Always Use HTTPS» an, «Minimum TLS Version» 1.2. Universal SSL «Active» prüfen.
3. **Weiterleitungsregel** (Rules → Redirect Rules → Create rule → «Custom filter expression»):
   - Name: `Kurzadressen → app`
   - Ausdruck bearbeiten («Edit expression») und einfügen: `(http.host wildcard "*.urbown.com" and not http.host in {"app.urbown.com" "api.urbown.com" "staging.urbown.com" "www.urbown.com"})`
   - Then: **Dynamic**, Ausdruck: `wildcard_replace(http.request.full_uri, r"https://*.urbown.com/*", r"https://app.urbown.com/${1}")`, Status **302**, «Preserve query string» aus. Deploy.
4. **Testeintrag:** DNS → Add record: Typ `AAAA`, Name `kurztest`, Inhalt `100::`, **Proxied**. (`100::` ist eine Adresse, die nirgends hinführt; Cloudflare leitet vorher weiter.)
5. **Test** (PowerShell oder Git Bash): `curl -sI https://kurztest.urbown.com/irgendwas` → `HTTP/2 302` und `location: https://app.urbown.com/kurztest`. Gegenprobe: `curl -sI https://mannheim.urbown.com` → weiterhin das alte WordPress (keine Weiterleitung, weil «DNS only»). Ergebnis an Claude Code bzw. in den nächsten Chat.
6. **Turnstile** (Cloudflare → Turnstile → Add widget): Name `urbown`, Hostnamen `urbown.com`, `staging.urbown.com`, `app.urbown.com`, Modus «Managed». Site Key und Secret Key in Proton Pass. Achtung (Lehre drivers.one 20.10.): **Site Key und Secret Key nicht verwechseln**; der Secret Key ist länger (35 Zeichen) als der Site Key.
7. **Noch nicht:** keine Einträge für `app`, `api`, `staging` (erst Phase C), keine Änderung an `*`, `www`, `mannheim`, `demo` (erst Go-Live, UB26).

### 4.3 Phase A3 – Proton Pass und Tailscale
- **Proton Pass**, Tresor «urbown Infrastruktur», neue Einträge (leer anlegen, Werte folgen): Resend API urbown-staging · Turnstile urbown (Site/Secret) · Exoscale API urbown-cli · Caddy Basic-Auth staging (Benutzer `urbown`, Passwort ≥ 20 Zeichen) · Cloudflare Origin-Zertifikat urbown · restic urbown (ab UB06) · Supabase-Schlüssel urbown (ab UB06).
- **Tailscale-Policy** (Admin-Konsole → Access controls), im selben Tailnet wie drivers.one:
  - `tagOwners`: `"tag:urbown-prod": ["autogroup:admin"]`
  - Zugriff Marcs PC → `tag:urbown-prod:22` (SSH) wie bei `tag:driversone-prod`.
  - Zugriff `tag:urbown-prod` → Kuma-Server in Genf, **nur Port 3001** (Push-Meldungen). Keine Verbindung zwischen `tag:urbown-prod` und `tag:driversone-prod`.
  - Mit den eingebauten Tests speichern (wie `docs/tailscale-policy.hujson` bei drivers.one); die Datei im urbown-Repository ablegen (`docs/tailscale-policy.hujson`, enthält keine Geheimnisse).

### 4.4 Phase B – Exoscale (HALT Kosten)
**Vorbedingung:** Block 3 Teil F1 erledigt (`docker/cloud-init-urbown.yaml` im Repository). Kosten laut UB01 ca. 40–50 EUR/Monat (Medium + 50 GB System + 50 GB Volume + Object Storage); **Preise vorher im Portal prüfen**, dann Freigabe.

**B0 Konto.** urbown kommt in die **bestehende Exoscale-Organisation der IXIO AG**, in der auch drivers.one läuft (so entschieden in UB01 6.1; jedes Projekt wird dort integriert). Getrennt wird innerhalb der Organisation: eigene IAM-Rolle und eigener API-Schlüssel (B1), eigene Security Group (B3), eigener Server und Bucket, alle Namen mit `urbown-` beginnend, Server und Volume mit dem Label `projekt=urbown` (Usage Reports je Projekt). So bleiben die Kosten in der Rechnung erkennbar, und der urbown-Schlüssel kann nichts von drivers.one ändern. Keine neue Organisation.

**B1 API-Schlüssel für die CLI** (Portal → IAM): Rolle `urbown-provisioning` (nur Compute + SOS), Schlüssel `urbown-cli-pc06`. In Proton Pass. Auf PC06 `exo config` → zusätzliches CLI-Profil `urbown` (gleiche Organisation, nur anderer Schlüssel), Standardzone `ch-dk-2`. Vor jedem Befehl prüfen, dass das Profil `urbown` aktiv ist. Jeder Befehl trotzdem mit `--zone`.

**B2 SSH-Schlüssel** (Git Bash): `ssh-keygen -t ed25519 -f ~/.ssh/id_urbown -C urbown-prod` → `exo compute ssh-key register urbown-prod ~/.ssh/id_urbown.pub`. Nur Notfallweg; Zugang läuft über Tailscale.

**B3 Security Group** (kostenlos):
```sh
exo compute security-group create urbown-prod-zurich
# je Cloudflare-Bereich eine Regel, nur TCP 443 (Liste: https://www.cloudflare.com/ips-v4 und /ips-v6, am selben Tag abrufen)
exo compute security-group rule add urbown-prod-zurich --flow ingress --protocol tcp --port 443 --network <CIDR>
```
Danach Abgleich: Anzahl Regeln = Anzahl Bereiche (bei drivers.one am 06.10.: 15 × IPv4 + 7 × IPv6), 0 fehlend, 0 zusätzlich, **keine Regel für Port 22**. Claude Code kann das Abgleich-Skript aus drivers.one übernehmen (Block 3 F1).

**B4 Tailscale-Schlüssel:** Admin-Konsole → Settings → Keys → «Generate auth key»: **einmalig**, Ablauf 1 Tag, **Tag `tag:urbown-prod`**, nicht «ephemeral». In die Arbeitskopie `%USERPROFILE%\urbown-secrets\cloud-init-urbown.yaml` eintragen (nie ins Repository).

**B5 Instanz (HALT – Kosten beginnen):**
```sh
exo compute instance create urbown-prod --zone ch-dk-2 \
  --instance-type standard.medium --template "Linux Ubuntu 24.04 LTS 64-bit" \
  --disk-size 50 --public-ip dual --security-group urbown-prod-zurich \
  --ssh-key urbown-prod --label projekt=urbown --cloud-init %USERPROFILE%\urbown-secrets\cloud-init-urbown.yaml
```
(`--public-ip dual` statt `--ipv6`, wie bei drivers.one mit CLI 1.99; Schreibweise bei neuerer CLI mit `--help` prüfen.) Öffentliche IPv4 und IPv6 notieren.

**B6 Volume:** `exo compute block-storage create urbown-prod-data --zone ch-dk-2 --size 50 --label projekt=urbown` → `exo compute block-storage attach urbown-prod-data urbown-prod --zone ch-dk-2`. Formatieren und unter `/mnt/data` einhängen macht Claude Code (fstab per UUID, `nofail`).

**B7 Bucket Genf:** `exo storage mb sos://urbown-backup --zone ch-gva-2`, privat (anonymer Zugriff 403 prüfen). IAM-Schlüssel nur für diesen Bucket legt Marc an, wenn restic eingerichtet wird (UB06/Block 4).

**B8 Prüfen:** Server erscheint im Tailnet als `urbown-prod` mit Tag; von aussen sind 22, 80, 3000, 5432, 8000 zu (IPv4 und IPv6); Web-Konsole im Portal gefunden (Notfallweg). Danach HALT bis Phase C.

### 4.5 Phase C – DNS für den Server (HALT DNS)
In Cloudflare, je mit **Proxy an**:
| Name | Typ | Inhalt | Zweck |
|---|---|---|---|
| `staging` | A | IPv4 von `urbown-prod` | Landingpage vor dem Go-Live |
| `staging` | AAAA | IPv6 von `urbown-prod` | |
| `app` | A + AAAA | wie oben | Netzwerk-App (antwortet bis UB06 mit Basic-Auth bzw. 503) |
| `api` | A + AAAA | wie oben | Supabase-API (ab UB06) |

Diese Namen gab es bisher nur über den Wildcard (→ Hostpoint, ohne Inhalt). Der Bestand (`urbown.com`, `www`, `mannheim`, `demo`, Mail) bleibt unberührt. Prüfung: `nslookup staging.urbown.com 1.1.1.1` liefert Cloudflare-Adressen; `mannheim.urbown.com` weiterhin 217.26.52.6.

### 4.6 Uptime Kuma
Bestehende Instanz von drivers.one in Genf (UB01 6.1). Neue Monitore, Gruppe «urbown»:
- «urbown staging» – HTTP `https://staging.urbown.com/`, erwartet **401** (Basic-Auth).
- «urbown kurztest» – HTTP `https://kurztest.urbown.com/`, erwartet **302**, Weiterleitungen nicht folgen.
- «urbown Server» – Push (ab Phase D, `health-push.sh` alle 5 Min.).
- Ab UB06: «urbown api», Backup- und Restore-Heartbeat.

---

## 5. Erstes Deployment: Landingpage auf staging.urbown.com

**Ziel:** Die Landingpage läuft auf dem eigenen Server hinter Cloudflare und Caddy, geschützt mit Basic-Auth und `noindex`. Kontaktformular sendet echt über Resend an info@urbown.com. Alte Website `urbown.com` bleibt unverändert.
**Nicht Teil davon:** Supabase-Stack, Netzwerk-App, Backups (kommen mit UB06; vorher hat der Server keine Daten, die gesichert werden müssten).

| Schritt | Inhalt | Prüfung (Beleg) | Wer |
|---|---|---|---|
| **S0** Voraussetzungen | Phase A–C erledigt; Basic-Auth-Passwort, Turnstile-Schlüssel, Resend-Schlüssel in Proton Pass; Freigabe Marc | Checkliste im Runbook abgehakt | Marc |
| **S1** Server-Grundlage | Volume `/mnt/data` (fstab UUID, `nofail`), Swap 4 GB (`swappiness` 10), `sshd` nur Schlüssel, kein Root-Login, unattended-upgrades, Zeitzone UTC | `swapon --show`, `df -h /mnt/data`, `sshd -T` | Claude Code |
| **S2** Docker und Caddy | Docker aus dem offiziellen Repository, Logs json-file 20 MB × 5; Caddy aus dem offiziellen Repository, Caddyfile als Symlink auf `docker/Caddyfile.prod` | `docker info`, `caddy version` | Claude Code |
| **S3** Code | `deploy-push.sh` (nur gepushter, sauberer `main`, git bundle mit SHA-256) nach `/mnt/data/urbown` | Commit-Hash auf dem Server = `origin/main` | Claude Code |
| **S4** Werte | `web/.env.production` mit `prod-env-init.sh`; Marc setzt `RESEND_API_KEY`, `TURNSTILE_SECRET_KEY`, `NEXT_PUBLIC_TURNSTILE_SITE_KEY` je mit `prod-env-set.sh NAME` (Wert aus der Zwischenablage, ohne Anzeige); `SITE_URL=https://staging.urbown.com`, `SITE_INDEXABLE` **nicht** gesetzt, `TURNSTILE_ALLOW_TEST_KEYS` **nicht** gesetzt, `MAIL_FROM` «urbown <no-reply@urbown.com>», `MAIL_TO` info@urbown.com | Länge und Fingerabdruck je Wert (nie der Wert selbst), CR am Ende ausgeschlossen | Marc + Claude Code |
| **S5** Origin-Zertifikat | Marc erzeugt in Cloudflare (SSL/TLS → Origin Server) ein Zertifikat für `urbown.com` und `*.urbown.com`, 15 Jahre; Ablage mit `put-origin-cert.sh cert` / `key` nach `/etc/caddy/certs/` (600), zusätzlich in Proton Pass | `openssl x509 -noout -subject -enddate` | Marc + Claude Code |
| **S6** Web bauen und starten | `build-web.sh` (Image ohne `.env`, wie drivers.one), Container nur an `127.0.0.1:3000`; Caddy: `staging.urbown.com` → web, Basic-Auth (Hash aus `/etc/caddy/caddy.env`), `X-Robots-Tag: noindex, nofollow`, `trusted_proxies` = Cloudflare-Bereiche, `header_up X-Real-IP {client_ip}`, Zugriffsprotokoll JSON mit `client_ip`, 14 Tage | `docker compose ps` healthy; 0 `.env` im Image; `caddy validate` | Claude Code |
| **S7** Prüfen von aussen | ohne Passwort 401; mit Passwort alle 11 Routen 200, `/downloads/*` mit Kopfzeilen; `X-Robots-Tag` auf jeder Antwort; direkter Zugriff auf die Server-IP (IPv4/IPv6) ohne Antwort; Caddy-Log zeigt die echte IP (`client_ip`), nicht Cloudflare; Kontaktformular → Mail bei info@urbown.com mit `dkim=pass`; Rate-Limit greift nach 5 Anfragen je echter IP; Lighthouse mobil gegen Staging (mit Basic-Auth-Kopfzeile) für Start und `/staedte` mit FCP/LCP | Ausgaben im Runbook | Claude Code, Mailtest Marc |
| **S8** Überwachung | `health-push.sh` (RAM, Swap ab 3 GB, Platte ab 80 %, Container, Caddy) alle 5 Min. an Kuma; Kuma-Monitore 4.6 | Kuma grün (Marc) | Claude Code + Marc |
| **S9** Abschluss | Runbook-Tabelle mit Belegen, Commit, Bericht | – | Claude Code |

**Rollback:** `staging`-Einträge in Cloudflare löschen (Seite weg) oder Container stoppen; Server ohne Daten, Neuaufbau jederzeit möglich. Kein Einfluss auf urbown.com, Mail oder Mannheim.

**Updates danach:** Commit → Push → Freigabe Marc → `deploy-push.sh` → `build-web.sh` → Rauchtest (wie drivers.one). Kein automatisches Deployment.

---

## 6. Lehren aus drivers.one (CX19), verbindlich für urbown
| Thema | Lehre | Umsetzung urbown |
|---|---|---|
| Geschützte Spalten | Update-Policy liess Mitglieder `tier`/`verified` selbst setzen (0094) | Schutz-Trigger für `profiles`, `memberships`, `networks` und Inhalte von Anfang an, mit Angriffstests |
| Speicher-Grenzen | Buckets ohne Grösse/Dateityp (0084) | Grenzen je Bucket in der Migration |
| WAL-Archiv | `backup-wal` gehörte root → `archive_command` scheiterte, Platte nach 3 Wochen voll, Beta down (09.11.) | Rechte im Setup-Skript, `archive_timeout = 3600`, Alarm bei `pg_stat_archiver.failed_count > 0` und Platte > 80 % (ab UB06) |
| Passwörter im Log | `crond -d 8` schrieb `POSTGRES_PASSWORD` ins Log | Werte nur aus Datei mit Rechten 600 laden; Log-Prüfung im Test |
| Werte setzen | `nano`-Sitzung verschluckte Eingaben; Windows-CR am Ende von 6 Werten | nur `prod-env-set.sh NAME` aus der Zwischenablage, CR-Entfernung getestet, Ausgabe nur Länge + Fingerabdruck |
| Turnstile | Site Key statt Secret Key eingetragen | Skript prüft Länge (Secret 35 Zeichen) und meldet Cloudflare-Antwort `invalid-input-secret` |
| Erststart | `auth` musste mit `db`/`storage` starten (für `auth.jwt()`) | übernehmen in `prod-first-start.sh` (UB06) |
| Functions | Worker-Wiederverwendung brach Anfragen nach 60 s ab | `forceCreate: true` von Anfang an (UB06) |
| pg_net nach Neustart | bis 60 s keine Aufrufe aus der DB → Mails verloren | Warteschlange `private.function_calls` mit Wiederholung (UB06/UB07) |
| Fail2ban hinter Cloudflare | iptables wirkt nicht; Unban fand Regeln mit Leerzeichen in der Notiz nicht | Sperre als Cloudflare-Regel, Notiz ohne Leerzeichen (ab UB06) |
| Swap-Alarm | Builds belegen Swap, Fehlalarm bei 1 GB | Grenze 3 GB, Wert in jeder Meldung |
| Next.js-Image | `.env` landete im `standalone`-Ordner | `.env` im Build löschen, Prüfung «0 `.env` im Image» |
| Einzelnachweis | «alles funktioniert» ist kein Beleg | jede Zeile im Runbook mit Befehl und Ergebnis |

---

## 7. Offene Punkte
| # | Punkt | Wer / wann |
|---|---|---|
| 1 | Eigene Browser-Prüfung Block 2 nachtragen (falls Befunde) | Marc, vor Block 3 |
| 2 | ~~Exoscale-Organisation~~ – entfällt: bestehende Organisation der IXIO AG (4.4 B0) | – |
| 3 | Test nach der Nameserver-Umstellung vom 18.11. (Websites, Mail) protokollieren, falls noch offen | Marc |
| 4 | Kurzadressen und Wildcard am Go-Live: `*` mit Proxy, Weiterleitung 301, `mannheim`/`demo`/`www.*` umstellen, Hostpoint-Zone erst danach aufräumen | UB26 |
| 5 | `is_superadmin()` mit `aal2`, Login mit Code, Mailvorlagen (Einladung Stadt-Admin) | UB06/UB07 |
| 6 | Supabase-Stack, `api.urbown.com`, restic nach Genf, Restore-Test, Kuma-Heartbeats, Fail2ban | UB06 (Block 4) |
| 7 | «Mit Demodaten füllen» beim Klonen, Demo-Reset | UB24 |
| 8 | Zitat Referenz Mannheim (UB04 7 Punkt 1) | Marc, vor Go-Live |

---

## 8. Checkliste Marc – in dieser Reihenfolge
| # | Schritt | Wo beschrieben | Kosten / HALT |
|---|---|---|---|
| 1 | Nur falls dir beim Durchklicken von Block 2 etwas aufgefallen ist: in 1.6 ergänzen lassen | 1.1 | – |
| 2 | 3 Dateien aus dem Projektwissen nach `docs/grundlagen/`; Vorlagen von drivers.one nach `docs/vorlagen/` (vorher kontrollieren: keine Schlüssel, nicht `TEST-ACCOUNTS.md`, keine `.env`) | Block-3-Auftrag Teil 1 | – |
| 3 | Resend: Domain urbown.com, Region Irland, 3 DNS-Einträge in Cloudflare, Tracking aus, API-Schlüssel in Proton Pass | 4.1 | neue DNS-Namen, Bestand unverändert |
| 4 | Cloudflare: SSL «Full (strict)», Always HTTPS, Weiterleitungsregel, Eintrag `kurztest`, Test mit `curl` | 4.2 | neue DNS-Namen, Bestand unverändert |
| 5 | Turnstile-Widget, Proton-Pass-Einträge, Tailscale-Policy `tag:urbown-prod` | 4.2, 4.3 | – |
| 6 | Claude Code Block 3 starten (Nachricht Teil 2) | Block-3-Auftrag | – |
| 7 | Wenn Claude Code «HALT – Exoscale» meldet: Preise im Portal prüfen, dann API-Schlüssel, SSH-Schlüssel, Security Group, Tailscale-Schlüssel, Instanz, Volume, Bucket | 4.4 | **Kosten** |
| 8 | DNS `staging`, `app`, `api` auf den Server | 4.5 | **DNS** |
| 9 | Während des Staging-Deployments: Werte per Skript setzen, Origin-Zertifikat, Basic-Auth-Passwort, Mailtest, Kuma-Monitore | 5, 4.6 | – |
| 10 | Bericht Block 3 → Chat UB06 | Master UB06 | – |

Unabhängig davon, weiter offen aus früheren Chats (Master Abschnitt 9): Test nach der Nameserver-Umstellung protokollieren (falls nicht gemacht), Zitat Referenz Mannheim, Bildrechte Fotolia/Placeit, Pricing bestätigen, Zieltermin Go-Live, Mitgliederliste Mannheim (für UB23).
