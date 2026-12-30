#!/usr/bin/env bash
# Visite normale de Juice Shop, sans aucune attaque : toute alerte du WAF est un faux positif.
# Part du conteneur attaquant, car le poste est dans l'allowlist et le WAF ne lui dit rien.
set -euo pipefail
cd "$(dirname "$0")/../crowdsec"

# shellcheck disable=SC2016
docker compose --profile attaque run --rm -T attaquant sh -c '
web=http://web
json="Content-Type: application/json"
email="visiteur$(date +%s)@lab.example"
essai() {
  nom=$1; shift
  code=$(curl -s -o /tmp/reponse -w "%{http_code}" --max-time 10 "$@") || true
  printf "%-45s %s\n" "$nom" "$code"
}
# Valeur du premier champ demandé dans la dernière réponse JSON.
champ() { sed -n "s/.*\"$1\":\"\{0,1\}\([^\",}]*\).*/\1/p" /tmp/reponse; }

echo "Adresse utilisée : $(hostname -i)"
essai "1. Accueil du site" $web/
if [ "$code" != 200 ]; then
  echo "Le site ne répond pas 200 : adresse déjà bannie, ou site pas encore prêt." >&2
  exit 1
fi
essai "2. Inscription" -H "$json" $web/api/Users/ \
  -d "{\"email\":\"$email\",\"password\":\"Ete 2026; ok?\",\"passwordRepeat\":\"Ete 2026; ok?\"}"
essai "3. Connexion" -H "$json" $web/rest/user/login \
  -d "{\"email\":\"$email\",\"password\":\"Ete 2026; ok?\"}"
jeton=$(champ token)
panier=$(champ bid)
essai "4. Recherche : orange juice" -G --data-urlencode "q=orange juice" $web/rest/products/search
essai "5. Ajout au panier" -H "$json" -H "Authorization: Bearer $jeton" $web/api/BasketItems/ \
  -d "{\"ProductId\":1,\"BasketId\":\"$panier\",\"quantity\":1}"

# Juice Shop parle en continu avec le navigateur par /socket.io/ : on fait pareil.
essai "6. Ouverture du canal en continu" "$web/socket.io/?EIO=4&transport=polling"
sid=$(champ sid)
for i in 1 2 3 4 5 6; do
  message=3
  if [ "$i" = 1 ]; then message=40; fi
  essai "   message $i du navigateur" -H "Content-Type: text/plain;charset=UTF-8" -d "$message" \
    "$web/socket.io/?EIO=4&transport=polling&sid=$sid"
done
sleep 5
essai "7. Accueil du site, 5 secondes plus tard" $web/
'
