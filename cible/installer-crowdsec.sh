#!/usr/bin/env bash
# Installe nginx et CrowdSec sur la VM cible, avec les sources d'acquisition du dépôt.
# À lancer dans la VM : sudo bash installer-crowdsec.sh
set -euo pipefail

VERSION="1.8.3"
ICI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ "$(id -u)" -ne 0 ]; then
  echo "À lancer avec sudo, dans la VM cible." >&2
  exit 1
fi
if ! grep -q '^VERSION_ID="24.04"' /etc/os-release || grep -qi microsoft /proc/version; then
  echo "Refus : ce script est prévu pour la VM Ubuntu 24.04, pas pour le poste WSL." >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -y -q curl nginx

if [ ! -f /etc/apt/sources.list.d/crowdsec_crowdsec.list ]; then
  depot="$(mktemp)"
  curl -fsSL https://install.crowdsec.net -o "$depot"
  sh "$depot"
  rm -f "$depot"
  apt-get update -q
fi

paquet="$(apt-cache madison crowdsec | awk -v v="$VERSION" '!vu && ($3 == v || index($3, v "-") == 1) {print $3; vu = 1}')"
if [ -z "$paquet" ]; then
  echo "CrowdSec $VERSION introuvable dans les dépôts : vérifier « apt-cache madison crowdsec »." >&2
  exit 1
fi

# Les sources sont posées avant le paquet et la détection automatique est coupée :
# sinon elle crée ses propres fichiers et chaque ligne est lue deux fois.
install -d -m 755 /etc/crowdsec/acquis.d
install -m 644 "$ICI"/acquis.d/*.yaml /etc/crowdsec/acquis.d/
CROWDSEC_SETUP_UNATTENDED_DISABLE=1 apt-get install -y -q --allow-downgrades "crowdsec=$paquet"
apt-mark hold crowdsec

cscli collections install crowdsecurity/linux crowdsecurity/nginx
crowdsec -c /etc/crowdsec/config.yaml -t
systemctl restart crowdsec

cscli version 2>&1 | head -n 1
ls /etc/crowdsec/acquis.d/
