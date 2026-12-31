# Pile CrowdSec

CrowdSec 1.8.3 (LAPI + log processor), OpenResty avec composant de remédiation, Juice Shop, et un récepteur qui affiche les notifications. Tout écoute sur 127.0.0.1, sauf le LAPI (port 8080), ouvert aussi à la VM.

## Démarrage
Depuis la racine du dépôt, **VM démarrée** : Docker ne peut pas ouvrir le port sur une adresse qui n'existe pas encore (`cannot assign requested address`).

```bash
multipass start cible
multipass exec cible -- ip route show default     # l'adresse du poste suit le mot « via »
bash crowdsec/preparer.sh ADRESSE_DU_POSTE        # une seule fois
docker compose -f crowdsec/compose.yaml up -d     # puis attendre environ une minute
```

`preparer.sh` crée la clé du composant web, le mot de passe de la base et l'adresse du poste dans `.env`, et les certificats dans `pki/`. Rien de tout cela n'est versionné.

## Vérifier
- `docker compose exec crowdsec cscli version` : v1.8.3
- `docker compose exec crowdsec cscli lapi status`
- `docker compose exec crowdsec cscli bouncers list` : openresty, synchro récente
- `curl -sI http://127.0.0.1:8000 | head -1` : 200

## Serveur central

Le LAPI du poste reçoit les alertes du poste **et** de la VM, et distribue les décisions aux deux.

| Certificat | Rôle (OU) | Droit |
| --- | --- | --- |
| `pki/cible/agent.pem` | `agent-ou` | envoyer des alertes, les relire, et lever un ban |
| `pki/cible/pare-feu.pem` | `bouncer-ou` | lire les décisions, rien d'autre |
| `pki/serveur/serveur.pem` | aucun | prouver que le serveur est le bon |

`agent.pem` est le plus sensible des deux : avec sa clé, un voleur pourrait faire bannir des innocents ou lever son propre ban.

La clé de l'autorité, `pki/autorite/ca-key.pem`, ne quitte jamais le poste : qui la possède peut fabriquer un certificat accepté par le serveur.

Relier la VM, une fois installée ([`cible/`](../cible/README.md)) :

```bash
bash crowdsec/raccorder-vm.sh
```

Attendu : `Raccordement réussi`, puis `cible@...` dans la liste des machines et `pare-feu-cible@...` dans celle des composants, tous deux en `tls`.

Les certificats durent un an. Pour les renouveler : relancer `preparer.sh`, redémarrer la pile (`up -d --force-recreate`), puis `raccorder-vm.sh`.

## Base de données

Alertes, décisions et machines sont rangées dans PostgreSQL 17 (`config/base.yaml`). Pourquoi, et ce que cela change : [ADR 0004](../docs/adr/0004-postgresql-crowdsec.md).

```bash
docker compose exec postgres psql -U crowdsec -c 'SELECT value, scenario, type, until FROM decisions ORDER BY id DESC LIMIT 5'
```

**Venir de SQLite** : la nouvelle base est vide. Depuis la racine du dépôt :

```bash
bash crowdsec/preparer.sh ADRESSE_DU_POSTE        # ajoute le mot de passe de la base
docker compose -f crowdsec/compose.yaml up -d     # puis attendre environ une minute
bash crowdsec/raccorder-vm.sh                     # vérifie la VM, et autorise l'adresse du poste vue par la VM
```

Les autres adresses ajoutées à la main dans l'allowlist, comme celle du navigateur du poste, sont à remettre : [autoriser.md](../docs/crowdsec/autoriser.md).

**Revenir à SQLite** : l'ancien fichier est toujours dans le volume `cs-data`. Annuler la modification de `compose.yaml`, puis effacer l'identité locale de CrowdSec, enregistrée dans l'autre base :

```bash
docker compose run --rm --no-deps --entrypoint rm crowdsec -f /etc/crowdsec/local_api_credentials.yaml
docker compose up -d --remove-orphans
```

**Sauvegarder** : `docker compose exec -T postgres pg_dump -U crowdsec crowdsec > sauvegarde.sql`. Le fichier contient des adresses IP : ne pas le versionner.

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

## Mesures

Tableau de bord sur <http://127.0.0.1:3000>, chiffres et alertes sur <http://127.0.0.1:9090>. Configuration dans `mesures/`, mode d'emploi : [mesures.md](../docs/crowdsec/mesures.md).

## Pare-feu applicatif

OpenResty montre chaque requête à CrowdSec (port 7422, interne à Docker) avant de la transmettre à Juice Shop. Le service `web-robots` (<http://127.0.0.1:8001>) ouvre le même site avec une page de vérification des robots. Les règles maison sont dans `appsec-rules/`, les exceptions et la limite de débit dans `appsec-configs/`. Voir [`docs/crowdsec/waf.md`](../docs/crowdsec/waf.md).

## Notes
- Ne pas monter acquis.d en lecture seule : l'entrypoint copie la config dans /etc/crowdsec.
- Le captcha utilise des clés de test publiques : elles acceptent tout le monde.
