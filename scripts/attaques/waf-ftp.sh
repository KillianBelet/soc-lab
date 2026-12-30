#!/usr/bin/env bash
# Règle maison du pare-feu applicatif (WAF) : fichiers oubliés dans /ftp de Juice Shop.
# Sans la règle, les secrets sortent (200). Avec elle, seuls les fichiers publics passent. Lab uniquement.
set -euo pipefail
cd "$(dirname "$0")/../../crowdsec"

# shellcheck disable=SC2016
docker compose --profile attaque run --rm -T attaquant sh -c '
web=http://web
essai() {
  code=$(curl -s --path-as-is -o /tmp/reponse -w "%{http_code}" --max-time 10 "$web$2") || true
  printf "%-45s %s\n" "$1" "$code"
}
echo "Adresse utilisée : $(hostname -i)"
essai "1. Page normale" /
if [ "$code" != 200 ]; then
  echo "Le site ne répond pas 200 : adresse déjà bannie, ou site pas encore prêt." >&2
  exit 1
fi
echo "Public :"
essai "2. Liste des fichiers de /ftp" /ftp
essai "3. Conditions du site (legal.md)" /ftp/legal.md
echo "Secret :"
essai "4. Projets de rachat (acquisitions.md)" /ftp/acquisitions.md
if [ "$code" = 200 ]; then echo "   -> $(grep -m1 confidential /tmp/reponse)"; fi
essai "5. Coffre de mots de passe (.kdbx)" /ftp/incident-support.kdbx
if [ "$code" = 200 ]; then echo "   -> fichier de $(wc -c < /tmp/reponse) octets récupéré"; fi
# Le site refuse les .bak, mais « %2500.md » lui fait croire que le fichier finit par .md.
essai "6. Sauvegarde des bons de promo (.bak)" /ftp/coupons_2013.md.bak%2500.md
essai "7. La même, en majuscules" /FTP/coupons_2013.md.bak%2500.md
sleep 5
essai "8. Page normale, 5 secondes plus tard" /
'
