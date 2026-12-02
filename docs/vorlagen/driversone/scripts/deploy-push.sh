#!/usr/bin/env bash
# Code auf den Produktionsserver bringen, ohne GitHub-Zugang auf dem Server
# (Entscheid Marc, 19.10.2026: Deploy-Keys sind in der Organisation gesperrt).
# Läuft auf Marcs PC (Git Bash), überträgt den gepushten Stand von main als
# git bundle über Tailscale-SSH und spult das Repo auf dem Server vor
# (nur fast-forward). Gitignorierte Dateien auf dem Server (docker/.env,
# web/.env.production, Daten unter docker/volumes) bleiben unberührt.
#
# Usage: docker/scripts/deploy-push.sh            (Erstinstallation und Updates)
#        DEPLOY_HOST=<tailnet-name> docker/scripts/deploy-push.sh
# Danach auf dem Server die betroffenen Dienste neu starten bzw. bauen
# (docs/cx19-produktions-deployment.md, „Deploy-Weg“).
set -euo pipefail

HOST="${DEPLOY_HOST:-driversone-prod-zurich}"
DIR=/mnt/data/driversone
BRANCH=main

cd "$(git rev-parse --show-toplevel)"
if [ -n "$(git status --porcelain)" ]; then
  echo "Abbruch: Arbeitsverzeichnis nicht sauber (erst committen und pushen)." >&2
  exit 1
fi
git fetch -q origin "$BRANCH"
if [ "$(git rev-parse HEAD)" != "$(git rev-parse "origin/$BRANCH")" ] || [ "$(git branch --show-current)" != "$BRANCH" ]; then
  echo "Abbruch: Nur der gepushte Stand von $BRANCH wird ausgeliefert (HEAD = origin/$BRANCH)." >&2
  exit 1
fi
COMMIT="$(git rev-parse HEAD)"

TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
git bundle create -q "$TMP" "$BRANCH"
SUM="$(sha256sum "$TMP" | cut -d' ' -f1)"

tailscale ssh "ubuntu@$HOST" "cat > /tmp/driversone.bundle" < "$TMP"
tailscale ssh "ubuntu@$HOST" "set -e
  echo '$SUM  /tmp/driversone.bundle' | sha256sum -c --quiet
  git bundle list-heads /tmp/driversone.bundle | grep -qx '[0-9a-f]* refs/heads/$BRANCH'
  if [ ! -d $DIR/.git ]; then
    git clone -q -b $BRANCH /tmp/driversone.bundle $DIR
  else
    cd $DIR
    git fetch -q /tmp/driversone.bundle $BRANCH:refs/remotes/bundle/$BRANCH
    git merge -q --ff-only refs/remotes/bundle/$BRANCH
  fi
  cd $DIR
  test \"\$(git rev-parse HEAD)\" = $COMMIT
  test -z \"\$(git status --porcelain --untracked-files=no)\"
  rm -f /tmp/driversone.bundle
  echo \"Server auf $COMMIT (\$(git log -1 --format=%s | cut -c1-70))\""
