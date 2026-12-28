#!/usr/bin/env bash
# Teste les parseurs et scénarios maison avec « cscli hubtest », dans l'image Docker de CrowdSec.
# Si un parser.assert ou scenario.assert est absent ou vide, hubtest échoue et propose des assertions à relire.
set -euo pipefail

IMAGE="crowdsecurity/crowdsec:v1.8.3"
# Hub figé sur un commit : le test ne change pas si le Hub évolue.
HUB_COMMIT="5b742ae39dc717ea4408b5b82b397706a22d2e9e"

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
hub="$(mktemp -d)"
trap 'rm -rf "$hub"' EXIT

echo "Téléchargement du Hub CrowdSec (${HUB_COMMIT:0:7})..."
git -C "$hub" init -q
git -C "$hub" fetch -q --depth 1 https://github.com/crowdsecurity/hub.git "$HUB_COMMIT"
git -C "$hub" -c advice.detachedHead=false checkout -q FETCH_HEAD

# On garde les modèles de configuration du Hub, mais pas ses centaines de tests.
find "$hub/.tests" -mindepth 1 -maxdepth 1 -type d -exec rm -rf {} +

for etape in "$racine"/crowdsec/parsers/s0*/; do
  destination="$hub/parsers/$(basename "$etape")/killianbelet"
  mkdir -p "$destination"
  cp "$etape"*.yaml "$destination/"
done
mkdir -p "$hub/scenarios/killianbelet"
cp "$racine"/crowdsec/scenarios/*.yaml "$hub/scenarios/killianbelet/"
cp -R "$racine"/crowdsec/tests/hubtest/. "$hub/.tests/"

# L'image range sa configuration dans /staging, hubtest la cherche dans /etc/crowdsec.
# Le chown rend les fichiers à l'utilisateur, pour pouvoir supprimer le dossier temporaire.
# shellcheck disable=SC2016  # variables lues dans le conteneur
docker run --rm -v "$hub:/hub" -w /hub -e PROPRIETAIRE="$(id -u):$(id -g)" \
  --entrypoint sh "$IMAGE" -c '
    ln -s /staging/etc/crowdsec /etc/crowdsec
    cscli hubtest run --all --clean --report-success; rc=$?
    chown -R "$PROPRIETAIRE" /hub
    exit "$rc"'
