#!/usr/bin/env bash
# Relie le CrowdSec de la VM cible à celui du poste, qui devient le serveur central.
# À lancer sur le poste, VM et pile CrowdSec démarrées : bash crowdsec/raccorder-vm.sh
# Peut être relancé sans risque, par exemple après un renouvellement des certificats.
set -euo pipefail

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$racine"
poste="$(sed -n 's/^ADRESSE_LAPI=//p' crowdsec/.env)"
central() { docker compose -f crowdsec/compose.yaml exec -T crowdsec cscli "$@"; }

if [ -z "$poste" ] || [ ! -s crowdsec/pki/cible/agent.pem ]; then
  echo "Lancer d'abord crowdsec/preparer.sh." >&2
  exit 1
fi
if ! central lapi status >/dev/null 2>&1; then
  echo "Le serveur central ne répond pas : docker compose -f crowdsec/compose.yaml up -d, puis attendre une minute." >&2
  exit 1
fi

echo "Sur le poste : autoriser l'adresse du poste, pour qu'un ban ne coupe jamais l'accès à la VM"
central allowlists inspect lab-admin >/dev/null 2>&1 ||
  central allowlists create lab-admin -d "Poste d'administration du lab"
grep -q 'is allowlisted' <<<"$(central allowlists check "$poste" 2>&1)" ||
  central allowlists add lab-admin "$poste" -d "poste, vu par la VM"

echo "Dans la VM :"
multipass exec cible -- mkdir -p soc-lab
multipass transfer -r cible cible:soc-lab/
# Les certificats passent par l'entrée standard : aucune copie ne reste dans le dossier de la VM.
tar -C crowdsec/pki/cible -cf - . |
  multipass exec cible -- sudo bash soc-lab/cible/raccorder-crowdsec.sh

# Seules deux colonnes utiles : le nom, et la façon de s'identifier (tls = certificat).
lister() { central "$1" list -o raw | awk -F, -v n="$2" 'NR > 1 {printf "  %-28s %s\n", $1, $n}'; }
echo
echo "Qui signale les attaques :"
lister machines 6
echo "Qui applique les bans :"
lister bouncers 7
