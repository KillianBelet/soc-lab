#!/usr/bin/env bash
# Teste les règles maison du pare-feu applicatif avec « cscli hubtest --appsec ».
# Un site vide, protégé par OpenResty et CrowdSec, reçoit les requêtes de crowdsec/tests/appsec/.
set -euo pipefail

IMAGE="crowdsecurity/crowdsec:v1.8.3"
# Même image que le service « web » du lab.
OPENRESTY="crowdsecurity/openresty@sha256:bdf79665afd1b535d03486c56d6f60a116ed903d2df1f4d52a9ab996cdbf27cf"
# Hub figé sur un commit : le test ne change pas si le Hub évolue.
HUB_COMMIT="5b742ae39dc717ea4408b5b82b397706a22d2e9e"
# Nuclei envoie les requêtes : même version que les tests officiels du Hub.
NUCLEI_VERSION="3.1.7"
NUCLEI_SHA256="898399d8d8dfc0aee2cb7d4955912ad0c428dcfa72b4c29fe4fd93adc84df3cc"

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
travail="$(mktemp -d)"
hub="$travail/hub"
site="appsectest-$$"
trap 'docker rm -f "$site" >/dev/null 2>&1 || true; rm -rf "$travail"' EXIT

echo "Téléchargement du Hub CrowdSec (${HUB_COMMIT:0:7}) et de Nuclei ${NUCLEI_VERSION}..."
git init -q "$hub"
git -C "$hub" fetch -q --depth 1 https://github.com/crowdsecurity/hub.git "$HUB_COMMIT"
git -C "$hub" -c advice.detachedHead=false checkout -q FETCH_HEAD
curl -fsSL -o "$travail/nuclei.zip" \
  "https://github.com/projectdiscovery/nuclei/releases/download/v${NUCLEI_VERSION}/nuclei_${NUCLEI_VERSION}_linux_amd64.zip"
echo "${NUCLEI_SHA256}  $travail/nuclei.zip" | sha256sum --check --quiet
python3 -m zipfile -e "$travail/nuclei.zip" "$travail/nuclei"
chmod +x "$travail/nuclei/nuclei"

# On garde les modèles de configuration du Hub, mais pas ses centaines de tests.
find "$hub/.appsec-tests" -mindepth 1 -maxdepth 1 -type d -exec rm -rf {} +
# Le modèle ne charge que les règles « crowdsecurity/* » : on lui fait charger les nôtres.
sed -i 's|crowdsecurity/\*|killianbelet/*|' "$hub/.appsec-tests/template_appsec-profile.yaml"
mkdir -p "$hub/appsec-rules/killianbelet"
cp "$racine"/crowdsec/appsec-rules/*.yaml "$hub/appsec-rules/killianbelet/"
cp -R "$racine"/crowdsec/tests/appsec/. "$hub/.appsec-tests/"

# Le site vide : toute requête que le pare-feu laisse passer reçoit 404.
# Pas de « return 404 » ici : nginx répondrait avant d'avoir consulté le pare-feu.
printf 'server {\n  listen 7822;\n  location / { root /site-vide; }\n}\n' > "$travail/site.conf"
docker run -d --name "$site" -v "$travail/site.conf:/etc/nginx/conf.d/default.conf:ro" \
  -e API_URL=http://127.0.0.1:8181 -e API_KEY=this_is_a_bad_password \
  -e APPSEC_URL=http://127.0.0.1:4241 "$OPENRESTY" >/dev/null

# Le conteneur de test partage le réseau du site : ils se parlent par 127.0.0.1, sans port ouvert sur le poste.
# shellcheck disable=SC2016  # variables lues dans le conteneur
docker run --rm --network "container:$site" -v "$hub:/hub" -w /hub -e PROPRIETAIRE="$(id -u):$(id -g)" \
  -v "$travail/nuclei/nuclei:/usr/local/bin/nuclei:ro" --entrypoint sh "$IMAGE" -c '
    ln -s /staging/etc/crowdsec /etc/crowdsec
    cscli hubtest run --all --appsec --clean --report-success; rc=$?
    chown -R "$PROPRIETAIRE" /hub
    exit "$rc"'
