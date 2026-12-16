# cible/

Préparation de la VM cible **Ubuntu 24.04 LTS**.

La VM héberge les services attaqués (`sshd`, `nginx`, `labapp`) et les agents de sécurité :

- CrowdSec en simple log processor, qui remonte ses alertes au LAPI en TLS ;
- bouncer pare-feu (nftables) alimenté par les décisions du LAPI ;
- agent Wazuh ;
- `auditd` pour la surveillance des commandes.

## Réseau

Réseau virtuel privé uniquement. Ports ouverts vers le poste hôte : 8080 (LAPI CrowdSec), 1514 et 1515 (Wazuh). Aucun port n'est redirigé vers l'extérieur.

## Statut

Contenu à venir (scripts de préparation et vérifications).
