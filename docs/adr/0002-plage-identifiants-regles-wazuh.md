# ADR 0002 : plage d'identifiants des règles Wazuh maison

- **Statut** : accepté
- **Date** : 2026-12-16

## Contexte

Wazuh réserve les identifiants 100000 à 120000 aux règles locales. Plusieurs jeux de règles personnalisées peuvent coexister sur une même instance ; il faut éviter toute collision.

## Décision

Les règles de ce dépôt commencent à **100500** et sont attribuées par blocs :

| Plage | Usage |
| --- | --- |
| 100500 à 100503 | Application `labapp` |
| 100510, 100511 | Corrélation |
| 100520, 100521 | Listes CDB |
| 100530 à 100539 | Alertes CrowdSec |
| 100540 et suivants | Commandes surveillées |

Chaque nouvelle règle est ajoutée au tableau du `README.md` de `wazuh/` dans la même demande de fusion.

## Conséquences

- Aucune règle du dépôt n'utilise un identifiant en dessous de 100500.
- Un cas de test `wazuh-logtest` accompagne chaque règle.

## Alternatives écartées

- Numérotation à la suite de 100001 : risque de collision avec d'autres règles locales.
