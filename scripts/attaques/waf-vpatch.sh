#!/usr/bin/env bash
# Pare-feu applicatif (WAF) : montre la différence entre une requête bloquée et une adresse bannie.
# Cinq requêtes depuis le conteneur attaquant vers le conteneur web. Lab uniquement.
set -euo pipefail
cd "$(dirname "$0")/../../crowdsec"

# Tout part du même conteneur : l'adresse de l'attaquant ne change pas d'une requête à l'autre.
# shellcheck disable=SC2016
docker compose --profile attaque run --rm -T attaquant sh -c '
essai() {
  code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 "http://web$2") || true
  printf "%-45s %s\n" "$1" "$code"
}
echo "Adresse utilisée : $(hostname -i)"
essai "1. Page normale" /
if [ "$code" != 200 ]; then
  echo "Le site ne répond pas 200 : adresse déjà bannie, ou site pas encore prêt." >&2
  exit 1
fi
essai "2. Attaque : lire le fichier secret .env" /.env
essai "3. Page normale, juste après" /
essai "4. Autre attaque : faille PHPUnit de 2017" /vendor/phpunit/phpunit/src/Util/PHP/eval-stdin.php
sleep 5
essai "5. Page normale, 5 secondes plus tard" /
'
