#!/usr/bin/env bash
# Force brute SSH contre la VM cible, depuis un attaquant isolé à l'intérieur de la VM.
# À lancer dans la VM : sudo bash ssh-bf.sh attaque | essai | nettoyer
#   attaque    se trompe de compte jusqu'à être bloqué (40 essais au plus)
#   essai      une seule tentative, pour savoir si l'attaquant est bloqué
#   nettoyer   supprime l'attaquant
# L'attaquant a sa propre adresse : le bannir ne coupe pas l'accès du poste à la VM.
set -euo pipefail

ESPACE="attaquant"
IP_ATTAQUANT="198.51.100.66"
IP_VM="198.51.100.1"

# shellcheck source=scripts/lib/guard.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/guard.sh"

if [ "$(id -u)" -ne 0 ]; then
  echo "À lancer avec sudo, dans la VM cible." >&2
  exit 1
fi
if grep -qi microsoft /proc/version; then
  echo "Refus : ce script est prévu pour la VM cible, pas pour le poste WSL." >&2
  exit 1
fi

cible="$(hostname -I | awk '{print $1}')"
assert_lab_target "$cible" || exit 1

preparer() {
  if [ -e "/run/netns/$ESPACE" ]; then return; fi
  ip netns add "$ESPACE"
  ip link add vers-attaquant type veth peer name eth0 netns "$ESPACE"
  ip addr add "$IP_VM/24" dev vers-attaquant
  ip link set vers-attaquant up
  ip -n "$ESPACE" addr add "$IP_ATTAQUANT/24" dev eth0
  ip -n "$ESPACE" link set eth0 up
  ip -n "$ESPACE" route add default via "$IP_VM"
}

# Retourne 0 si SSH répond, 1 si la connexion n'aboutit pas.
essayer() {
  local sortie
  sortie="$(ip netns exec "$ESPACE" ssh -o BatchMode=yes -o ConnectTimeout=3 \
    -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
    "intrus@$cible" true 2>&1)" || true
  grep -q 'Permission denied' <<<"$sortie"
}

case "${1:-}" in
  attaque)
    preparer
    for i in $(seq 40); do
      if essayer; then
        echo "$(date +%T) essai $i : SSH répond, accès refusé"
      else
        echo "$(date +%T) essai $i : plus de réponse, l'attaquant est bloqué"
        exit 0
      fi
      sleep 0.5
    done
    echo "40 essais sans blocage." >&2
    exit 1
    ;;
  essai)
    preparer
    if essayer; then echo "SSH répond à $IP_ATTAQUANT"; else echo "SSH ne répond pas à $IP_ATTAQUANT : bloqué"; fi
    ;;
  nettoyer)
    ip netns del "$ESPACE" 2>/dev/null || true
    echo "Attaquant supprimé."
    ;;
  *)
    echo "usage : $0 attaque | essai | nettoyer" >&2
    exit 2
    ;;
esac
