#!/usr/bin/env bash
# Installe l'agent Wazuh sur la VM cible et l'inscrit dans le groupe linux-lab.
# À lancer depuis le poste, à la racine du dépôt : le mot de passe d'inscription arrive par l'entrée standard,
# il n'apparaît donc ni dans l'historique ni dans la liste des processus.
#   sed -n 's/^INSCRIPTION_PASSWORD=//p' wazuh/.env |
#     multipass exec cible -- sudo bash soc-lab/cible/installer-agent-wazuh.sh
set -euo pipefail

VERSION="4.14.11"
ossec=/var/ossec

if [ "$(id -u)" -ne 0 ]; then
  echo "À lancer avec sudo, dans la VM cible." >&2
  exit 1
fi
if ! grep -q '^VERSION_ID="24.04"' /etc/os-release || grep -qi microsoft /proc/version; then
  echo "Refus : ce script est prévu pour la VM Ubuntu 24.04, pas pour le poste WSL." >&2
  exit 1
fi
if [ -s "$ossec/etc/client.keys" ]; then
  echo "Cette machine est déjà inscrite. Rien à faire."
  exit 0
fi

mot_de_passe=""
[ -t 0 ] || IFS= read -r mot_de_passe || true
if [ -z "$mot_de_passe" ]; then
  echo "Mot de passe d'inscription absent : voir la commande en tête de ce script." >&2
  exit 1
fi

# Le serveur Wazuh tourne sur le poste, qui est la passerelle de la VM.
serveur="$(ip route show default | awk '{print $3; exit}')"
if ! timeout 5 bash -c "</dev/tcp/$serveur/1515" 2>/dev/null; then
  echo "Le port 1515 de $serveur ne répond pas : démarrer Wazuh et vérifier ADRESSE_AGENTS dans wazuh/.env." >&2
  exit 1
fi

echo "1. Dépôt de paquets Wazuh"
export DEBIAN_FRONTEND=noninteractive
apt-get update -q </dev/null
apt-get install -y -q curl gnupg </dev/null
curl -fsSL https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --dearmor --yes -o /usr/share/keyrings/wazuh.gpg
echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" \
  >/etc/apt/sources.list.d/wazuh.list
apt-get update -q </dev/null

echo "2. Agent $VERSION, inscrit auprès de $serveur"
export WAZUH_MANAGER="$serveur" WAZUH_AGENT_NAME="cible" WAZUH_AGENT_GROUP="linux-lab,web"
apt-get install -y -q "wazuh-agent=$VERSION-1" </dev/null
# Un agent plus récent que le serveur serait refusé : pas de mise à jour automatique.
apt-mark hold wazuh-agent
(umask 027 && printf '%s\n' "$mot_de_passe" >"$ossec/etc/authd.pass")
chown root:wazuh "$ossec/etc/authd.pass"
systemctl daemon-reload
systemctl enable wazuh-agent
systemctl restart wazuh-agent

echo "3. Attente de l'inscription"
for _ in $(seq 30); do
  [ -s "$ossec/etc/client.keys" ] && break
  sleep 2
done
# L'agent a maintenant sa propre clé : le mot de passe ne sert plus, on l'efface.
rm -f "$ossec/etc/authd.pass"
if [ ! -s "$ossec/etc/client.keys" ]; then
  echo "Inscription refusée :" >&2
  grep -i 'error' "$ossec/logs/ossec.log" | tail -3 >&2
  systemctl stop wazuh-agent
  exit 1
fi
echo "Inscription réussie. Numéro et nom : $(cut -d' ' -f1,2 "$ossec/etc/client.keys")"
