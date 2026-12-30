#!/usr/bin/env bash
# Exécuté dans le conteneur wazuh.manager : vérifie les réglages de chaque groupe, puis les met en place.
# Le serveur les envoie ensuite aux agents tout seul. Une erreur dans un seul fichier, et rien n'est changé.
set -euo pipefail

ossec=/var/ossec

for groupe in /lab/groupes/*/; do
  if ! "$ossec/bin/verify-agent-conf" -f "$groupe/agent.conf" >/tmp/verification 2>&1; then
    echo "Refus : erreur dans wazuh/config/groupes/$(basename "$groupe")/agent.conf" >&2
    grep -i error /tmp/verification >&2 || cat /tmp/verification >&2
    exit 1
  fi
done

for groupe in /lab/groupes/*/; do
  cible="$ossec/etc/shared/$(basename "$groupe")"
  mkdir -p "$cible"
  cp "$groupe/agent.conf" "$cible/agent.conf"
  chown -R wazuh:wazuh "$cible"
  chmod 770 "$cible"
  chmod 660 "$cible/agent.conf"
  echo "ok     $(basename "$groupe")"
done
