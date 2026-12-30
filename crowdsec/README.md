# Pile CrowdSec

CrowdSec 1.8.3 (LAPI + log processor), OpenResty avec composant de remédiation, Juice Shop, et un récepteur qui affiche les notifications. Tout écoute sur 127.0.0.1.

## Démarrage
1. `echo "BOUNCER_KEY_OPENRESTY=$(openssl rand -hex 32)" > .env` (jamais versionné)
2. `docker compose up -d`, puis attendre environ une minute (téléchargement du Hub)

## Vérifier
- `docker compose exec crowdsec cscli version` : v1.8.3
- `docker compose exec crowdsec cscli lapi status`
- `docker compose exec crowdsec cscli bouncers list` : openresty, synchro récente
- `curl -sI http://127.0.0.1:8000 | head -1` : 200

## Sources d'acquisition

| Fichier | Conteneur | Type | Résultat attendu |
| --- | --- | --- | --- |
| `config/acquis.d/web.yaml` | `crowdsec-web-1` | `nginx` | lignes parsées |
| `config/acquis.d/juice-shop.yaml` | `crowdsec-juice-shop-1` | `juice-shop` | lignes **non parsées** : aucun parseur ne reconnaît ce type |

Le label `type` aiguille chaque ligne vers un parseur. Pour le constater :

```bash
docker compose restart crowdsec          # attendre que « cscli lapi status » réponde
docker compose restart juice-shop        # écrit ses lignes de démarrage
curl -s -o /dev/null http://127.0.0.1:8000/
docker compose exec crowdsec cscli metrics show acquisition
```

Les sources fichier et journald sont sur la VM : voir [`cible/`](../cible/README.md).

## Sanctions

`config/profiles.yaml` choisit la sanction : captcha pour les attaques web, ban de plus en plus long pour le reste. Chaque alerte est envoyée au conteneur `recepteur`. Voir [`docs/crowdsec/sanctions.md`](../docs/crowdsec/sanctions.md).

## Export pour Wazuh

Chaque alerte est aussi écrite, une ligne JSON par alerte, dans le volume `cs-export`. Voir [`docs/crowdsec/export-wazuh.md`](../docs/crowdsec/export-wazuh.md).

## Pare-feu applicatif

OpenResty montre chaque requête à CrowdSec (port 7422, interne à Docker) avant de la transmettre à Juice Shop. Le service `web-robots` (<http://127.0.0.1:8001>) ouvre le même site avec une page de vérification des robots. Les règles maison sont dans `appsec-rules/`, les exceptions et la limite de débit dans `appsec-configs/`. Voir [`docs/crowdsec/waf.md`](../docs/crowdsec/waf.md).

## Notes
- Ne pas monter acquis.d en lecture seule : l'entrypoint copie la config dans /etc/crowdsec.
- Le captcha utilise des clés de test publiques : elles acceptent tout le monde.
