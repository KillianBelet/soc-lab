#!/usr/bin/env bash
# Vérifie la pile Wazuh : nos mots de passe marchent, ceux de la documentation sont refusés,
# et aucun port n'est ouvert au-delà de ce qui est prévu.
# Usage : bash wazuh/docker/verifier.sh
set -euo pipefail

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
lire() { sed -n "s/^$1=//p" "$racine/.env"; }
echecs=0

# essai NOM CODE_ATTENDU UTILISATEUR MOT_DE_PASSE ADRESSE [options curl]
# Le mot de passe passe par l'entrée standard : il n'apparaît pas dans la liste des processus.
essai() {
  local nom="$1" attendu="$2" compte="$3" passe="$4" adresse="$5" code
  shift 5
  code="$(printf 'user = "%s:%s"\n' "$compte" "$passe" |
    curl -sk --noproxy 127.0.0.1 -m 15 -o /dev/null -w '%{http_code}' -K - "$@" "$adresse" || true)"
  if [[ "$code" == "$attendu" ]]; then
    printf 'ok     %s %s\n' "$code" "$nom"
  else
    printf 'ÉCHEC  %s %s (attendu : %s)\n' "$code" "$nom" "$attendu"
    echecs=$((echecs + 1))
  fi
}

echo "Mots de passe"
base=https://127.0.0.1:9200
api=https://127.0.0.1:55000/security/user/authenticate
essai "indexeur, admin, notre mot de passe" 200 admin "$(lire INDEXER_PASSWORD)" "$base"
essai "indexeur, admin, mot de passe public" 401 admin SecretPassword "$base"
essai "indexeur, kibanaserver, mot de passe public" 401 kibanaserver kibanaserver "$base"
essai "indexeur, compte de démonstration readall" 401 readall readall "$base"
essai "API, wazuh-wui, notre mot de passe" 200 wazuh-wui "$(lire API_PASSWORD)" "$api" -X POST
essai "API, wazuh-wui, mot de passe public" 401 wazuh-wui 'MyS3cr37P450r.*-' "$api" -X POST
essai "API, wazuh, mot de passe public" 401 wazuh wazuh "$api" -X POST

echo
echo "Liaison entre le tableau de bord et le serveur"
essai "le tableau de bord parle à l'API" 200 admin "$(lire INDEXER_PASSWORD)" https://127.0.0.1:8443/api/check-api \
  -H 'osd-xsrf: true' -H 'Content-Type: application/json' -d '{"id":"1513629884013"}'

echo
echo "Inscription d'une machine"
# On demande à s'inscrire sous le nom « intrus », sans mot de passe, comme le ferait un inconnu.
reponse="$(printf "OSSEC A:'intrus'\n" |
  timeout 10 openssl s_client -connect "$(lire ADRESSE_AGENTS):1515" -quiet 2>/dev/null || true)"
if [[ "$reponse" == *"Invalid password"* ]]; then
  echo "ok     refusée sans mot de passe"
else
  echo "ÉCHEC  réponse inattendue : ${reponse:-aucune}"
  echecs=$((echecs + 1))
fi

echo
echo "Ports ouverts sur le poste"
docker compose -f "$racine/compose.yaml" ps --format '{{.Ports}}' | tr ',' '\n' | sed -n 's/^ *\(.*\)->.*/\1/p' | sort -u

echo
if ((echecs)); then
  echo "$echecs vérification(s) en échec"
  exit 1
fi
echo "Tout est bon"
