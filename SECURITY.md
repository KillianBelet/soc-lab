# Sécurité

## Nature du dépôt

Ce dépôt est un laboratoire d'apprentissage. Il contient volontairement :

- une application vulnérable (OWASP Juice Shop) ;
- des scripts qui rejouent des attaques (scans, force brute, injections) ;
- des règles de détection et de remédiation en cours de mise au point.

## Règles d'usage

- Ne jamais exposer le lab sur Internet : interfaces web sur `127.0.0.1`, ports de la VM limités au sous-réseau virtuel.
- Ne lancer les scripts d'attaque que contre les machines du lab.
- Ne jamais utiliser de données réelles : comptes, journaux et configurations sont fictifs.
- Ne jamais réutiliser les mots de passe, clés ou certificats générés pour le lab ailleurs.

## Signaler un problème

Pour une vulnérabilité dans le contenu de ce dépôt (par exemple un secret versionné par erreur, un script qui cible autre chose que le lab, ou une règle qui ouvre un accès), utiliser le signalement privé de GitHub (onglet *Security*, *Report a vulnerability*) plutôt qu'un ticket public.

## Secrets

La CI exécute `gitleaks` à chaque demande de fusion. En cas de fuite, révoquer la clé concernée **avant** de nettoyer l'historique.
