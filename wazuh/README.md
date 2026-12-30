# wazuh/

Wazuh **4.14.11** : indexeur, serveur, tableau de bord, agents.

| Dossier | Contenu | Module |
| --- | --- | --- |
| `compose.yaml` | Point d'entrée : le fichier officiel de Wazuh, puis nos réglages | W1 |
| `config/` | Réglages du serveur et des groupes d'agents, relus à chaque démarrage | W1 |
| `docker/` | Nos réglages par-dessus wazuh-docker 4.14.11, préparation et vérification | W1 |
| `decoders/` | Décodeurs maison (`labapp`, JSON CrowdSec) | W2 |
| `rules/` | Règles maison, identifiants à partir de 100500 | W2, W4 |
| `cdb/` | Listes CDB (IP d'administration, IP connues) | W2 |
| `sca/` | Politiques SCA maison | W3 |
| `active-response/` | Scripts de réponse active | W4 |
| `integrations/` | Intégrations `custom-*` (webhook, etc.) | W4 |

## Installer

Prérequis : `sysctl vm.max_map_count` doit valoir au moins 262144, sinon l'indexeur ne démarre pas.

```bash
bash wazuh/docker/preparer.sh                    # une seule fois
docker compose -f wazuh/compose.yaml up -d       # puis attendre une à deux minutes
bash wazuh/docker/verifier.sh
```

Tableau de bord : <https://localhost:8443>, compte `admin`, mot de passe `INDEXER_PASSWORD` du fichier `wazuh/.env`. Le navigateur affiche un avertissement : le certificat est signé par nous, pas par une autorité connue.

`preparer.sh` télécharge les fichiers officiels dans `docker/officiel/`, tire les mots de passe au hasard et crée les certificats. Rien de tout cela n'est versionné.

## Les trois conteneurs

| Conteneur | Rôle | Port sur le poste |
| --- | --- | --- |
| `wazuh.manager` | le serveur : reçoit les journaux, applique les règles, crée les alertes | 1514 et 1515 (agents), 55000 (API) |
| `wazuh.indexer` | la base de données des alertes | 9200 |
| `wazuh.dashboard` | la page web | 8443 |

## Ce que le lab change à la version officielle

| Réglage | Officiel | Ici |
| --- | --- | --- |
| Mots de passe | publics, les mêmes pour tous | tirés au hasard, dans `wazuh/.env` |
| Comptes de démonstration (`readall`, `logstash`...) | présents | retirés |
| Ports | ouverts sur toutes les interfaces | `127.0.0.1` seulement |
| Port 514 (syslog) | ouvert | retiré, inutilisé |
| Démarrage avec Docker | toujours | à la demande |

## Ouvrir 1514 et 1515 à la VM

```bash
multipass exec cible -- ip route show default    # l'adresse du poste suit le mot « via »
```

Mettre cette adresse dans `ADRESSE_AGENTS` (fichier `wazuh/.env`), puis relancer `up -d`. Les deux ports écoutent alors sur le réseau privé de la VM, et toujours sur `127.0.0.1`, par où passe la VM Windows.

Démarrer la VM avant Wazuh : si cette adresse n'existe pas encore, Docker refuse de démarrer le serveur (`cannot assign requested address`).

## Brancher une machine

Un **agent** est un petit programme installé sur la machine à surveiller. Il s'inscrit une fois (port 1515), reçoit sa propre clé, puis envoie ses journaux chiffrés (port 1514).

L'inscription demande un mot de passe, `INSCRIPTION_PASSWORD` dans `wazuh/.env`. Sans lui, le serveur répond `Invalid password`. Les scripts sont dans `cible/` : [Linux](../cible/README.md#installer-lagent-wazuh) et [Windows](../cible/windows.md).

Chaque machine appartient à un groupe, qui reçoit ses réglages du serveur : `config/groupes/<groupe>/agent.conf`. `linux-lab` est vide pour l'instant, `windows-lab` demande la lecture du journal de Sysmon. Une inscription dans un groupe inconnu est refusée.

```bash
docker compose -f wazuh/compose.yaml exec wazuh.manager /var/ossec/bin/agent_control -l
```

Attendu : `cible` et `windows`, `Active`.

## À savoir

- **Mémoire** : environ 2,6 Go au repos, sans agent, mesurés le 30 décembre 2026. Arrêter la pile avec `docker compose -f wazuh/compose.yaml stop`.
- **Changer un mot de passe dans `.env` ne suffit pas** : l'indexeur a enregistré le sien au premier démarrage. Dans ce lab, le plus simple est de tout recréer.
- **Tout recréer** efface les alertes : `docker compose -f wazuh/compose.yaml down -v`, puis `sudo rm -rf wazuh/docker/officiel wazuh/.env`, puis `preparer.sh`.

## Plages d'identifiants des règles maison

Voir [ADR 0002](../docs/adr/0002-plage-identifiants-regles-wazuh.md).

| Plage | Usage |
| --- | --- |
| 100500 à 100503 | Application `labapp` |
| 100510, 100511 | Corrélation |
| 100520, 100521 | Listes CDB |
| 100530 à 100539 | Alertes CrowdSec |
| 100540 et suivants | Commandes surveillées |

## Preuves attendues

Chaque règle est accompagnée d'un cas de test pour `wazuh-logtest` (entrée, règle attendue, niveau, technique MITRE).

## Statut

Pile installée, VM Linux et Windows branchées. Décodeurs et règles à venir.
