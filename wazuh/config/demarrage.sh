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

# 3. Groupes de machines : un dossier par groupe. Une erreur ne doit pas empêcher Wazuh de démarrer.
bash /lab/groupes.sh || echo "Réglages des groupes inchangés." >&2
