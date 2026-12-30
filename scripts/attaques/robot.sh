#!/usr/bin/env bash
# Détection de robots : un client sans navigateur (curl) face à la page de vérification.
# Vise la seconde entrée du site, web-robots. Lab uniquement.
set -euo pipefail
cd "$(dirname "$0")/../../crowdsec"

# shellcheck disable=SC2016
docker compose --profile attaque run --rm -T attaquant sh -c '
site=http://web-robots
# Le code est 200 dans les deux cas : il faut lire la page pour savoir ce qui a été reçu.
visite() {
  code=$(curl -s -o /tmp/reponse -w "%{http_code}" --max-time 10 "$site$1") || true
  if [ "$code" = 403 ]; then recu="refusé, adresse bannie"
  elif grep -q "CrowdSec Challenge" /tmp/reponse; then recu="page de vérification"
  elif [ "$code" = 200 ]; then recu="vrai contenu"
  else recu="autre réponse"; fi
}
essai() { visite "$2"; printf "%-45s %s  %s\n" "$1" "$code" "$recu"; }
echo "Adresse utilisée : $(hostname -i)"
essai "1. Accueil du site" /
essai "2. Liste des produits" /api/Products
essai "3. robots.txt, ouvert à tous" /robots.txt
echo "4. Le robot insiste : 12 demandes de plus"
for i in 1 2 3 4 5 6 7 8 9 10 11 12; do visite /; done
sleep 5
essai "5. Accueil, 5 secondes plus tard" /
'
