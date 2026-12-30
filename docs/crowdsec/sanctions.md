# Choisir la sanction : profils, captcha, récidive et notification

Version : CrowdSec 1.8.3 en Docker. Un scénario **détecte**. Un profil **décide de la sanction**.

```text
scénario : « cette IP attaque » -> alerte -> profils -> décision (captcha ou ban) + notification
```

## Les quatre profils

Fichier : [`crowdsec/config/profiles.yaml`](../../crowdsec/config/profiles.yaml). CrowdSec le lit de haut en bas et s'arrête au premier profil qui correspond (`on_success: break`).

| Ordre | Profil | Concerne | Sanction |
| --- | --- | --- | --- |
| 1 | `captcha_http` | une IP, scénario `crowdsecurity/http-*` | captcha, 1 h |
| 2 | `default_ip_remediation` | une IP, tout autre scénario | ban : 4 h, puis 8 h, puis 12 h... |
| 3 | `default_range_remediation` | une plage d'adresses | ban, 4 h |
| 4 | `trace_wazuh` | une alerte sans sanction | aucune, juste une ligne pour Wazuh ([export](export-wazuh.md)) |

Si le profil 2 était placé en premier, il prendrait aussi les attaques web : plus personne n'aurait de captcha.

## Appliquer un changement

```bash
docker compose -f crowdsec/compose.yaml up -d
docker compose -f crowdsec/compose.yaml restart crowdsec
```

Le redémarrage est nécessaire : CrowdSec lit ses profils au lancement.

## Vérifier la notification

```bash
docker compose -f crowdsec/compose.yaml exec crowdsec cscli notifications test http_default
docker compose -f crowdsec/compose.yaml logs recepteur --tail 40
```

Attendu : un JSON contenant `"scenario": "test alert"`. Le conteneur `recepteur` affiche tout ce qu'il reçoit. Il joue le rôle de Slack ou d'un outil de tickets.

## Vérifier la récidive

```bash
bash scripts/recidive.sh 203.0.113.77
bash scripts/recidive.sh 203.0.113.77
```

Attendu, colonne `expiration` : environ 4 h la première fois, environ 8 h la deuxième.

## Vérifier le captcha

```bash
for i in $(seq 15); do curl -s -o /dev/null http://127.0.0.1:8000/ftp/secret$i.bak; done
docker compose -f crowdsec/compose.yaml exec crowdsec cscli decisions list
```

Attendu : une décision `captcha`. Ouvrir ensuite <http://127.0.0.1:8000> : la page du captcha remplace Juice Shop. Le navigateur et `curl` partagent la même adresse, celle de la passerelle Docker.

Pour tout remettre à zéro : `docker compose -f crowdsec/compose.yaml exec crowdsec cscli decisions delete --all`.

## À savoir

- **Les clés du captcha sont des clés de test** publiées par [Cloudflare](https://developers.cloudflare.com/turnstile/troubleshooting/testing/). Elles acceptent tout le monde. En production, la clé secrète va dans `.env`.
- **Si le service de captcha est injoignable, le composant laisse passer.** Constaté avec OpenResty 1.2.5.
- **`cscli decisions delete` n'efface pas le passé.** La décision expire, mais compte toujours : le ban suivant est plus long. `cscli alerts delete --ip IP` remet le compteur à zéro.
- **Toute décision compte**, y compris un captcha ou un ban posé à la main.
- **La mémoire dure 7 jours** (`flush.max_age` dans `config.yaml`). Au-delà, l'IP repart à 4 h.
- **Un captcha ne protège pas d'une faille.** Une IP qui l'a résolu peut continuer à attaquer. Le pare-feu applicatif (AppSec) viendra compléter.
