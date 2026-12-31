#!/usr/bin/env bash
# Prépare la pile CrowdSec : mots de passe, et certificats du lab.
# Usage : bash crowdsec/preparer.sh ADRESSE_DU_POSTE_VUE_PAR_LA_VM
# Exemple : bash crowdsec/preparer.sh 10.97.0.1
# Relancé, il garde les mots de passe et l'autorité existants, et refait les autres certificats.
set -euo pipefail

adresse="${1:-}"
ici="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
pki="$ici/pki"
secrets="$ici/.env"
jours=365

# shellcheck source=scripts/lib/guard.sh
source "$ici/../scripts/lib/guard.sh"
if [[ ! "$adresse" =~ ^[0-9]+(\.[0-9]+){3}$ ]]; then
  echo "Usage : bash crowdsec/preparer.sh ADRESSE_DU_POSTE_VUE_PAR_LA_VM" >&2
  exit 2
fi
# Le LAPI sera ouvert sur cette adresse : jamais sur une adresse publique.
assert_lab_target "$adresse"

umask 077
mkdir -p "$pki/autorite" "$pki/serveur" "$pki/cible"

echo "1. Réglages, dans crowdsec/.env"
touch "$secrets"
if [[ -n "$(tail -c 1 "$secrets")" ]]; then echo >>"$secrets"; fi # finit la dernière ligne
if ! grep -q '^BOUNCER_KEY_OPENRESTY=' "$secrets"; then
  echo "BOUNCER_KEY_OPENRESTY=$(openssl rand -hex 32)" >>"$secrets"
fi
if ! grep -q '^DB_PASSWORD=' "$secrets"; then
  echo "DB_PASSWORD=$(openssl rand -hex 32)" >>"$secrets"
fi
sed -i '/^ADRESSE_LAPI=/d' "$secrets"
echo "ADRESSE_LAPI=$adresse" >>"$secrets"

echo "2. Autorité du lab : elle signe les certificats, sa clé reste sur le poste"
if [[ ! -f "$pki/autorite/ca-key.pem" ]]; then
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 3650 \
    -subj "/O=soc-lab/CN=Autorite soc-lab" \
    -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign" \
    -keyout "$pki/autorite/ca-key.pem" -out "$pki/autorite/ca.pem" 2>/dev/null
fi

# certificat DOSSIER NOM SUJET USAGE [NOMS_DU_SERVEUR]
certificat() {
  local base="$pki/$1/$2" extensions
  extensions="basicConstraints=CA:FALSE"$'\n'"keyUsage=digitalSignature"$'\n'"extendedKeyUsage=$4"
  if [[ -n "${5:-}" ]]; then extensions+=$'\n'"subjectAltName=$5"; fi
  openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj "$3" \
    -keyout "$base-key.pem" 2>/dev/null |
    openssl x509 -req -days "$jours" -CA "$pki/autorite/ca.pem" -CAkey "$pki/autorite/ca-key.pem" \
      -extfile <(echo "$extensions") -out "$base.pem" 2>/dev/null
}

echo "3. Certificats, valables $jours jours"
# Le serveur : le certificat cite toutes les adresses par lesquelles on le joint.
certificat serveur serveur "/O=soc-lab/CN=lapi" serverAuth \
  "DNS:crowdsec,DNS:localhost,IP:127.0.0.1,IP:$adresse"
# La VM : l'OU dit au serveur ce que le porteur a le droit de faire.
certificat cible agent "/O=soc-lab/OU=agent-ou/CN=cible" clientAuth
certificat cible pare-feu "/O=soc-lab/OU=bouncer-ou/CN=pare-feu-cible" clientAuth
cp "$pki/autorite/ca.pem" "$pki/serveur/ca.pem"
cp "$pki/autorite/ca.pem" "$pki/cible/ca.pem"
# OpenResty n'accepte qu'une liste d'autorités : les publiques (pour le captcha), plus la nôtre.
cat /etc/ssl/certs/ca-certificates.crt "$pki/autorite/ca.pem" >"$pki/serveur/autorites.pem"
chmod 644 "$pki/serveur/autorites.pem"

echo "Prêt. Démarrer : docker compose -f crowdsec/compose.yaml up -d"
