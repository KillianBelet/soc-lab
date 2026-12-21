# Carte de CrowdSec : fichiers et commandes cscli

Version : CrowdSec 1.8.3 en Docker. Config dans le volume `cs-config` monté sur `/etc/crowdsec`, données dans `cs-data` (`/var/lib/crowdsec/data`).

## Fichiers de `/etc/crowdsec`

| Fichier ou dossier | Rôle | Lu par |
|---|---|---|
| `config.yaml` | Configuration principale (chemins, API, base, Prometheus). Surcharger dans `config.yaml.local`, pas ici | les deux |
| `config.yaml.local` | Surcharges locales, conservées aux mises à jour (à créer au besoin) | les deux |
| `acquis.yaml` | Sources de logs par défaut | log processor |
| `acquis.d/` | Nos sources (ici `web.yaml` : docker, conteneur `crowdsec-web-1`, type nginx) | log processor |
| `profiles.yaml` | Que faire d'une alerte : durée du ban, notifications | LAPI |
| `local_api_credentials.yaml` | Identifiants du log processor auprès du LAPI (secret) | log processor |
| `online_api_credentials.yaml` | Identifiants auprès de la Central API CrowdSec (secret) | LAPI |
| `console.yaml` | Options de la Console en ligne | LAPI |
| `simulation.yaml` | Scénarios en mode simulation (alerte sans décision) | log processor |
| `notifications/` | Modèles de notification (email, slack, http, splunk, sentinel, file) | LAPI |
| `parsers/`, `postoverflows/`, `patterns/` | Parseurs, filtres d'après-débordement, motifs de regex | log processor |
| `scenarios/`, `collections/`, `contexts/` | Scénarios, collections, contextes installés (liens vers `hub/`) | log processor |
| `hub/` | Copie du Hub téléchargée. Éléments installés = liens : copier avant de modifier | cscli |
| `dev.yaml`, `user.yaml` | Exemples de config (variantes dev et utilisateur, chemins en variables) livrés avec l'image | non utilisés : `config.yaml` fait foi |

Autres emplacements : base SQLite `/var/lib/crowdsec/data/crowdsec.db` (alertes et décisions, purge après 168 h / 5000 entrées). Clé du composant OpenResty : `BOUNCER_KEY_OPENRESTY` dans `crowdsec/.env` (côté hôte, jamais versionné), côté moteur déclarée par la variable `BOUNCER_KEY_openresty` du compose.

## Qui fait quoi
- **Log processor** : lit les logs (acquisition), parse, détecte (scénarios), envoie les alertes au LAPI.
- **LAPI** (port 8080) : stocke alertes et décisions, applique les profils, répond aux composants de remédiation.
- **Composant (bouncer) OpenResty** : interroge `/v1/decisions` du LAPI et bloque.

## Commandes : question / commande

| Question | Commande |
|---|---|
| Quelle version, quels chemins ? | `cscli version` ; `cscli config show` |
| Quels éléments du Hub sont installés ? | `cscli hub list` |
| Que contient une collection ? | `cscli collections inspect crowdsecurity/nginx` |
| Quels parseurs, scénarios, postoverflows ? | `cscli parsers list` ; `cscli scenarios list` ; `cscli postoverflows list` |
| Les logs sont-ils lus et parsés ? | `cscli metrics` (Acquisition Metrics : lignes lues, parsées, non parsées) |
| Qui est connecté au LAPI ? | `cscli machines list` ; `cscli bouncers list` (dernière synchro) |
| Le LAPI répond-il ? | `cscli lapi status` |
| La Central API répond-elle ? | `cscli capi status` |
| Pourquoi cette IP est-elle bannie ? | `cscli alerts list` ; `cscli alerts inspect -d ID` |
| Quelles décisions actives ? | `cscli decisions list` |
| Bannir ou débannir à la main | `cscli decisions add --ip X` ; `cscli decisions delete --ip X` |

## Où changer quoi
- **Durée d'un ban** : `profiles.yaml`, champ `duration` (4h par défaut, profils `default_ip_remediation` et `default_range_remediation`). Une durée progressive est prévue en commentaire (`duration_expr`). Notifications : décommenter les lignes `notifications` et configurer le fichier correspondant dans `notifications/`.
- **Ajouter une source de logs** : un fichier dans `acquis.d/` (monté depuis `crowdsec/config/acquis.d/`).
- **Clé d'un composant** : `.env` + variable du compose ; liste avec `cscli bouncers list`.
- **Installer un élément du Hub** : `cscli collections install ...` ou variable `COLLECTIONS` du compose.

## Observations (état du lab)
- 181 parseurs, 804 scénarios, 186 collections disponibles dans le Hub ; installées : `linux` et `nginx` (avec leurs dépendances).
- Le moteur partage des signaux et récupère la liste communautaire via la Central API (`cscli capi status`) : décision à prendre pour la durée du lab.
- Le message « Machine is not enrolled in the console » est normal tant qu'on n'enrôle pas le moteur.
- `acquis.d` est écrit par l'utilisateur 1000 (hôte) : le conteneur ne doit pas le monter en lecture seule.
