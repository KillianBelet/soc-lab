#!/usr/bin/env bash
# Relie le CrowdSec de la VM au serveur central (LAPI) du poste, avec des certificats.
# Lancé depuis le poste par crowdsec/raccorder-vm.sh, qui envoie les certificats sur l'entrée standard.
# Au moindre problème, la VM reprend ses réglages d'avant.
set -euo pipefail

conf=/etc/crowdsec
ssl="$conf/ssl"
identifiants="$conf/local_api_credentials.yaml"
reglages="$conf/config.yaml.local"
pare_feu="$conf/bouncers/crowdsec-firewall-bouncer.yaml.local"
marque="# Géré par soc-lab : raccordement au serveur central"

if [ "$(id -u)" -ne 0 ]; then
  echo "À lancer avec sudo, dans la VM cible." >&2
  exit 1
fi
if ! grep -q '^VERSION_ID="24.04"' /etc/os-release || grep -qi microsoft /proc/version; then
  echo "Refus : ce script est prévu pour la VM Ubuntu 24.04, pas pour le poste WSL." >&2
  exit 1
fi
if [ ! -d "$conf/bouncers" ] || ! command -v cscli >/dev/null; then
  echo "Lancer d'abord installer-crowdsec.sh puis installer-pare-feu.sh." >&2
  exit 1
fi
for fichier in "$reglages" "$pare_feu"; do
  if [ -e "$fichier" ] && ! grep -qF "$marque" "$fichier"; then
    echo "Refus : $fichier existe déjà et ne vient pas de ce script." >&2
    exit 1
  fi
done

echo "1. Certificats de la VM"
if [ -t 0 ]; then
  echo "Certificats absents : lancer crowdsec/raccorder-vm.sh sur le poste." >&2
  exit 1
fi
recus="$(mktemp -d)"
sauvegarde="$(mktemp -d)"
trap 'rm -rf "$recus" "$sauvegarde"' EXIT
tar -C "$recus" -xf - --no-same-owner
for fichier in ca.pem agent.pem agent-key.pem pare-feu.pem pare-feu-key.pem; do
  if [ ! -s "$recus/$fichier" ]; then
    echo "Fichier manquant : $fichier. Lancer crowdsec/preparer.sh sur le poste." >&2
    exit 1
  fi
done

for fichier in "$identifiants" "$reglages" "$pare_feu"; do
  if [ -e "$fichier" ]; then cp -p "$fichier" "$sauvegarde/"; fi
done
revenir() {
  for fichier in "$identifiants" "$reglages" "$pare_feu"; do
    if [ -e "$sauvegarde/$(basename "$fichier")" ]; then
      cp -p "$sauvegarde/$(basename "$fichier")" "$fichier"
    else
      rm -f "$fichier"
    fi
  done
  systemctl restart crowdsec crowdsec-firewall-bouncer || true
  echo "$1" >&2
  echo "La VM a repris ses réglages d'avant." >&2
  exit 1
}

install -d -m 700 "$ssl"
install -m 600 "$recus"/{ca,agent,agent-key,pare-feu,pare-feu-key}.pem "$ssl/"

# Le serveur central tourne sur le poste, qui est la passerelle de la VM.
serveur="$(ip route show default | awk '{print $3; exit}')"
adresse="https://$serveur:8080/"

echo "2. CrowdSec : la VM envoie ses alertes à $adresse"
(umask 077 && cat >"$identifiants" <<FIN
url: $adresse
ca_cert_path: $ssl/ca.pem
cert_path: $ssl/agent.pem
key_path: $ssl/agent-key.pem
FIN
)
cat >"$reglages" <<FIN
$marque
# La VM observe et signale. Le poste décide : pas de serveur ici.
api:
  server:
    enable: false
FIN
cscli lapi status || revenir "Le serveur central ne répond pas, ou refuse le certificat."

# La VM n'a plus sa propre liste d'autorisation : celle du serveur central compte désormais.
# Sans elle, un ban de l'adresse du poste couperait « multipass exec ».
central() {
  curl -s -m 10 --cacert "$ssl/ca.pem" --cert "$ssl/agent.pem" --key "$ssl/agent-key.pem" \
    -A "crowdsec/raccordement" "$@"
}
jeton="$(central -H 'Content-Type: application/json' -d '{"scenarios":[]}' "${adresse}v1/watchers/login" |
  sed -n 's/.*"token":"\([^"]*\)".*/\1/p')"
grep -q '"allowlisted":true' <<<"$(echo "header = \"Authorization: Bearer $jeton\"" |
  central -K - "${adresse}v1/allowlists/check/$serveur")" ||
  revenir "L'adresse du poste ($serveur) n'est pas autorisée sur le serveur central : lancer crowdsec/raccorder-vm.sh."

echo "3. Pare-feu : la VM applique les décisions du serveur central"
(umask 077 && cat >"$pare_feu" <<FIN
$marque
api_url: $adresse
api_key: ""
ca_cert_path: $ssl/ca.pem
cert_path: $ssl/pare-feu.pem
key_path: $ssl/pare-feu-key.pem
FIN
)
systemctl restart crowdsec || revenir "CrowdSec ne démarre pas : voir « journalctl -u crowdsec »."
systemctl restart crowdsec-firewall-bouncer || revenir "Le pare-feu ne démarre pas."
sleep 5
systemctl is-active --quiet crowdsec || revenir "CrowdSec s'est arrêté : voir « journalctl -u crowdsec »."
systemctl is-active --quiet crowdsec-firewall-bouncer || revenir "Le pare-feu s'est arrêté."
echo "Raccordement réussi."
