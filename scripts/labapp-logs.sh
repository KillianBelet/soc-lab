#!/usr/bin/env bash
# Simule les journaux d'authentification JSON de l'application fictive « labapp ».
#
# Usage :
#   labapp-logs.sh normal                      connexions ordinaires, une seule erreur de frappe
#   labapp-logs.sh oubli IP                    5 erreurs de mot de passe, puis une connexion réussie
#   labapp-logs.sh bruteforce IP               10 échecs depuis la même IP
#   labapp-logs.sh bruteforce-puis-succes IP   10 échecs, puis une connexion réussie
#
# IP doit venir d'une plage de documentation (RFC 5737), par exemple 203.0.113.7.
# Fichier écrit : /var/log/labapp/auth.log, ou la valeur de LABAPP_LOG.
set -euo pipefail

LOG="${LABAPP_LOG:-/var/log/labapp/auth.log}"

usage() {
  echo "Usage : $0 normal | oubli IP | bruteforce IP | bruteforce-puis-succes IP" >&2
  exit 1
}

verifier_ip() {
  if [[ ! ${1:-} =~ ^(192\.0\.2|198\.51\.100|203\.0\.113)\.[0-9]{1,3}$ ]] || ((10#${1##*.} > 255)); then
    echo "Refus : « ${1:-} » n'est pas dans une plage de documentation (ex. 203.0.113.7)." >&2
    exit 1
  fi
}

# evenement TYPE UTILISATEUR IP
evenement() {
  printf '{"time":"%s","app":"labapp","event":"%s","user":"%s","src_ip":"%s"}\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" "$2" "$3" >>"$LOG"
}

# echecs NOMBRE IP
echecs() {
  for ((i = 0; i < $1; i++)); do
    evenement login_failed claire "$2"
    sleep 0.2
  done
}

mode="${1:-}"
case "$mode" in
  normal) ;;
  oubli | bruteforce | bruteforce-puis-succes) verifier_ip "${2:-}" ;;
  *) usage ;;
esac

mkdir -p "$(dirname "$LOG")"

case "$mode" in
  normal)
    evenement login_success claire 198.51.100.10
    evenement login_failed karim 198.51.100.20
    evenement login_success karim 198.51.100.20
    evenement login_success lea 198.51.100.30
    ;;
  oubli)
    echecs 5 "$2"
    evenement login_success claire "$2"
    ;;
  bruteforce)
    echecs 10 "$2"
    ;;
  bruteforce-puis-succes)
    echecs 10 "$2"
    evenement login_success claire "$2"
    ;;
esac

echo "Écrit dans $LOG :"
tail -n 3 "$LOG"
