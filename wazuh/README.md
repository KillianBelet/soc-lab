# wazuh/

Wazuh **4.14.11** : indexeur, serveur, tableau de bord, agents.

| Dossier | Contenu | Module |
| --- | --- | --- |
| `docker/` | Surcharge de wazuh-docker 4.14.11 (certificats générés localement et ignorés par Git) | W1 |
| `decoders/` | Décodeurs maison (`labapp`, JSON CrowdSec) | W2 |
| `rules/` | Règles maison, identifiants à partir de 100500 | W2, W4 |
| `cdb/` | Listes CDB (IP d'administration, IP connues) | W2 |
| `sca/` | Politiques SCA maison | W3 |
| `active-response/` | Scripts de réponse active | W4 |
| `integrations/` | Intégrations `custom-*` (webhook, etc.) | W4 |

## Plages d'identifiants des règles maison

Voir [ADR 0002](../docs/adr/0002-plage-identifiants-regles-wazuh.md).

| Plage | Usage |
| --- | --- |
| 100500 à 100503 | Application `labapp` |
| 100510, 100511 | Corrélation |
| 100520, 100521 | Listes CDB |
| 100530 à 100539 | Alertes CrowdSec |
| 100540 et suivants | Commandes surveillées |

## Preuves attendues

Chaque règle est accompagnée d'un cas de test pour `wazuh-logtest` (entrée, règle attendue, niveau, technique MITRE).

## Statut

Dossiers prêts, contenu à venir.
