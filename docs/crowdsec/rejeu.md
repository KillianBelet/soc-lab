# Rejouer un ancien journal

Savoir après coup si un journal contient une attaque, par exemple celui d'un client après un incident. Testé avec CrowdSec 1.8.3 le 25 décembre 2026.

## Procédure

Depuis la racine du dépôt, avec Docker démarré :

```bash
mkdir -p /tmp/rejeu
scripts/journal-nginx.sh > /tmp/rejeu/access.log   # journal fictif, à remplacer par le vrai
scripts/rejeu.sh nginx /tmp/rejeu/access.log
```

Le premier argument est le type du journal : `nginx`, `syslog` (SSH) ou `labapp`. Les parseurs et scénarios maison du dépôt sont installés dans le CrowdSec jetable.

## Résultat expliqué

Le journal fictif couvre une journée et trois comportements :

| IP | Comportement | Rejeu | Lu en direct (`--en-direct`) |
| --- | --- | --- | --- |
| `192.0.2.10` | une page valide toutes les 30 minutes | rien | rien |
| `198.51.100.20` | 12 pages absentes, une par heure | rien | **alerte à tort**, ban de 4 h |
| `203.0.113.7` | 12 pages absentes en 12 secondes, à 3 h 12 | alerte `http-probing` | alerte, ban de 4 h |

`http-probing` est un seau par IP : 10 gouttes de capacité, une goutte perdue toutes les 10 secondes. À raison d'une erreur par heure, le seau est vide avant la suivante. Les deux IP ont fait le même nombre d'erreurs : seul le temps les distingue.

L'alerte est datée de `02:12:01Z`, l'heure UTC de l'attaque. La liste des décisions est vide, car le ban de 4 h part de cette date et a déjà expiré.

## Le rôle des dates

- **Rejeu (`-dsn`)** : CrowdSec se fie à la date de chaque ligne, lue par le parseur dans `evt.StrTime`.
- **Fichier surveillé en direct** : CrowdSec se fie à l'heure de lecture. Ajouter un ancien journal à un fichier surveillé fait croire que tout arrive en même temps.
- **Date absente** : en rejeu, l'événement n'est transmis à aucun scénario (`Trying to process event without evt.StrTime`). Il n'y a pas de fausse alerte, mais pas de détection non plus.
- **Fuseau** : l'en-tête syslog classique n'en contient pas, voir [pipeline.md](pipeline.md).

## Pourquoi un CrowdSec jetable

- **Aucun ban réel** : si le journal date de moins de 4 heures, le ban est encore actif. Sur un CrowdSec relié à un bouncer, l'IP serait bloquée.
- **Aucune fuite** : un CrowdSec relié à la communauté ou à la Console peut transmettre les IP détectées. `-no-capi` coupe ce lien.
- **Rien à nettoyer** : le conteneur est supprimé à la fin, avec ses alertes.

| Option | Effet |
| --- | --- |
| `-dsn file:///…` | Lit le fichier une fois, puis s'arrête |
| `-type` | Choisit le parseur, comme `labels.type` dans `acquis.d` |
| `-no-api` | Ne démarre pas de LAPI : un autre tourne déjà et reçoit les alertes. À retirer s'il n'y en a pas |
| `-no-capi` | Aucun échange avec l'API centrale de CrowdSec |

## Limites

- Les détections viennent du Hub au moment du rejeu : le résultat peut changer avec ses mises à jour.
- Une absence d'alerte ne prouve pas l'absence d'attaque : elle dit seulement qu'aucun scénario installé n'a réagi.
