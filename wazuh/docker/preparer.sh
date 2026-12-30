#!/usr/bin/env bash
# Prépare la pile Wazuh : fichiers officiels, mots de passe au hasard, certificats.
# Usage : bash wazuh/docker/preparer.sh
# À lancer une seule fois. Relancé, il garde les mots de passe et les certificats existants.
set -euo pipefail

version=4.14.11
commit=5eb6bcd01bd1b231f391d20634a3e34b443090e2  # commit attendu pour l'étiquette v4.14.11
ici="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
officiel="$ici/officiel"
config="$officiel/single-node/config"
secrets="$ici/../.env"
image="wazuh/wazuh-indexer:$version"

echo "1. Fichiers officiels de Wazuh $version"
if [[ ! -d "$officiel" ]]; then
  git -c advice.detachedHead=false clone --quiet --depth 1 --branch "v$version" \
    https://github.com/wazuh/wazuh-docker.git "$officiel"
fi
if [[ "$(git -C "$officiel" rev-parse HEAD)" != "$commit" ]]; then
  echo "Refus : $officiel ne contient pas la version attendue." >&2
  exit 1
fi

echo "2. Mots de passe, dans wazuh/.env"
# L'API de Wazuh exige une majuscule, une minuscule, un chiffre et un symbole.
nouveau() { echo "Lab1.$(openssl rand -hex 16)"; }
if [[ ! -f "$secrets" ]]; then
  (
    umask 077
    cat >"$secrets" <<FIN
# Compte admin : celui du tableau de bord
INDEXER_PASSWORD=$(nouveau)
# Compte interne kibanaserver : le tableau de bord lit l'indexeur
DASHBOARD_PASSWORD=$(nouveau)
# Compte interne wazuh-wui : le tableau de bord interroge le serveur
API_PASSWORD=$(nouveau)
# Adresse du poste vue par la VM. 127.0.0.1 = aucun agent extérieur.
ADRESSE_AGENTS=127.0.0.1
FIN
  )
fi
if ! grep -q '^INSCRIPTION_PASSWORD=' "$secrets"; then
  cat >>"$secrets" <<FIN
# Mot de passe demandé aux machines qui s'inscrivent (port 1515)
INSCRIPTION_PASSWORD=$(nouveau)
FIN
fi
lire() { sed -n "s/^$1=//p" "$secrets"; }

echo "3. Comptes de l'indexeur"
empreinte() {
  MOT_DE_PASSE="$1" docker run --rm -e MOT_DE_PASSE -e OPENSEARCH_JAVA_HOME=/usr/share/wazuh-indexer/jdk \
    --entrypoint bash "$image" /usr/share/wazuh-indexer/plugins/opensearch-security/tools/hash.sh -env MOT_DE_PASSE |
    grep '^[$]2'
}
# Seuls les deux comptes utiles : les comptes de démonstration ont des mots de passe publics.
if [[ ! -f "$config/wazuh_indexer/internal_users.lab.yml" ]]; then
  admin="$(empreinte "$(lire INDEXER_PASSWORD)")"
  tableau="$(empreinte "$(lire DASHBOARD_PASSWORD)")"
  cat >"$config/wazuh_indexer/internal_users.lab.yml" <<FIN
---
_meta:
  type: "internalusers"
  config_version: 2
admin:
  hash: "$admin"
  reserved: true
  backend_roles:
    - "admin"
kibanaserver:
  hash: "$tableau"
  reserved: true
FIN
fi
# Garder l'identifiant 1513629884013 : sans lui, le conteneur croit le fichier vide
# et ajoute une seconde section « hosts », ce qui casse le tableau de bord.
cat >"$config/wazuh_dashboard/wazuh.lab.yml" <<FIN
hosts:
  - 1513629884013:
      url: "https://wazuh.manager"
      port: 55000
      username: wazuh-wui
      password: "$(lire API_PASSWORD)"
      run_as: true
FIN

echo "4. Certificats, pour chiffrer les échanges entre les trois conteneurs"
if [[ ! -f "$officiel/.certificats-prets" ]]; then
  docker compose -f "$officiel/single-node/generate-indexer-certs.yml" run --rm generator
  touch "$officiel/.certificats-prets"
fi

echo "Prêt. Démarrer : docker compose -f wazuh/compose.yaml up -d"
