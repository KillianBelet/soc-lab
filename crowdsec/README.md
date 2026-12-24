# Pile CrowdSec

CrowdSec 1.8.3 (LAPI + log processor), OpenResty avec composant de remédiation, Juice Shop. Tout écoute sur 127.0.0.1.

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

## Notes
- Ne pas monter acquis.d en lecture seule : l'entrypoint copie la config dans /etc/crowdsec.
- L'erreur « no recaptcha site key » est sans effet (captcha non utilisé).
