#!/usr/bin/env bash
# Code auf urbown-prod bringen, ohne GitHub-Zugang auf dem Server (Muster drivers.one, Deploy-Keys sind in der
# Organisation gesperrt). Läuft auf Marcs PC (Git Bash), überträgt den gepushten Stand von main als git bundle mit
# SHA-256-Prüfung über Tailscale-SSH nach /mnt/data/urbown und spult dort nur vor (fast-forward).
# Gitignorierte Dateien auf dem Server (docker/.env, web/.env.production) bleiben unberührt.
#
#   bash docker/scripts/deploy-push.sh               Erstinstallation und Updates (NUR nach Freigabe Marc)
#   DEPLOY_DRY=1 bash docker/scripts/deploy-push.sh  nur prüfen und Bundle bauen, nichts übertragen (lokal testbar)
#   DEPLOY_HOST=<tailnet-name> …                     anderer Host
# Danach auf dem Server: cd /mnt/data/urbown/docker && sh scripts/build-web.sh (Runbook docs/produktions-deployment.md)
set -euo pipefail

HOST="${DEPLOY_HOST:-urbown-prod}"
DIR=/mnt/data/urbown
BRANCH=main

cd "$(git rev-parse --show-toplevel)"
if [ -n "$(git status --porcelain)" ]; then
  echo "Abbruch: Arbeitsverzeichnis nicht sauber (erst committen und pushen)." >&2
  exit 1
fi
git fetch -q origin "$BRANCH"
if [ "$(git branch --show-current)" != "$BRANCH" ] || [ "$(git rev-parse HEAD)" != "$(git rev-parse "origin/$BRANCH")" ]; then
  echo "Abbruch: Nur der gepushte Stand von $BRANCH wird ausgeliefert (HEAD = origin/$BRANCH)." >&2
  exit 1
fi
COMMIT="$(git rev-parse HEAD)"

TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
git bundle create -q "$TMP" "$BRANCH"
SUM="$(sha256sum "$TMP" | cut -d' ' -f1)"
echo "Bundle $BRANCH @ ${COMMIT:0:7}, $(du -k "$TMP" | cut -f1) KB, SHA-256 ${SUM:0:12}…"

if [ -n "${DEPLOY_DRY:-}" ]; then
  git bundle verify -q "$TMP" >/dev/null && echo "Probelauf: Bundle gültig, nichts übertragen."
  exit 0
fi

tailscale ssh "ubuntu@$HOST" "cat > /tmp/urbown.bundle" < "$TMP"
tailscale ssh "ubuntu@$HOST" "set -e
  echo '$SUM  /tmp/urbown.bundle' | sha256sum -c --quiet
  git bundle list-heads /tmp/urbown.bundle | grep -qx '[0-9a-f]* refs/heads/$BRANCH'
  if [ ! -d $DIR/.git ]; then
    git clone -q -b $BRANCH /tmp/urbown.bundle $DIR
  else
    cd $DIR
    git fetch -q /tmp/urbown.bundle $BRANCH:refs/remotes/bundle/$BRANCH
    git merge -q --ff-only refs/remotes/bundle/$BRANCH
  fi
  cd $DIR
  test \"\$(git rev-parse HEAD)\" = $COMMIT
  test -z \"\$(git status --porcelain --untracked-files=no)\"
  rm -f /tmp/urbown.bundle
  echo \"Server auf $COMMIT (\$(git log -1 --format=%s | cut -c1-70))\""
