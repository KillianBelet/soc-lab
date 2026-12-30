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

Quatre alertes, pour deux attaques :

| Raison | Type | Vu par | Décision |
| --- | --- | --- | --- |
| `vpatch-env-access` | `waf` | le WAF | aucune |
| `vpatch-CVE-2017-9841` | `waf` | le WAF | aucune |
| `appsec-vpatch` | `crowdsec` | un seau qui compte les refus du WAF | ban |
| `CVE-2017-9841` | `crowdsec` | les journaux : une requête refusée y est écrite aussi | ban |

L'attaque PHPUnit suffit donc à bannir à elle seule, par les journaux. `cscli decisions list` n'affiche que le ban le plus long et résume l'autre par « 1 duplicated entries skipped ».

`cscli alerts list --ip ADRESSE` ne montre que les alertes qui ont une décision : les alertes `waf` n'y sont pas.

Pour lire la règle qui a bloqué :

```bash
docker compose -f crowdsec/compose.yaml exec crowdsec cat /etc/crowdsec/appsec-rules/vpatch-env-access.yaml
```

Pour lever le ban : `cscli decisions delete --ip ADRESSE`.

## À savoir

- **Une adresse de l'allowlist n'est pas arrêtée par le WAF.** Le test part donc du conteneur attaquant, pas du poste.
- **Si CrowdSec ne répond plus, les requêtes passent** (`APPSEC_FAILURE_ACTION: passthrough`), mais chaque page attend environ 3 secondes. `deny` ferait l'inverse : une panne de CrowdSec couperait le site.
- **Le port 7422 n'est pas publié** sur le poste : seuls les conteneurs du lab y accèdent.
- **Configuration `virtual-patching` et non `appsec-default`** : la seconde attend aussi les règles de la collection `appsec-generic-rules`. Sans elles, CrowdSec refuse de démarrer.
- **Le WAF ne connaît que ses règles.** Une faille propre au site passe, d'où les règles génériques et maison à venir.
