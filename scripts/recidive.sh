#!/usr/bin/env bash
# Simule une force brute SSH contre le CrowdSec du poste, pour voir la durée du ban s'allonger à chaque récidive.
# Usage : scripts/recidive.sh IP
# Exemple : scripts/recidive.sh 203.0.113.77
# Aucun trafic n'est envoyé : le script donne à lire à CrowdSec un faux journal SSH, daté de maintenant.
set -euo pipefail

ip="${1:-}"
if [[ ! "$ip" =~ ^(192\.0\.2|198\.51\.100|203\.0\.113)\.[0-9]{1,3}$ ]]; then
  echo "usage : $0 IP (plages de documentation : 192.0.2.x, 198.51.100.x, 203.0.113.x)" >&2
  exit 2
fi

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
pile=(docker compose -f "$racine/crowdsec/compose.yaml")

echo "8 mots de passe SSH refusés pour $ip..."
for i in $(seq 8); do
  echo "$(date -u '+%b %e %H:%M:%S') cible sshd[$((4000 + i))]: Failed password for root from $ip port $((50000 + i)) ssh2"
done | "${pile[@]}" exec -T crowdsec sh -c '
  cat >/tmp/recidive.log
  crowdsec -no-api -dsn file:///tmp/recidive.log -type syslog >/tmp/recidive-crowdsec.log 2>&1 ||
    { cat /tmp/recidive-crowdsec.log >&2; exit 1; }
  rm -f /tmp/recidive.log
'

"${pile[@]}" exec -T crowdsec cscli decisions list --ip "$ip"
