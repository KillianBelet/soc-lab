#!/usr/bin/env bash
# Visite le site du lab en se présentant avec une adresse choisie, pour voir si elle est bannie.
# Usage, sur le poste : bash scripts/visiter-avec.sh 198.51.100.66 [autre adresse...]
# L'adresse doit être entre 198.51.100.20 et .254, dans une plage réservée à la documentation.
# Un réseau Docker temporaire est créé, puis supprimé.
set -euo pipefail

reseau="soc-lab-visite"
site="crowdsec-web-1"
ip_site="198.51.100.10"

if [ $# -eq 0 ]; then
  echo "Usage : $0 198.51.100.66 [autre adresse...]" >&2
  exit 2
fi
for ip in "$@"; do
  if [[ ! $ip =~ ^198\.51\.100\.([0-9]{2,3})$ ]] || ((10#${BASH_REMATCH[1]} < 20 || 10#${BASH_REMATCH[1]} > 254)); then
    echo "Refus : « $ip » n'est pas entre 198.51.100.20 et 198.51.100.254." >&2
    exit 1
  fi
done
image="$(docker inspect -f '{{.Config.Image}}' "$site")"

nettoyer() {
  docker network disconnect "$reseau" "$site" >/dev/null 2>&1 || true
  docker network rm "$reseau" >/dev/null 2>&1 || true
}
trap nettoyer EXIT
nettoyer
docker network create --subnet 198.51.100.0/24 "$reseau" >/dev/null
docker network connect --ip "$ip_site" "$reseau" "$site"

for ip in "$@"; do
  code="$(docker run --rm --network "$reseau" --ip "$ip" --entrypoint curl "$image" \
    -s -m 10 -o /dev/null -w '%{http_code}' "http://$ip_site/" || true)"
  case "$code" in
    200) echo "$ip : $code, le site répond" ;;
    403) echo "$ip : $code, refusé" ;;
    *) echo "$ip : ${code:-aucune réponse}, inattendu" ;;
  esac
done
