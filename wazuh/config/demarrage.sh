#!/usr/bin/env bash
# Exécuté dans le conteneur wazuh.manager à chaque démarrage, juste avant Wazuh.
# Ajoute les réglages du lab à la configuration officielle.
set -euo pipefail

ossec=/var/ossec

# 1. Réglages du serveur. Ceux du démarrage précédent sont retirés d'abord, pour ne pas les empiler.
sed -i '/REGLAGES-DU-LAB/,$d' "$ossec/etc/ossec.conf"
cat /lab/ossec.lab.conf >>"$ossec/etc/ossec.conf"

# 2. Mot de passe demandé aux machines qui s'inscrivent
(umask 027 && printf '%s\n' "$INSCRIPTION_PASSWORD" >"$ossec/etc/authd.pass")
chown root:wazuh "$ossec/etc/authd.pass"

# 3. Groupes de machines : un dossier par groupe
for groupe in /lab/groupes/*/; do
  cible="$ossec/etc/shared/$(basename "$groupe")"
  mkdir -p "$cible"
  cp "$groupe/agent.conf" "$cible/agent.conf"
  chown -R wazuh:wazuh "$cible"
  chmod 770 "$cible"
  chmod 660 "$cible/agent.conf"
done
