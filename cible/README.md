# cible/

Préparation de la VM cible **Ubuntu 24.04 LTS**.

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

Le script installe nginx et CrowdSec 1.8.3, copie `acquis.d/` dans `/etc/crowdsec/acquis.d/` et installe les collections `linux` et `nginx`. CrowdSec tourne seul pour l'instant, avec son propre LAPI.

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

## Statut

Reste à venir : bouncer pare-feu, agent Wazuh, `auditd`, raccordement au LAPI central.
