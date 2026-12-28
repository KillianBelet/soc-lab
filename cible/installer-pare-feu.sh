#!/usr/bin/env bash
# Installe le composant pare-feu de CrowdSec sur la VM cible : il applique les décisions avec nftables.
# À lancer dans la VM, après installer-crowdsec.sh : sudo bash installer-pare-feu.sh
set -euo pipefail

VERSION="0.0.38"
PAQUET="crowdsec-firewall-bouncer-nftables"

if [ "$(id -u)" -ne 0 ]; then
  echo "À lancer avec sudo, dans la VM cible." >&2
  exit 1
fi
if ! grep -q '^VERSION_ID="24.04"' /etc/os-release || grep -qi microsoft /proc/version; then
  echo "Refus : ce script est prévu pour la VM Ubuntu 24.04, pas pour le poste WSL." >&2
  exit 1
fi
if ! cscli lapi status >/dev/null 2>&1; then
  echo "CrowdSec ne répond pas : lancer d'abord installer-crowdsec.sh." >&2
  exit 1
fi

# Multipass pilote la VM par SSH. Bannir l'adresse du poste couperait l'accès à la VM :
# elle est autorisée avant l'installation du pare-feu.
postes="$(ss -Htn state established '( sport = :22 )' | awk '{sub(/:[0-9]+$/, "", $4); gsub(/[][]|::ffff:/, "", $4); print $4}' | sort -u)"
if [ -z "$postes" ]; then
  echo "Adresse du poste introuvable : lancer ce script avec « multipass exec »." >&2
  exit 1
fi
cscli allowlists inspect lab-admin >/dev/null 2>&1 ||
  cscli allowlists create lab-admin -d "Poste d'administration du lab"
for ip in $postes; do
  grep -q 'is allowlisted' <<<"$(cscli allowlists check "$ip")" ||
    cscli allowlists add lab-admin "$ip" -d "poste, vu par la VM"
  echo "Adresse du poste autorisée : $ip"
done

export DEBIAN_FRONTEND=noninteractive
apt-get update -q
version="$(apt-cache madison "$PAQUET" | awk -v v="$VERSION" '!vu && ($3 == v || index($3, v "-") == 1) {print $3; vu = 1}')"
if [ -z "$version" ]; then
  echo "$PAQUET $VERSION introuvable. Versions proposées :" >&2
  apt-cache madison "$PAQUET" >&2
  exit 1
fi
apt-get install -y -q --allow-downgrades "$PAQUET=$version"
apt-mark hold "$PAQUET"
systemctl enable --now crowdsec-firewall-bouncer
if ! systemctl is-active --quiet crowdsec-firewall-bouncer; then
  echo "Le pare-feu n'a pas démarré : voir « journalctl -u crowdsec-firewall-bouncer »." >&2
  exit 1
fi

cscli bouncers list
