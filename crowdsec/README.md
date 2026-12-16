# crowdsec/

CrowdSec **1.8.3** : moteur de sécurité (log processor, LAPI, AppSec), bouncers et tests.

| Dossier ou fichier | Contenu | Module |
| --- | --- | --- |
| `compose.yaml` | Pile : CrowdSec, OpenResty, Juice Shop, PostgreSQL, Prometheus, Grafana (images épinglées) | C1, C5 |
| `config/acquis.d/` | Sources d'acquisition (fichiers, journald, syslog, HTTP) | C2 |
| `config/profiles.yaml` | Profils de décision (durées, récidive, notifications) | C3 |
| `config/notifications/` | Notifications (fichier JSON lu par l'agent Wazuh, HTTP) | W4 |
| `parsers/` | Parseurs maison (`labapp`), étapes s00, s01, s02 | C2 |
| `scenarios/` | Scénarios maison (`labapp-bf`, `labapp-bf-success`, …) | C3 |
| `appsec/` | Configurations et règles AppSec (WAF, correctif virtuel) | C4 |
| `tests/hubtest/` | Tests hubtest des parseurs et scénarios | C2, C3 |

## Preuves attendues

Chaque module ajoute ici la commande de vérification et sa sortie attendue (par exemple `cscli explain`, `cscli hubtest run`, `cscli alerts list`, `cscli decisions list`).

## Statut

Dossiers prêts, contenu à venir.
