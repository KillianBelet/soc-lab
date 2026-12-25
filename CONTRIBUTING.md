# Flux de travail

## Un ticket, une branche, une demande de fusion

1. Ouvrir un ticket avec le modèle « Ticket du lab » (objectif, étapes, critère « fini quand »).
2. Créer une branche liée au ticket : `c3/12-scenario-succes-apres-echecs` (module en minuscules, numéro du ticket, résumé en minuscules séparé par des tirets).
3. Faire des commits courts au format `type(portée): résumé`, avec les types `feat`, `fix`, `docs`, `test`, `chore`. Exemple : `feat(crowdsec): scénario labapp-bf-success`.
4. Ouvrir une demande de fusion contenant `Closes #N` et fusionner en **squash** une fois la CI verte.

## Règles du dépôt

- **Aucun secret** : clés, mots de passe et jetons vont dans `.env` (ignoré par Git). Seul `.env.example` est versionné, avec des valeurs vides.
- **Cibles du lab uniquement** : tout script qui envoie du trafic offensif sourcera `scripts/lib/guard.sh` et appellera `assert_lab_target` avant d'agir.
- **Données fictives** : comptes, noms d'utilisateur et adresses IP de démonstration. Adresses d'attaque simulées : plages de documentation `192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`.
- **Versions épinglées** : jamais `latest`. Toute montée de version passe par un ADR (voir `docs/adr/`).
- **Chaque fonctionnalité a sa preuve** : une commande de vérification et sa sortie attendue, dans le `README.md` du dossier ou dans `docs/`.
- **Règles Wazuh maison** : identifiants à partir de 100500, attribués selon [ADR 0002](docs/adr/0002-plage-identifiants-regles-wazuh.md).

## Contrôles locaux

```bash
make lint      # yamllint et shellcheck
make test      # tests du garde-fou
make hubtest   # tests des parseurs CrowdSec (Docker requis)
make secrets   # gitleaks (si installé)
```

La CI exécute les mêmes contrôles à chaque demande de fusion.

## Versions du dépôt

Les étiquettes `vX.Y.Z` marquent les étapes stables : `v0.1.0` quand la partie CrowdSec est complète, `v1.0.0` quand la partie Wazuh l'est aussi.
