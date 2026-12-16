#!/usr/bin/env bash
# Garde-fou : refuse toute cible hors du lab (boucle locale ou réseau privé).
#
# Usage, depuis un script offensif :
#   source "$(dirname "${BASH_SOURCE[0]}")/lib/guard.sh"
#   assert_lab_target "$cible" || exit 1
#
# Ce fichier est destiné à être sourcé : il ne modifie pas les options du shell appelant.

# Retourne 0 si l'argument est une adresse IPv4 de boucle locale ou privée (RFC 1918).
is_lab_ipv4() {
  local ip=${1:-} a b c d octet
  [[ $ip =~ ^([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})$ ]] || return 1
  a=${BASH_REMATCH[1]}
  b=${BASH_REMATCH[2]}
  c=${BASH_REMATCH[3]}
  d=${BASH_REMATCH[4]}
  for octet in "$a" "$b" "$c" "$d"; do
    ((10#$octet <= 255)) || return 1
  done
  ((10#$a == 127)) && return 0
  ((10#$a == 10)) && return 0
  ((10#$a == 192 && 10#$b == 168)) && return 0
  ((10#$a == 172 && 10#$b >= 16 && 10#$b <= 31)) && return 0
  return 1
}

# Retourne 0 pour « localhost » ou une IPv4 du lab, 1 sinon (avec un message sur stderr).
assert_lab_target() {
  local target=${1:-}
  if [[ $target == localhost ]] || is_lab_ipv4 "$target"; then
    return 0
  fi
  echo "Refus : « ${target} » n'est pas une cible du lab (boucle locale ou réseau privé uniquement)." >&2
  return 1
}
