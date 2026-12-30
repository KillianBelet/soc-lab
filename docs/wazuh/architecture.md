# Carte du serveur Wazuh

Version : Wazuh 4.14.11 en Docker. Ce document sert à une chose : retrouver où un événement s'est perdu.

## Le trajet d'un échec SSH

```mermaid
flowchart TD
  A["VM cible : sshd refuse « intrus »"] --> B["journald garde la ligne"]
  B --> C["agent Wazuh : lit et chiffre"]
  C -->|"port 1514"| D["wazuh-remoted : reçoit"]
  D --> E["wazuh-analysisd : décode, applique les règles"]
  E -->|"règle 5710, niveau 5"| F[("alerts.json")]
  E -.->|"aucune règle, ou niveau sous 3"| G["rien n'est écrit"]
  F --> H["Filebeat : lit et envoie"]
  H -->|"port 9200"| I[("indexeur : wazuh-alerts-4.x-*")]
  I --> J["tableau de bord : port 8443"]
```

L'alerte existe donc à **deux endroits** : dans un fichier du serveur, puis dans l'indexeur. Filebeat n'est pas un programme de Wazuh : c'est le facteur entre les deux.

## Les programmes du serveur

```bash
docker compose -f wazuh/compose.yaml exec wazuh.manager /var/ossec/bin/wazuh-control status
```

| Programme | Rôle | S'il s'arrête |
| --- | --- | --- |
| `wazuh-authd` | inscrit les machines, port 1515 | aucune nouvelle machine ; les autres continuent |
| `wazuh-remoted` | reçoit les journaux des agents, port 1514 | les agents passent en `Disconnected` |
| `wazuh-analysisd` | décode, applique les règles, écrit les alertes | plus aucune alerte |
| `wazuh-db` | garde l'état des agents et des contrôles | informations sur les agents indisponibles |
| `wazuh-modulesd` | inventaire, vulnérabilités, bonnes pratiques (SCA) | ces contrôles s'arrêtent |
| `wazuh-syscheckd` | surveille les fichiers du serveur lui-même | plus de surveillance de ces fichiers |
| `wazuh-logcollector` | lit les journaux du serveur lui-même | plus de journaux du serveur |
| `wazuh-execd` | lance les réponses actives | plus de blocage automatique |
| `wazuh-monitord` | suit les agents déconnectés, range et compresse les journaux | plus de rangement quotidien |
| `wazuh-apid` | répond au tableau de bord, port 55000 | tableau de bord en erreur ; les alertes continuent |

Cinq sont à l'arrêt, et c'est normal : `clusterd` (plusieurs serveurs), `maild` (mails), `agentlessd` (machines sans agent), `integratord` (outils externes), `csyslogd` (envoi vers un autre syslog).

`filebeat` tourne aussi dans ce conteneur, mais `wazuh-control` ne l'affiche pas.

## Les fichiers importants

Dans `/var/ossec`, dans le conteneur `wazuh.manager`.

| Fichier ou dossier | Contenu | À sauvegarder |
| --- | --- | --- |
| `etc/ossec.conf` | réglages du serveur | non : refait à chaque démarrage depuis `wazuh/config/` |
| `etc/client.keys` | la clé de chaque agent, **secret** | **oui** : sans lui, tout réinscrire |
| `etc/authd.pass` | mot de passe d'inscription, **secret** | non : il vient de `wazuh/.env` |
| `etc/shared/<groupe>/` | réglages envoyés aux agents du groupe | non : ils viennent de `wazuh/config/groupes/` |
| `etc/rules/`, `etc/decoders/` | **nos** règles et décodeurs | oui, dans Git |
| `ruleset/` | règles et décodeurs de Wazuh | non : ne jamais y toucher, une mise à jour écrase tout |
| `logs/alerts/alerts.json` | les alertes du jour ; les jours passés sont rangés par année et par mois | **oui** |
| `logs/archives/archives.json` | tous les événements, même sans alerte | vide par défaut |
| `logs/ossec.log` | le journal de Wazuh lui-même : à lire en premier en cas de panne | non |

## Les index

L'indexeur range les données dans des **index**, comme des tiroirs étiquetés.

| Index | Contenu |
| --- | --- |
| `wazuh-alerts-4.x-AAAA.MM.JJ` | les alertes, un tiroir par jour |
| `wazuh-archives-4.x-*` | tous les événements ; absent, car les archives sont désactivées |
| `wazuh-monitoring-*` | agents connectés ou non au fil du temps |
| `wazuh-statistics-*` | charge du serveur |
| `wazuh-states-vulnerabilities-*` | failles connues, à cet instant |
| `wazuh-states-inventory-*` | logiciels, ports, comptes, à cet instant |

« Alertes » raconte ce qui s'est **passé**. « States » décrit ce qui **est**, et change avec la machine.

```bash
sed -n 's/^INDEXER_PASSWORD=\(.*\)/user = "admin:\1"/p' wazuh/.env |
  curl -sk -K - 'https://127.0.0.1:9200/_cat/indices/wazuh-*?v&h=index,docs.count,store.size&s=index'
```

## Où est l'alerte si l'indexeur est tombé ?

**Dans `alerts.json`. Rien n'est perdu.** Mesure du 30 décembre 2026 :

| Étape | `alerts.json` | Indexeur |
| --- | --- | --- |
| indexeur arrêté, un échec SSH | l'alerte est là | ne répond pas |
| indexeur redémarré | l'alerte est là | l'alerte arrive seule, en 25 secondes |

Filebeat retient où il s'est arrêté et reprend au retour. Pendant la panne, le tableau de bord répond « 500, Internal Server Error », même sur sa page d'accueil. Un tableau de bord vide ou en erreur ne veut donc pas dire « pas d'attaque ».

Refaire l'essai :

```bash
docker compose -f wazuh/compose.yaml stop wazuh.indexer
IP_VM=$(multipass info cible | awk '/IPv4/{print $2}')
ssh -o BatchMode=yes "panne@$IP_VM" true
sleep 5
docker compose -f wazuh/compose.yaml exec wazuh.manager grep -c '"srcuser":"panne"' /var/ossec/logs/alerts/alerts.json
docker compose -f wazuh/compose.yaml start wazuh.indexer
```

Attendu : au moins 1, puis l'alerte dans le tableau de bord après une à deux minutes.

## Pourquoi je ne vois pas l'événement brut ?

**Parce que Wazuh ne garde que les alertes.** Un événement sans règle, ou de niveau inférieur à 3, est lu puis oublié. C'est le cas de `whoami` sur la VM Windows.

Pour tout garder, régler `logall_json` à `yes` dans la section `global`. Vérifié : la ligne sans règle apparaît alors dans `archives.json`, et toujours pas dans `alerts.json`.

Ce réglage reste désactivé ici. Il écrit tout, donc le disque se remplit vite : à activer le temps d'une enquête ou de l'écriture d'une règle, puis à couper.

## Où chercher quand une alerte manque

Suivre le trajet, et s'arrêter au premier « non ».

| Question | Commande ou endroit |
| --- | --- |
| L'agent est-il actif ? | `agent_control -l` |
| L'agent lit-il ce journal ? | `ossec.conf` de l'agent, puis `agent.conf` de son groupe |
| Les programmes tournent-ils ? | `wazuh-control status`, puis `logs/ossec.log` |
| Une règle réagit-elle à cette ligne ? | `wazuh-logtest` : coller la ligne |
| L'alerte est-elle dans `alerts.json` ? | `grep` sur le serveur |
| L'alerte est-elle dans l'indexeur ? | la commande des index, ci-dessus |
| Un filtre la cache-t-il ? | étiquettes et période, en haut du tableau de bord |
