#!/usr/bin/env bash
# Crée les étiquettes et les jalons GitHub du dépôt (idempotent).
# Usage : scripts/gh-bootstrap.sh KillianBelet/soc-lab
# Prérequis : gh installé et authentifié (gh auth status).
set -euo pipefail

repo=${1:?usage: gh-bootstrap.sh <propriétaire/dépôt>}

milestones=(
  "C1. Socle CrowdSec"
  "C2. Collecte et parsing"
  "C3. Scénarios et décisions"
  "C4. Remédiation et WAF"
  "C5. Échelle et renseignement"
  "W1. Socle Wazuh"
  "W2. Collecte et règles"
  "W3. Surveillance des postes"
  "W4. Réponse et intégrations"
  "W5. Exploitation et conformité"
  "Bonus"
)

labels=(
  "crowdsec|0e8a16|Tâche CrowdSec"
  "wazuh|1d76db|Tâche Wazuh"
  "lab|5319e7|Mise en place du lab"
  "detection|d93f0b|Parseurs, scénarios, décodeurs, règles"
  "remediation|fbca04|Décisions, bouncers, active response"
  "waf|b60205|AppSec et correctifs virtuels"
  "docs|0075ca|Documentation et articles"
  "bonus|cfd3d7|Hors programme principal"
)

existing_milestones="$(gh api "repos/${repo}/milestones?state=all&per_page=100" --jq '.[].title')"

for title in "${milestones[@]}"; do
  if grep -Fxq -- "$title" <<<"$existing_milestones"; then
    echo "jalon existant : ${title}"
  else
    gh api "repos/${repo}/milestones" -f title="$title" >/dev/null
    echo "jalon créé     : ${title}"
  fi
done

for entry in "${labels[@]}"; do
  IFS='|' read -r name color description <<<"$entry"
  gh label create "$name" --repo "$repo" --color "$color" --description "$description" --force >/dev/null
  echo "étiquette      : ${name}"
done
