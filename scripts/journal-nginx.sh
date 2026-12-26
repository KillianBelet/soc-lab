#!/usr/bin/env bash
# Écrit sur la sortie standard un journal nginx fictif d'une journée (24 décembre 2026).
# Trois histoires s'y mélangent, avec des IP de documentation :
#   192.0.2.10     visiteuse normale : une page valide toutes les 30 minutes
#   198.51.100.20  collègue aux favoris périmés : 12 pages absentes, une par heure
#   203.0.113.7    attaquant : 12 pages absentes en 12 secondes, à 3 h 12
set -euo pipefail

ligne() { # heure ip chemin statut
  printf '%s - - [24/Dec/2026:%s +0100] "GET %s HTTP/1.1" %s 162 "-" "Mozilla/5.0"\n' "$2" "$1" "$3" "$4"
}

{
  for h in $(seq 0 23); do
    for m in 00 30; do
      ligne "$(printf '%02d:%s:05' "$h" "$m")" 192.0.2.10 "/produits/$h" 200
    done
  done
  for n in $(seq 1 12); do
    ligne "$(printf '%02d:15:00' $((n + 7)))" 198.51.100.20 "/ancienne-page-$n" 404
  done
  for n in $(seq 1 12); do
    ligne "$(printf '03:12:%02d' "$n")" 203.0.113.7 "/secret-$n" 404
  done
} | sort -t'[' -k2
