# Exporter les alertes en JSON pour Wazuh

Version : CrowdSec 1.8.3 en Docker. CrowdSec ajoute une ligne à un fichier pour chaque alerte. Wazuh lira ce fichier, comme n'importe quel journal.

```text
alerte -> profils -> notification file_wazuh -> alerts.json (volume cs-export) -> Wazuh, plus tard
```

## Ce qui est installé

| Élément | Fichier | Rôle |
| --- | --- | --- |
| Notification `file_wazuh` | `crowdsec/config/notifications/file.yaml` | écrit une ligne JSON par alerte |
| Profil `trace_wazuh` | `crowdsec/config/profiles.yaml` | envoie aussi les alertes sans sanction |
| Volume `cs-export` | `crowdsec/compose.yaml` | contient `alerts.json`, à partager avec Wazuh |
| Service `droits-export` | `crowdsec/compose.yaml` | donne le dossier au compte `nobody`, puis s'arrête |

## Vérifier

```bash
docker compose -f crowdsec/compose.yaml exec crowdsec cscli notifications test file_wazuh
docker compose -f crowdsec/compose.yaml exec crowdsec sh -c \
  "tail -n 1 /var/log/crowdsec-export/alerts.json | yq -p json -o yaml '.crowdsec.alert | pick([\"scenario\", \"source\", \"decisions\"])'"
```

Attendu : le scénario `test alert`, l'adresse `10.10.10.10` et une décision `ban`.

Mesure du 30 décembre 2026 : après la limite de débit, les règles WAF et une force brute SSH simulée, 7 alertes dans CrowdSec et 7 lignes dans le fichier.

## À savoir

- **Sans `droits-export`, CrowdSec ne démarre pas.** Il lance ses notifications avec le compte `nobody`, qui ne peut pas écrire dans un volume neuf (`permission denied`). Constaté.
- **Une ligne par alerte.** Wazuh lit ligne par ligne : un JSON étalé sur plusieurs lignes serait illisible pour lui.
- **Tout est rangé sous `crowdsec`**, car [Wazuh réserve certains noms](https://docs.crowdsec.net/docs/local_api/notification_plugins/file) de premier niveau.
- **Taille d'une ligne** : 5 Ko au plus dans nos mesures. Wazuh ignore les événements de plus de 64 Ko. Une alerte qui regroupe plus de cent requêtes pourrait dépasser.
- **Rotation** : à 10 Mo, le fichier est archivé et un nouveau commence. Trois archives sont gardées, sept jours au plus.
- **Le fichier contient des adresses IP et des requêtes.** Chez un client, ce sont des données personnelles : limiter l'accès et la durée de conservation.
