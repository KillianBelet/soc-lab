# 0003. Désactiver la liste blanche des IP privées dans le lab

## Contexte
Le parseur `crowdsecurity/whitelists` ignore les adresses privées. Dans le lab, l'attaquant est un conteneur Docker en IP privée : aucune alerte n'est jamais déclenchée.

## Décision
Désactiver ce parseur pour le lab uniquement, via `DISABLE_PARSERS: "crowdsecurity/whitelists"` dans `crowdsec/compose.yaml` (une suppression avec `cscli parsers remove` ne survit pas à la recréation du conteneur).

## Conséquences
- Les attaques depuis le réseau du lab sont détectées et bloquées.
- Risque : un poste légitime du réseau privé peut être banni. En production, on garde la liste blanche et on utilise des allowlists.

## Mise à jour du 28 décembre 2026
Le risque est traité par l'allowlist centralisée `lab-admin`, qui contient la seule adresse du poste. Le reste du réseau privé, dont le conteneur attaquant, reste surveillé. Voir [autoriser.md](../crowdsec/autoriser.md).
