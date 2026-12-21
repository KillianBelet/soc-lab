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

## Notes
- Ne pas monter acquis.d en lecture seule : l'entrypoint copie la config dans /etc/crowdsec.
- L'erreur « no recaptcha site key » est sans effet (captcha non utilisé).
