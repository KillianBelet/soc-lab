# ADR 0001 : versions épinglées, CrowdSec 1.8.3 et Wazuh 4.14.11

- **Statut** : accepté
- **Date** : 2026-12-16

## Contexte

Le lab doit être reproductible : les commandes, les fichiers de configuration et les captures doivent rester valables. Au 16 décembre 2026, Wazuh 5.0.0 est publié en version stable et CrowdSec 1.8.3 est la dernière version corrective de la branche 1.8.

## Décision

- **CrowdSec 1.8.3** : la branche 1.8 apporte le WAF avec détection de bots, la source Kubernetes et une synchronisation plus rapide du LAPI. La 1.8.3 corrige deux contournements du WAF et un contournement d'authentification de la source HTTP : aucune version plus ancienne n'est utilisée.
- **Wazuh 4.14.11** : branche 4.x stable, dont la documentation, les décodeurs XML et les règles XML sont ceux utilisés dans tout le lab.
- Toutes les images Docker sont épinglées par étiquette de version, jamais `latest`.

## Conséquences

- Wazuh 5.0 est traité à part (cours et ticket bonus) : l'architecture est refaite, les règles 4.x ne sont pas reprises et il n'y a pas de mise à jour sur place depuis la 4.x.
- Toute montée de version fait l'objet d'un nouvel ADR et d'une revue des commandes documentées.

## Alternatives écartées

- Wazuh 5.0.0 dès maintenant : trop d'écart avec les formats et la documentation 4.x utilisés ici, et pas de chemin de migration direct pour les règles écrites.
- Versions `latest` : non reproductible.
