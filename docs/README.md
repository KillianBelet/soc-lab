# docs/

| Document | Contenu | Statut |
| --- | --- | --- |
| [architecture.md](architecture.md) | Topologie, flux, ports, application de test `labapp` | prêt |
| `cscli-map.md` | Carte des commandes `cscli` par usage | à venir |
| [crowdsec/pipeline.md](crowdsec/pipeline.md) | Pipeline de parsing CrowdSec (étapes s00, s01, s02) | prêt |
| [crowdsec/rejeu.md](crowdsec/rejeu.md) | Rejouer un ancien journal pour y chercher une attaque | prêt |
| [crowdsec/nouveau-scenario.md](crowdsec/nouveau-scenario.md) | Mettre un scénario en production : tester, simuler, bloquer | prêt |
| [crowdsec/sanctions.md](crowdsec/sanctions.md) | Choisir la sanction : profils, captcha, récidive, notification | prêt |
| [crowdsec/autoriser.md](crowdsec/autoriser.md) | Qui ne jamais bannir : allowlists et listes blanches | prêt |
| [crowdsec/waf.md](crowdsec/waf.md) | Pare-feu applicatif : refuser une requête d'attaque avant qu'elle atteigne le site | prêt |
| [crowdsec/export-wazuh.md](crowdsec/export-wazuh.md) | Écrire les alertes dans un fichier JSON que Wazuh lira | prêt |
| [crowdsec/mesures.md](crowdsec/mesures.md) | Surveiller CrowdSec lui-même : Prometheus, Grafana, alerte sur un capteur muet | prêt |
| [crowdsec/urgence.md](crowdsec/urgence.md) | Fiche réflexe : bloquer ou débloquer en urgence | prêt |
| [wazuh/architecture.md](wazuh/architecture.md) | Carte du serveur Wazuh : programmes, fichiers, index, trajet d'une alerte | prêt |
| `crowdsec-wazuh.md` | CrowdSec et Wazuh ensemble : flux et corrélation | à venir |
| [incident-report-template.md](incident-report-template.md) | Modèle de rapport d'incident | prêt |
| [adr/](adr/) | Décisions d'architecture | en cours |

## Décisions d'architecture (ADR)

| N° | Titre |
| --- | --- |
| [0001](adr/0001-versions-epinglees.md) | Versions épinglées : CrowdSec 1.8.3 et Wazuh 4.14.11 |
| [0002](adr/0002-plage-identifiants-regles-wazuh.md) | Plage d'identifiants des règles Wazuh maison |
| [0003](adr/0003-liste-blanche-lab.md) | Désactiver la liste blanche des IP privées dans le lab |
| [0004](adr/0004-postgresql-crowdsec.md) | Ranger les données de CrowdSec dans PostgreSQL |

Nouvel ADR : copier [adr/0000-template.md](adr/0000-template.md), numéroter à la suite.
