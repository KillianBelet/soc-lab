#!/usr/bin/env bash
# Scan nikto du lab (cible : conteneur web). Lab uniquement.
set -euo pipefail
cd "$(dirname "$0")/../../crowdsec"
docker compose --profile attaque run --rm attaquant nikto -ask no -h http://web
