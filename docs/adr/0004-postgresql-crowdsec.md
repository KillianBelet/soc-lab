# 0004. Ranger les données de CrowdSec dans PostgreSQL

## Contexte
Par défaut, CrowdSec range ses alertes, ses décisions et la liste des machines dans SQLite : un simple fichier, dans le conteneur. Depuis que la VM est reliée au poste, ce fichier sert à plusieurs machines à la fois.

SQLite suffit à un petit lab. En production, on préfère une vraie base : plusieurs écritures en même temps, sauvegarde sans arrêter le service, et la possibilité de faire tourner deux serveurs centraux.

## Décision
PostgreSQL 17, dans un conteneur de la pile CrowdSec. Son réseau Docker, `base`, est réservé à CrowdSec, et aucun port n'est ouvert. Juice Shop est vulnérable exprès : si un attaquant en prenait le contrôle, il ne pourrait pas joindre la base.

## Conséquences
- **Il n'y a pas de migration automatique.** La nouvelle base est vide : bans, alertes et allowlists d'avant n'y sont pas. Les machines et les composants, eux, se réenregistrent seuls, grâce à leurs certificats et à leurs clés.
- Un programme de plus peut tomber en panne. **Sans la base, CrowdSec s'arrête, et le site laisse entrer tout le monde**, même une adresse bannie. Docker le relance jusqu'au retour de la base : 12 secondes dans nos essais.
- Les échanges avec la base ne sont pas chiffrés : ils ne sortent pas du réseau interne de Docker. Avec une base sur une autre machine, il faudrait `sslmode: verify-full`.
