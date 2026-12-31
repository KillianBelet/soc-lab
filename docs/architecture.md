# Architecture du lab

## Topologie

```mermaid
flowchart LR
  subgraph Poste["Poste : WSL2 et Docker"]
    ATK["Attaquant : nikto, hydra, nuclei"]
    OR["OpenResty + composant de remédiation"] --> JS["Juice Shop"]
    CS["CrowdSec : LAPI et WAF"]
    PG[("PostgreSQL")]
    PR["Prometheus et Grafana"]
    WZ["Wazuh : indexeur, serveur, tableau de bord"]
  end
  subgraph VM["VM cible Ubuntu 24.04"]
    SVC["sshd, nginx, labapp"]
    CSA["CrowdSec : log processor"]
    FW["Bouncer pare-feu nftables"]
    AG["Agent Wazuh"]
  end
  WIN["VM Windows 11 (option) : agent Wazuh et Sysmon"]
  ATK -->|"scans, injections"| OR
  ATK -->|"force brute SSH"| SVC
  OR <-->|"décisions et WAF"| CS
  CS --- PG
  CSA -->|"alertes en TLS"| CS
  FW -->|"décisions"| CS
  CS -->|"métriques"| PR
  CS -->|"alertes JSON"| WZ
  AG -->|"1514 et 1515"| WZ
  WIN --> WZ
```

## Un serveur central, deux capteurs

```mermaid
sequenceDiagram
  participant A as Attaquant
  participant VM as VM : CrowdSec
  participant P as Poste : LAPI
  participant FW as VM : pare-feu
  participant W as Poste : OpenResty
  A->>VM: force brute SSH
  VM->>P: alerte (certificat agent-ou)
  Note over P: le profil décide : ban 4 h
  FW->>P: quoi de neuf ? (toutes les 10 s, certificat bouncer-ou)
  P-->>FW: bannir cette adresse
  A-xFW: SSH ne répond plus
  A->>W: visite le site
  W->>P: cette adresse est-elle bannie ?
  P-->>W: oui
  W-->>A: 403
```

Chaque machine repère les attaques avec ses propres scénarios. Seul le poste décide de la sanction, avec `crowdsec/config/profiles.yaml`. Les échanges sont chiffrés, et une machine sans certificat signé par l'autorité du lab est refusée.

## Principes

- **Local uniquement.** Interfaces web sur `127.0.0.1`. Les ports dont la VM a besoin (8080 pour le LAPI CrowdSec, 1514 et 1515 pour Wazuh) sont ouverts au seul sous-réseau virtuel.
- **Un fil rouge : `labapp`.** Application fictive dont les journaux d'authentification, au format JSON, sont simulés par `scripts/labapp-logs.sh`. Ils servent à écrire le parseur et les scénarios CrowdSec, puis les décodeurs et les règles Wazuh, afin de comparer les deux approches sur les mêmes événements.
- **Adresses d'attaque simulées** : plages de documentation `192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`.
- **Flux CrowdSec vers Wazuh** : notification JSON écrite dans un fichier, lue par l'agent Wazuh, décodée puis corrélée par des règles 10053x.

## Mémoire

16 Go de RAM conseillés. La pile Wazuh demande 6 à 8 Go à elle seule : arrêter Grafana et Juice Shop quand on travaille sur Wazuh si nécessaire.
