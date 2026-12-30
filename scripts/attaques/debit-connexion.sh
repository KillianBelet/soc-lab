#!/usr/bin/env bash
# Limitation de débit : huit essais de connexion à la suite, avec un mauvais mot de passe.
# 401 = mauvais mot de passe, 429 = trop d'essais. Lab uniquement.
set -euo pipefail
cd "$(dirname "$0")/../../crowdsec"

# shellcheck disable=SC2016
docker compose --profile attaque run --rm -T attaquant sh -c '
web=http://web
essai() {
  nom=$1; shift
  code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 "$@") || true
  printf "%-45s %s\n" "$nom" "$code"
}
connexion() {
  essai "$1" -H "Content-Type: application/json" \
    -d "{\"email\":\"victime@lab.example\",\"password\":\"essai$2\"}" $web/rest/user/login
}
echo "Adresse utilisée : $(hostname -i)"
for i in 1 2 3 4 5 6 7 8; do connexion "Connexion, essai $i" "$i"; done
essai "Accueil du site, juste après" $web/
echo "Attente de 15 secondes..."
sleep 15
connexion "Connexion, nouvel essai" 9
'
