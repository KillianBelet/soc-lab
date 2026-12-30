# Pare-feu applicatif (WAF) : bloquer la requête, pas seulement l'adresse

Version : CrowdSec 1.8.3 en Docker, composant OpenResty 1.2.5.

Jusqu'ici, CrowdSec lisait les **journaux** : quand il voyait l'attaque, la requête avait déjà atteint le site. Le WAF regarde la requête **avant** qu'elle passe.

```text
visiteur -> OpenResty -- « je laisse passer ? » --> CrowdSec (port 7422)
                |                                      |
                |<------------- oui / non -------------|
                |
                +-- oui -> Juice Shop
                +-- non -> erreur 403
```

## Ce qui est installé

| Élément | Où | Rôle |
| --- | --- | --- |
| Collection `crowdsecurity/appsec-virtual-patching` | `compose.yaml` | une règle par faille connue |
| Collections `crowdsecurity/crs-4.31` et `crs-4.31-inband` | `compose.yaml` | règles générales OWASP CRS, en observation ou en blocage |
| `lab-exclusions.yaml` | `crowdsec/appsec-configs/` | exceptions pour Juice Shop |
| `vpatch-juiceshop-ftp.yaml` | `crowdsec/appsec-rules/` | règle maison pour `/ftp` |
| `lab-debit.yaml` | `crowdsec/appsec-configs/` | limite les essais de connexion |
| Collection `crowdsecurity/appsec-bot-challenge` | `compose.yaml` | page de vérification des robots |
| Service `web-robots`, port 8001 | `compose.yaml` | seconde entrée du site, avec vérification |
| Écoute sur le port 7423 | `config/acquis.d/appsec-robots.yaml` | CrowdSec attend les requêtes de `web-robots` |
| Écoute sur le port 7422 | `config/acquis.d/appsec.yaml` | CrowdSec attend les requêtes à examiner |
| `APPSEC_URL` | `compose.yaml`, service `web` | OpenResty sait à qui demander |

« Virtual patching » : la faille reste dans le logiciel, mais la requête qui l'exploite n'arrive plus jusqu'à lui. Cela donne du temps pour faire la vraie mise à jour, sans la remplacer.

## Deux niveaux de réponse

| | Requête refusée | Adresse bannie |
| --- | --- | --- |
| Déclencheur | une seule requête qui correspond à une règle | deux règles **différentes** en moins d'une minute environ |
| Effet | erreur 403 pour cette requête | erreur 403 partout, 4 h ou plus |
| Décision dans `cscli decisions list` | non | oui, raison `crowdsecurity/appsec-vpatch` |

Le ban suit le profil 2 de [sanctions.md](sanctions.md) : le nom du scénario ne commence pas par `crowdsecurity/http-`, donc pas de captcha.

## Vérifier

```bash
bash scripts/attaques/waf-vpatch.sh
docker compose -f crowdsec/compose.yaml exec crowdsec cscli alerts list
docker compose -f crowdsec/compose.yaml exec crowdsec cscli metrics show appsec
```

Attendu : 200, 403, 200, 403, puis 403. La troisième requête prouve que seule l'attaque était refusée. La cinquième prouve que l'adresse est maintenant bannie.

Quatre alertes, pour deux attaques (mesure avec le virtual patching seul) :

| Raison | Type | Vu par | Décision |
| --- | --- | --- | --- |
| `vpatch-env-access` | `waf` | le WAF | aucune |
| `vpatch-CVE-2017-9841` | `waf` | le WAF | aucune |
| `appsec-vpatch` | `crowdsec` | un seau qui compte les refus du WAF | ban |
| `CVE-2017-9841` | `crowdsec` | les journaux : une requête refusée y est écrite aussi | ban |

L'attaque PHPUnit suffit donc à bannir à elle seule, par les journaux. `cscli decisions list` n'affiche que le ban le plus long et résume l'autre par « 1 duplicated entries skipped ».

Avec le CRS en blocage, les codes sont les mêmes, mais les alertes changent : la raison devient un score ou le nom d'une règle CRS, et `appsec-vpatch` n'apparaît plus. Le ban vient alors de `CVE-2017-9841`.

`cscli alerts list --ip ADRESSE` ne montre que les alertes qui ont une décision : les alertes `waf` n'y sont pas.

Pour lire la règle qui a bloqué :

```bash
docker compose -f crowdsec/compose.yaml exec crowdsec cat /etc/crowdsec/appsec-rules/vpatch-env-access.yaml
```

Pour lever le ban : `cscli decisions delete --ip ADRESSE`.

## Règles générales : OWASP CRS

Le virtual patching reconnaît une faille précise, comme un avis de recherche. L'OWASP CRS reconnaît une attaque à sa **forme** : injection SQL, script caché, lecture de fichier du serveur. Il voit donc des attaques nouvelles, mais peut se tromper sur un vrai visiteur.

Chaque règle qui correspond ajoute des points. À partir de 5, la requête est jugée dangereuse. Dans les alertes : `anomaly score block: sql_injection: 5`.

| Mode | Dans `appsec.yaml` | Requête d'attaque | Ban de l'adresse |
| --- | --- | --- | --- |
| Observation (hors bande) | `crs-4.31` | passe | à la 6e requête suspecte rapprochée |
| Blocage (en bande) | `crs-4.31-inband` | erreur 403 | à la 4e requête refusée rapprochée |

**Observer n'est pas sans risque** : les requêtes passent, mais le ban est réel.

### Mesures du 30 décembre 2026

| Palier | Visite normale (`parcours-normal.sh`) | Attaques (`waf-crs.sh`) |
| --- | --- | --- |
| Observation | 6 fausses alertes, règle 920420, visiteur banni | les 6 passent, connexion admin sans mot de passe |
| Observation et exception | aucune alerte | 6 alertes, puis ban |
| Blocage et exception | aucune alerte | les 6 refusées, y compris envoyée en morceaux |

Temps ajouté par le CRS sur la page d'accueil : environ 2 ms.

### Le faux positif

Juice Shop échange en continu avec le navigateur par `/socket.io/`, en `text/plain`. La règle 920420 refuse ce type de contenu. `lab-exclusions.yaml` retire cette règle sur `/socket.io/` seulement : les autres règles y restent actives, et 920420 reste active ailleurs.

### Passer d'un palier à l'autre

Modifier `appsec.yaml`, puis `docker compose -f crowdsec/compose.yaml restart crowdsec`. Ne pas activer deux versions du CRS dans le même mode : CrowdSec refuse de démarrer.

L'envoi en morceaux (`Transfer-Encoding: chunked`) contournait le WAF (CVE-2026-44982). `waf-crs.sh` vérifie que ce n'est plus le cas.

## Règle maison : `/ftp`

Juice Shop laisse des fichiers secrets dans `/ftp`. Mesure du 30 décembre 2026, avec le virtual patching et le CRS en blocage :

| Fichier | Sans la règle | Avec la règle |
| --- | --- | --- |
| Liste `/ftp`, `legal.md`, PDF des commandes | passe | passe |
| `acquisitions.md`, projets de rachat | passe | refusé |
| `incident-support.kdbx`, coffre de mots de passe | passe | refusé |
| `coupons_2013.md.bak%2500.md`, sauvegarde | passe | refusé |
| `package.json.bak` | refusé par le CRS, qui connaît ce nom | refusé |

**Dire ce qui est permis, pas ce qui est interdit.** Interdire `.bak` laisserait sortir le coffre `.kdbx`. La règle refuse tout fichier de `/ftp`, sauf les fichiers publics. Un fichier oublié demain sera protégé aussi. En échange, tout nouveau fichier public doit être ajouté à la règle.

**Les déguisements.** `%2500` est un `%00` encodé deux fois : le site croit lire un `.md`. La règle décode donc deux fois (`urldecode`) et passe tout en minuscules (`lowercase`) avant de comparer.

**Lire l'alerte.** La raison affichée est « Enabling body inspection », un message du CRS sans gravité. Le nom de la règle maison est dans `cscli alerts inspect NUMÉRO`.

**Tester** : `make hubtest` envoie 13 requêtes à un site vide, 8 à refuser et 5 à laisser passer. La CI le fait à chaque demande de fusion.

La règle cache la fuite, elle ne la répare pas : le vrai correctif est de retirer ces fichiers du site.

## Limiter les essais de connexion

`lab-debit.yaml` accepte 5 essais de connexion par minute et par adresse. Les suivants reçoivent l'erreur 429, « trop de requêtes ». Une place se libère toutes les 12 secondes.

Mesure du 30 décembre 2026 (`debit-connexion.sh`) : 5 réponses 401, puis 3 réponses 429. La page d'accueil répond toujours 200, et la connexion remarche 15 secondes plus tard.

| | Limite de débit | Ban |
| --- | --- | --- |
| Ce qui est refusé | la connexion, le temps que ça se calme | tout le site, plusieurs heures |
| Un humain qui se trompe | attend quelques secondes | est coincé |

Limite : le compte se fait par adresse. Un bureau entier derrière la même adresse partage les 5 essais, et une attaque lancée depuis cent adresses a cent fois 5 essais.

## Reconnaître un robot

`http://localhost:8001` ouvre le même site, mais montre d'abord une page de vérification. Le navigateur fait un petit calcul et décrit son environnement. CrowdSec donne des points à chaque signe d'automatisation et refuse à partir de 75. Un visiteur accepté reçoit un cookie valable 12 heures.

Mesures du 30 décembre 2026 :

| Visiteur | Résultat |
| --- | --- |
| Chromium normal | accepté, arrive sur Juice Shop |
| Chromium piloté par Playwright | refusé, 570 points (`cdp`, `webdriver`...) |
| `curl` (`robot.sh`) | bloqué sur la page de vérification, banni à la 11e demande sans réponse |

- **La page de vérification répond 200**, pas 403 : pour savoir si on est passé, il faut lire la page.
- **Une seconde entrée** : nos scripts sont des robots. Sur l'entrée principale, ils ne marcheraient plus.
- **L'API est vérifiée aussi.** CrowdSec propose de l'exempter (`exclude-api`), mais un robot n'aurait qu'à l'appeler directement. Chez un client dont une application mobile utilise l'API, il faudrait cette exception.
- **Les bons robots** (moteurs de recherche, supervision) ne sont pas exemptés ici. Sur un site public, ajouter les configurations `appsec-bot-challenge-exclude-search-engines` et `exclude-monitoring`.
- **Au redémarrage de CrowdSec, tout le monde repasse la vérification** : la clé des cookies est tirée au hasard à chaque démarrage. En production, fixer `master_secret`, hors du dépôt.
- **Processeur** : il faut un amd64 avec SSE4.1 ou un arm64. Sinon CrowdSec refuse de démarrer.

## À savoir

- **Une adresse de l'allowlist n'est pas arrêtée par le WAF**, ni par la limite de débit, ni par la vérification des robots. Les tests partent donc du conteneur attaquant. Pour voir la page de vérification depuis le poste, retirer son adresse de `lab-admin`, attendre une minute, puis la remettre.
- **Si CrowdSec ne répond plus, les requêtes passent** (`APPSEC_FAILURE_ACTION: passthrough`), mais chaque page attend environ 3 secondes. `deny` ferait l'inverse : une panne de CrowdSec couperait le site.
- **Les ports 7422 et 7423 ne sont pas publiés** sur le poste : seuls les conteneurs du lab y accèdent.
- **Configuration `virtual-patching` et non `appsec-default`** : la seconde attend aussi les règles de la collection `appsec-generic-rules`. Sans elles, CrowdSec refuse de démarrer.
- **Le WAF ne connaît que ses règles.** Le CRS élargit aux attaques reconnaissables à leur forme. Une faille propre au site demande une règle maison.
