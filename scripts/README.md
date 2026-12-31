# scripts/

| Fichier | Rôle | Statut |
| --- | --- | --- |
| `lib/guard.sh` | Garde-fou : refuse toute cible hors boucle locale ou réseau privé | prêt |
| `lib/guard_test.sh` | Tests du garde-fou | prêt |
| `gh-bootstrap.sh` | Crée les jalons et les étiquettes GitHub | prêt |
| `labapp-logs.sh` | Génère les journaux d'authentification JSON de l'application fictive `labapp` | prêt |
| `journal-nginx.sh` | Génère un journal nginx fictif d'une journée, avec une attaque et un faux suspect | prêt |
| `rejeu.sh` | Rejoue un ancien journal dans un CrowdSec jetable | prêt |
| `parcours-normal.sh` | Visite normale de Juice Shop, pour trouver les faux positifs du WAF | prêt |
| `recidive.sh` | Simule une force brute SSH, pour voir le ban s'allonger à chaque récidive | prêt |
| `visiter-avec.sh` | Visite le site avec une adresse choisie, pour voir si elle est bannie | prêt |
| `attaques/scan-web.sh` | Scan nikto du site du lab | prêt |
| `attaques/ssh-bf.sh` | Force brute SSH contre la VM, à lancer dans la VM | prêt |
| `attaques/waf-vpatch.sh` | Deux attaques web connues, pour voir le WAF refuser puis bannir | prêt |
| `attaques/waf-crs.sh` | Six attaques web reconnues à leur forme : injection SQL, XSS, lecture de fichier | prêt |
| `attaques/waf-ftp.sh` | Fichiers oubliés dans `/ftp`, pour voir la règle maison refuser les secrets | prêt |
| `attaques/robot.sh` | Client sans navigateur face à la page de vérification des robots | prêt |
| `attaques/debit-connexion.sh` | Huit essais de connexion, pour voir la limite de débit (erreur 429) | prêt |
| `attaques/` | Autres attaques rejouables | à venir |
| `export-*.sh` | Export des décisions CrowdSec et des alertes Wazuh | à venir |

## Règles

- Tout script qui envoie du trafic offensif source `lib/guard.sh` et appelle `assert_lab_target` en premier.
- Scripts en `bash` avec `set -euo pipefail`, vérifiés par `shellcheck`.
- Les adresses d'attaque simulées viennent des plages de documentation : `192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`.
