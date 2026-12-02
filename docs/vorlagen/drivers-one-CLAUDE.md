# drivers.one

Fahrzeugmarktplatz (Private Buyers Club) auf self-hosted Supabase. Dieses
Repo enthält den kompletten produktionsrelevanten Stand: `docker/` (Supabase
self-host Stack + Edge Functions), `web/` (Next.js Frontend), `mobile/`
(Expo/React-Native App), `docs/` (Betriebs- und Planungsdokumente).

Dieses Repo ist bewusst **nicht** aus dem Supabase-OSS-Monorepo entstanden —
frische Git-Historie, ohne `apps/`, `packages/`, `blocks/` etc. aus dem
Upstream-Projekt.

## Arbeitsregeln

- **Einzelnachweis statt Sammelzeile.** Jeder als „erledigt"/„geprüft"
  markierte Punkt braucht einen konkreten, nachvollziehbaren Beleg (Testlauf,
  Query-Ergebnis, Screenshot-Beschreibung, Commit) — keine pauschalen
  „alles funktioniert"-Aussagen. Punkte, die nur Marc selbst in einer Konsole
  prüfen kann (App Store Connect, Play Console, Exoscale-Portal, GitHub-
  Organisation), werden als „wartet auf Marc" markiert, nicht als erledigt.
- **HALT vor Kosten oder DNS-Änderungen.** Jeder Schritt, der echtes Geld
  kostet oder eine DNS-/Nameserver-Änderung vornimmt, wird vorher explizit
  beschrieben und braucht Marcs ausdrückliche Bestätigung — nie automatisch
  ausführen. Siehe `docs/cx19-produktions-deployment.md` für das Muster.
- **Keine Secrets ins Repo.** Keine `.env`-Dateien, keine
  `google-services.json`, keine echten Schlüssel/Passwörter/Testkonto-
  Zugangsdaten committen — auch nicht in Beispiel-/Doku-Dateien. Vor jedem
  Commit, der neue Dateien hinzufügt, kurz prüfen, nicht blind `git add -A`.
  `docker/scripts/TEST-ACCOUNTS.md` ist absichtlich gitignored (Klartext-
  Testpasswörter) — nie entfernen, ohne Ersatz zu schaffen.
  **Gitleaks** läuft als Pre-Commit-Hook (`.githooks/pre-commit`) und als
  GitHub-Actions-Workflow bei jedem Push — Secret Scanning ist auf dem
  aktuellen GitHub-Plan der Organisation nicht verfügbar, das ist der
  kostenlose Ersatz dafür. Einmalig pro Klon aktivieren:
  `git config core.hooksPath .githooks`. Bekannte, geprüft unschädliche
  Platzhalter (Upstream-Supabase-Beispieldateien) stehen in
  `.gitleaks.toml` als Pfad-Allowlist — neue Einträge dort nur nach
  echter Prüfung des Werts hinzufügen.
- **Schweizer Datenresidenz.** Produktionsinfrastruktur läuft auf Exoscale
  CH (Zürich/Genf) — keine Komponente (Hosting, Backup, externe Dienste)
  ohne Rücksprache ausserhalb der Schweiz/EU platzieren.
- **Namenskonvention:** Gegenüber Nutzer:innen (Frontend-Texte, Mobile-UI,
  E-Mails, Store-Texte) ausschliesslich **„Private Buyers Club"** ausschreiben
  — **„PBC" nur intern** (Code, DB-Spalten/-Werte wie `tier='pbc'`,
  interne Doku, Commit-Messages).
- **Konto-Typen:** Zwei Account-Arten — privat und Unternehmen
  (`unternehmen`) —, orthogonal dazu vier Stufen (`tier`): `member`,
  `verified`, `pbc`, plus separate Admin-Berechtigungsflächen
  (`admin_profiles`/`permission_areas`). Beides beim Anzeigen/Berechtigen
  konsequent auseinanderhalten (siehe z. B. `avatarUrl()`/`displayName()`
  in `mobile/src/lib/messages.ts` und das Web-Äquivalent).

## Wo was steht

- `docs/cx19-produktions-deployment.md` — aktueller Deployment-Runbook
  (Version 3), nummerierte Schritte mit HALT-Gates.
- `docs/freigabekriterien-store.md` — Store-Release-Checkliste.
- `docs/store-texte.md` — App Store/Play Store Listing-Texte.
- `docs/claude-code-uebergabe.md` — Wissensstand-Übergabe für eine neue
  Claude-Code-Session in diesem Ordner (Projektpfad ist neu, Session-
  Gedächtnis fängt hier ohne Vorgeschichte an).
- `docker/scripts/fail2ban-go-live-notes.md` — Fail2ban-Einrichtung,
  inkl. Cloudflare-`CF-Connecting-IP`-Nachtrag.
- `docs/drivers.one_FEATURES.md` — Kopie (Stand 27.08.2026) der
  Feature-Dokumentation; führende Quelle ist das Claude-Projektwissen im
  Begleit-Chat, nicht diese Datei.

## Stack-spezifisch

- `docker/`: Supabase self-hosted, Docker Compose. Lokaler Stack läuft unter
  Compose-Projektname `driversone` (via `COMPOSE_PROJECT_NAME` in
  `docker/.env`, nicht im Compose-File geändert) — bewusst getrennt vom alten
  Entwicklungsordner, der unter `supabase` lief.
- `web/`: Next.js, eigener npm-Workspace (nicht Teil eines Monorepo-
  Workspace), eigene `web/supabase/migrations/`.
- `mobile/`: Expo/EAS. `.easignore` am Repo-Root ist Pflicht — ohne sie
  archiviert `eas build` auch `docker/` und `web/` mit.
