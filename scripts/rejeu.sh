#!/usr/bin/env bash
# Rejoue un ancien journal dans un CrowdSec jetable, pour savoir après coup s'il contient une attaque.
# Usage : scripts/rejeu.sh [--en-direct] TYPE FICHIER
# Exemple : scripts/rejeu.sh nginx /tmp/rejeu/access.log
# --en-direct : lit le journal comme s'il s'écrivait maintenant, pour montrer l'erreur à éviter.
# Le CrowdSec du lab n'est pas touché : les alertes restent dans le conteneur, effacé à la fin.
set -euo pipefail

IMAGE="crowdsecurity/crowdsec:v1.8.3"

mode=rejeu
if [ "${1:-}" = "--en-direct" ]; then
  mode=direct
  shift
fi
if [ "$#" -ne 2 ] || [ ! -r "$2" ]; then
  echo "usage : $0 [--en-direct] TYPE FICHIER (type : nginx, syslog, labapp...)" >&2
  exit 2
fi

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
journal="$(realpath "$2")"

# shellcheck disable=SC2016  # variables lues dans le conteneur
docker run --rm -e TYPE="$1" -e MODE="$mode" \
  -v "$journal:/rejeu/journal.log:ro" \
  -v "$racine/crowdsec:/maison:ro" \
  --entrypoint bash "$IMAGE" -c '
    set -euo pipefail
    journaux=/tmp/details.log
    trap "cat $journaux >&2" ERR

    cp -r /staging/etc/crowdsec /etc/crowdsec
    cp -r /staging/var/lib/crowdsec/data/. /var/lib/crowdsec/data/

    echo "Installation des détections nginx et SSH..."
    cscli hub update >>"$journaux" 2>&1
    cscli collections install crowdsecurity/linux crowdsecurity/nginx >>"$journaux" 2>&1
    cp /maison/parsers/s01-parse/*.yaml /etc/crowdsec/parsers/s01-parse/
    cp /maison/scenarios/*.yaml /etc/crowdsec/scenarios/
    cscli machines add rejeu --auto --force >>"$journaux" 2>&1

    # Un LAPI local reçoit les alertes. -no-capi coupe les échanges avec CrowdSec.
    crowdsec -no-cs -no-capi >/tmp/lapi.log 2>&1 &
    for _ in $(seq 30); do
      if cscli lapi status >/dev/null 2>&1; then break; fi
      sleep 1
    done
    cscli lapi status >>"$journaux" 2>&1

    lignes="$(wc -l </rejeu/journal.log)"
    if [ "$MODE" = direct ]; then
      echo "Lecture en direct de $lignes lignes de type $TYPE..."
      touch /tmp/direct.log
      rm -rf /etc/crowdsec/acquis.d
      printf "filenames: [/tmp/direct.log]\nlabels: {type: %s}\n" "$TYPE" >/etc/crowdsec/acquis.yaml
      crowdsec -no-api -no-capi >/tmp/direct-crowdsec.log 2>&1 &
      sleep 8
      cat /rejeu/journal.log >>/tmp/direct.log
      sleep 5
    else
      echo "Rejeu de $lignes lignes de type $TYPE..."
      crowdsec -no-api -no-capi -type "$TYPE" -dsn file:///rejeu/journal.log >>"$journaux" 2>&1
    fi

    cscli alerts list
    cscli decisions list'
