# cible/

Préparation de la VM cible **Ubuntu 24.04 LTS**. Pour la VM Windows : [windows.md](windows.md).

La VM héberge les services attaqués (`sshd`, `nginx`, `labapp`) et les agents de sécurité :

- CrowdSec en simple log processor, qui remonte ses alertes au LAPI en TLS ;
- bouncer pare-feu (nftables) alimenté par les décisions du LAPI ;
- agent Wazuh ;
- `auditd` pour la surveillance des commandes.

## Réseau

Réseau virtuel privé uniquement. Ports ouverts vers le poste hôte : 8080 (LAPI CrowdSec), 1514 et 1515 (Wazuh). Aucun port n'est redirigé vers l'extérieur.

## Installer CrowdSec et les sources d'acquisition

Depuis le poste, à la racine du dépôt :

```bash
multipass exec cible -- mkdir -p soc-lab
multipass transfer -r cible cible:soc-lab/
multipass exec cible -- sudo bash soc-lab/cible/installer-crowdsec.sh
```

Le script installe nginx et CrowdSec 1.8.3, copie `acquis.d/` dans `/etc/crowdsec/acquis.d/` et installe les collections `linux` et `nginx`. À ce stade, CrowdSec tourne seul, avec son propre LAPI.

| Fichier | Source | Type |
| --- | --- | --- |
| `acquis.d/ssh.yaml` | journald, unité `ssh.service` | `syslog` |
| `acquis.d/nginx.yaml` | fichiers `/var/log/nginx/access.log` et `error.log` | `nginx` |
| `acquis.d/labapp.yaml` | fichier `/var/log/labapp/auth.log` | `labapp` |

La détection automatique du paquet (`cscli setup unattended`) est désactivée : elle créerait `sshd.yaml` sur `/var/log/auth.log`, et les lignes SSH seraient lues deux fois.

## Vérifier

```bash
IP_VM=$(multipass info cible | awk '/IPv4/{print $2}')
for i in 1 2 3; do ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new "intrus@$IP_VM" true; done
curl -s -o /dev/null "http://$IP_VM/"; curl -s -o /dev/null "http://$IP_VM/absent"
multipass exec cible -- sudo cscli metrics show acquisition
multipass exec cible -- sudo cscli metrics show parsers
```

Attendu : des lignes lues et parsées pour `file:/var/log/nginx/access.log` et `journalctl:journalctl-_SYSTEMD_UNIT=ssh.service`. `error.log` n'apparaît que si nginx y écrit une erreur.

## Installer le pare-feu

CrowdSec décide, mais ne bloque rien seul. Sur la VM, c'est un composant (*bouncer*) qui applique les bans, avec le pare-feu `nftables` de Linux.

```bash
multipass exec cible -- mkdir -p soc-lab
multipass transfer -r cible cible:soc-lab/
multipass transfer -r scripts cible:soc-lab/
multipass exec cible -- sudo bash soc-lab/cible/installer-pare-feu.sh
```

Le script autorise d'abord l'adresse du poste dans l'allowlist `lab-admin`. Multipass pilote la VM par SSH : si le poste était banni, `multipass exec` ne répondrait plus.

Le pare-feu interroge CrowdSec toutes les 10 secondes (`update_frequency` dans `/etc/crowdsec/bouncers/crowdsec-firewall-bouncer.yaml`). Un ban ou un déblocage prend donc quelques secondes.

### Vérifier

```bash
multipass exec cible -- sudo bash soc-lab/scripts/attaques/ssh-bf.sh attaque
multipass exec cible -- sudo nft list set ip crowdsec crowdsec-blacklists-crowdsec
multipass exec cible -- sudo cscli decisions delete --ip 198.51.100.66
sleep 12
multipass exec cible -- sudo bash soc-lab/scripts/attaques/ssh-bf.sh essai
multipass exec cible -- sudo bash soc-lab/scripts/attaques/ssh-bf.sh nettoyer
```

Attendu : l'attaque finit par « plus de réponse, l'attaquant est bloqué », son adresse est dans la liste de `nftables`, puis SSH lui répond à nouveau après la suppression du ban.

L'attaquant est isolé **dans** la VM, avec sa propre adresse (`198.51.100.66`). Une attaque lancée depuis un conteneur du poste pourrait arriver avec l'adresse du poste, et le test bannirait l'administrateur au lieu de l'attaquant.

Éviter `nft list ruleset` : il affiche aussi les milliers d'adresses de la liste communautaire.

## Relier la VM au serveur central

Après l'installation de CrowdSec **et** du pare-feu, pile CrowdSec du poste démarrée ([`crowdsec/`](../crowdsec/README.md)) :

```bash
bash crowdsec/raccorder-vm.sh
```

La VM continue de lire ses journaux et de repérer les attaques. Mais c'est le poste qui décide, et la VM applique ses décisions. Au moindre problème, le script remet les réglages d'avant.

### Vérifier

```bash
multipass transfer -r scripts cible:soc-lab/
multipass exec cible -- sudo bash soc-lab/scripts/attaques/ssh-bf.sh attaque
docker compose -f crowdsec/compose.yaml exec crowdsec cscli decisions list
```

Attendu : l'attaque a eu lieu dans la VM, et l'adresse `198.51.100.66` est bannie **sur le poste**. Pour constater que le site la refuse aussi, le visiter avec cette adresse, puis avec une autre :

```bash
bash scripts/visiter-avec.sh 198.51.100.66 198.51.100.67
```

Attendu : `403` pour la première, `200` pour la seconde.

### À savoir

- **Si le poste est éteint, la VM n'est plus protégée contre les nouvelles attaques.** Les bans déjà reçus restent tant que le pare-feu tourne. Si la VM redémarre sans le poste, CrowdSec et le pare-feu attendent, sans bloquer. Ils repartent seuls, en une minute au plus après le retour du poste.
- `cscli machines`, `bouncers` et `allowlists` ne marchent plus dans la VM : les lancer sur le poste. `cscli decisions` et `cscli alerts` marchent des deux côtés.
- `installer-pare-feu.sh` s'utilise avant le raccordement, pas après.
- Une attaque web vue par la VM donne un ban, pas un captcha : un pare-feu ne sait pas afficher de page.

## Statut

Reste à venir : `auditd`.

## Installer l'agent Wazuh

Wazuh doit tourner sur le poste, avec `ADRESSE_AGENTS` renseignée : voir [`wazuh/README.md`](../wazuh/README.md).

```bash
multipass exec cible -- mkdir -p soc-lab
multipass transfer -r cible cible:soc-lab/
sed -n 's/^INSCRIPTION_PASSWORD=//p' wazuh/.env |
  multipass exec cible -- sudo bash soc-lab/cible/installer-agent-wazuh.sh
```

Attendu : `Inscription réussie`, puis l'agent `cible` actif dans le tableau de bord, groupes `linux-lab` et `web`.

- Le mot de passe passe par l'entrée standard : il n'est ni affiché, ni gardé dans l'historique. Il est effacé de la VM après l'inscription.
- La version est figée (`apt-mark hold`) : un agent plus récent que le serveur est refusé.
- Pour réinscrire la VM : retirer l'agent dans le tableau de bord, puis `sudo truncate -s 0 /var/ossec/etc/client.keys` dans la VM, et relancer le script.
