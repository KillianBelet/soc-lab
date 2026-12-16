# soc-lab

Laboratoire local pour pratiquer **CrowdSec** et **Wazuh** de bout en bout : collecte, parsing, détection, remédiation, corrélation et exploitation. Tout est reproductible depuis ce dépôt, sur une machine personnelle, sans service cloud payant.

> **Statut : en construction.** Les modules ci-dessous sont cochés au fur et à mesure qu'ils sont terminés et testés.

## Avertissement

Ce laboratoire contient une application volontairement vulnérable (OWASP Juice Shop) et rejoue des attaques. Il est conçu pour tourner **uniquement en local** :

- ne jamais exposer un service du lab sur Internet ;
- ne lancer les attaques que contre les machines du lab (voir `scripts/lib/guard.sh`) ;
- n'utiliser que des comptes et des données fictifs ;
- ne jamais versionner de clé ou de mot de passe : tout passe par un fichier `.env` ignoré par Git.

Voir aussi [SECURITY.md](SECURITY.md).

## Versions retenues

| Composant | Version | Remarque |
| --- | --- | --- |
| CrowdSec | 1.8.3 | Ne pas utiliser une version plus ancienne : des contournements du WAF et de l'authentification de la source HTTP y sont corrigés. |
| Wazuh | 4.14.11 | Wazuh 5.0 change l'architecture et ne reprend pas les règles 4.x : voir [ADR 0001](docs/adr/0001-versions-epinglees.md). |
| Machine cible | Ubuntu 24.04 LTS | VM de test. |
| Autres images | épinglées par étiquette dans les `compose.yaml` | Juice Shop, OpenResty, PostgreSQL, Prometheus, Grafana. |

## Architecture

```mermaid
flowchart LR
  subgraph Poste["Poste : WSL2 et Docker"]
    ATK["Attaquant : nikto, hydra, nuclei"]
    OR["OpenResty + composant de remédiation"] --> JS["Juice Shop"]
    CS["CrowdSec : LAPI et WAF"]
    WZ["Wazuh : indexeur, serveur, tableau de bord"]
  end
  subgraph VM["VM cible Ubuntu 24.04"]
    SVC["sshd, nginx, labapp"]
    CSA["CrowdSec : log processor"]
    FW["Bouncer pare-feu nftables"]
    AG["Agent Wazuh"]
  end
  ATK -->|"scans, injections"| OR
  ATK -->|"force brute SSH"| SVC
  OR <-->|"décisions et WAF"| CS
  CSA -->|"alertes"| CS
  FW -->|"décisions"| CS
  CS -->|"alertes JSON"| WZ
  AG --> WZ
```

Le détail (ports, flux, application de test `labapp`) est dans [docs/architecture.md](docs/architecture.md).

## Modules

### CrowdSec

- [ ] **C1. Socle** : moteur, LAPI, bouncer OpenResty, premier scan bloqué
- [ ] **C2. Collecte et parsing** : sources d'acquisition, parseur et tests hubtest pour `labapp`
- [ ] **C3. Scénarios et décisions** : scénarios maison, profils, listes d'autorisation
- [ ] **C4. Remédiation et WAF** : bouncer pare-feu, règles AppSec, correctif virtuel
- [ ] **C5. Échelle et renseignement** : plusieurs moteurs en TLS, PostgreSQL, métriques Prometheus et Grafana, CTI

### Wazuh

- [ ] **W1. Socle** : indexeur, serveur, tableau de bord, agents et groupes
- [ ] **W2. Collecte et règles** : décodeurs, règles 100500 et suivantes, listes CDB, MITRE ATT&CK
- [ ] **W3. Surveillance des postes** : FIM, SCA, inventaire, vulnérabilités, YARA
- [ ] **W4. Réponse et intégrations** : active response, intégrations, alertes CrowdSec dans Wazuh
- [ ] **W5. Exploitation et conformité** : API, rôles, SSO, sauvegardes, rapport d'incident

## Arborescence

| Dossier | Contenu |
| --- | --- |
| [`crowdsec/`](crowdsec/README.md) | `compose.yaml`, configuration, parseurs, scénarios, AppSec, tests hubtest |
| [`wazuh/`](wazuh/README.md) | Surcharge de wazuh-docker 4.14.11, règles, décodeurs, listes CDB, politiques SCA, scripts d'active response et d'intégration |
| [`cible/`](cible/README.md) | Préparation de la VM cible |
| [`scripts/`](scripts/README.md) | Générateur de journaux `labapp`, attaques rejouables, exports |
| [`docs/`](docs/README.md) | Architecture, notes techniques, décisions d'architecture (ADR), modèle de rapport d'incident |
| `.github/` | Modèles de tickets et de demandes de fusion, intégration continue |

## Prérequis

- Une machine avec **16 Go de RAM** conseillés : la pile Wazuh à elle seule demande 6 à 8 Go.
- Docker (avec WSL2 sous Windows) et Docker Compose.
- Un hyperviseur pour la VM cible Ubuntu 24.04.
- Un accès Internet sortant pour les images, les paquets et le Hub CrowdSec.

## Démarrage

```bash
cp .env.example .env
# Renseigner les valeurs : openssl rand -base64 24
```

Le démarrage de chaque pile est décrit dans le `README.md` de son dossier, à mesure que les modules sont réalisés.

## Contribuer

Le flux de travail est décrit dans [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence

[MIT](LICENSE)
