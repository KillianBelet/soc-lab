# Autoriser : qui ne jamais bannir, et avec quel mécanisme

Version : CrowdSec 1.8.3 en Docker. CrowdSec propose trois façons d'épargner quelqu'un. Elles n'agissent pas au même moment.

```text
ligne de journal -> parseur -> scénario -> postoverflow -> LAPI -> décision
                       |                        |            |
              liste blanche            liste blanche     allowlist
               de parseur             de postoverflow    centralisée
```

## Quel mécanisme choisir ?

| | Allowlist centralisée | Liste blanche de parseur | Liste blanche de postoverflow |
| --- | --- | --- | --- |
| Question posée | « Qui est-ce ? » | « Que dit cette ligne ? » | « Qui est-ce, après enquête ? » |
| Porte sur | une IP ou une plage | n'importe quel champ : URL, utilisateur, IP... | un résultat coûteux à obtenir, comme le nom DNS de l'IP |
| Agit | à la réception de l'alerte | avant les scénarios | après le débordement d'un seau |
| Où la régler | `cscli allowlists`, en base de données | fichier dans `parsers/s02-enrich/` | fichier dans `postoverflows/s01-whitelist/` |
| Prise en compte | immédiate | au redémarrage | au redémarrage |
| Couvre aussi le WAF et les listes d'IP téléchargées | oui | non | non |
| Exemple | poste d'administration | sonde de supervision | robot de Google |

Dans le doute, pour une adresse : l'allowlist centralisée.

## 1. Le poste d'administration : allowlist centralisée

L'adresse à autoriser est celle que voit le site. Pour le poste, c'est la passerelle du réseau Docker :

```bash
docker network inspect crowdsec_default --format '{{(index .IPAM.Config 0).Gateway}}'
```

Avec `172.18.0.1` :

```bash
docker compose -f crowdsec/compose.yaml exec crowdsec cscli allowlists create lab-admin -d "Poste d'administration du lab"
docker compose -f crowdsec/compose.yaml exec crowdsec cscli allowlists add lab-admin 172.18.0.1 -d "poste admin"
docker compose -f crowdsec/compose.yaml exec crowdsec cscli allowlists check 172.18.0.1
```

Vérifier :

```bash
docker compose -f crowdsec/compose.yaml exec crowdsec cscli decisions add --ip 172.18.0.1
for i in $(seq 15); do curl -s -o /dev/null http://127.0.0.1:8000/ftp/secret$i.bak; done
docker compose -f crowdsec/compose.yaml exec crowdsec cscli decisions list
docker compose -f crowdsec/compose.yaml logs crowdsec | grep "is allowlisted"
```

Attendu : le ban manuel est refusé (`is allowlisted by item 172.18.0.1`), l'attaque ne crée aucune décision, et le journal de CrowdSec contient `is allowlisted by ... skipping`.

À savoir :

- L'alerte n'apparaît **pas** dans `cscli alerts list`. Seul le journal de CrowdSec garde une trace.
- Ajouter une IP à l'allowlist lève aussi ses bans en cours.
- La liste vit dans la base (volume `cs-data`), pas dans Git : relancer ces commandes après un `docker compose down -v`.
- Pour refaire un essai de captcha depuis le poste : `cscli allowlists remove lab-admin 172.18.0.1`.

## 2. La sonde de supervision : liste blanche de parseur

Un outil de supervision interroge le site en boucle. On ne connaît pas toujours son IP, mais on connaît la page qu'il demande.

Fichier : [`crowdsec/parsers/s02-enrich/lab-whitelist.yaml`](../../crowdsec/parsers/s02-enrich/lab-whitelist.yaml). Il ignore une ligne seulement si trois conditions sont réunies : la page exacte, la méthode `GET` et le code 200.

```bash
for i in 1 2 3; do curl -s http://127.0.0.1:8000/rest/admin/application-version; echo; done
docker compose -f crowdsec/compose.yaml exec crowdsec cscli metrics show whitelists
```

Attendu : `killianbelet/lab-whitelist`, colonne `Whitelisted` à 3.

## 3. Les robots des moteurs de recherche : liste blanche de postoverflow

Déjà installée avec la collection `crowdsecurity/linux` : `crowdsecurity/seo-bots-whitelist`. Le lab n'est pas visible sur Internet, donc elle n'épargne personne ici.

Un robot de Google parcourt beaucoup de pages et ressemble à un scanner. Son nom affiché (`User-Agent`) ne prouve rien, car n'importe qui peut le copier. La preuve est le nom DNS de son adresse. Cette recherche est lente : CrowdSec ne la fait donc qu'une fois, quand un seau a débordé, et pas à chaque ligne.

`cscli metrics show whitelists` le montre. Relevé du 28 décembre 2026 : 63 lignes examinées par la liste blanche de parseur, 4 débordements seulement par celle des robots.

C'est la bonne réponse pour un site public qui veut rester référencé.

## Les pièges

- **Une plage trop large est une porte d'entrée.** Autoriser `172.18.0.0/16` autoriserait aussi le conteneur attaquant.
- **Une adresse partagée autorise tout le monde derrière elle.** Tout ce qui part du poste passe par `172.18.0.1`.
- **Chaque ligne a une raison écrite** : `-d` pour une allowlist, `reason` dans un fichier.
