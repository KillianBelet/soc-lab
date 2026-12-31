# Surveiller CrowdSec lui-même

Un capteur muet est pire qu'un capteur absent : on le croit actif. Sans alerte à l'écran, deux explications sont possibles. Soit tout va bien, soit plus personne ne regarde.

| Outil | Rôle | Adresse |
| --- | --- | --- |
| Prometheus | relève les chiffres du serveur central toutes les 15 secondes, les garde et déclenche les alertes | <http://127.0.0.1:9090> |
| Grafana | dessine ces chiffres | <http://127.0.0.1:3000> |

## Pourquoi interroger seulement le serveur central ?

Chaque agent lui fait signe toutes les minutes. Prometheus lit chez lui la date du dernier signe, pour toutes les machines à la fois. La VM n'a donc aucun port à ouvrir.

L'autre méthode serait d'aller lire les chiffres dans chaque machine, sur le port 6060. Essayée le 31 décembre 2026 : le poste joint la VM, mais pas les conteneurs du poste. Elle donnerait en plus les lignes lues par la VM.

## Démarrer

```bash
docker compose -f crowdsec/compose.yaml up -d
```

## Les alertes

Elles sont dans `crowdsec/mesures/alertes.yml`, et visibles sur le tableau de bord ou sur <http://127.0.0.1:9090/alerts>.

| Alerte | Question posée | Délai |
| --- | --- | --- |
| `CapteurMuet` | l'agent fait-il encore signe au serveur central ? | 5 minutes |
| `CentralInjoignable` | Prometheus arrive-t-il à lire les chiffres du serveur central ? | 2 minutes |

La seconde surveille le surveillant : si le serveur central tombe, `CapteurMuet` n'a plus de chiffres et se tait.

Essai :

```bash
multipass exec cible -- sudo systemctl stop crowdsec    # attendre 6 minutes
multipass exec cible -- sudo systemctl start crowdsec
```

## À savoir

- **Un capteur en vie peut être aveugle.** S'il ne lit plus aucun journal, il fait toujours signe. Aucune alerte ne le couvre : la nuit, zéro ligne est peut-être normal. La courbe « Lignes de journal » le montre pour le poste. Pour la VM : `multipass exec cible -- sudo cscli metrics show acquisition`.
- **Les alertes s'affichent, elles ne partent pas par message.** Il faudrait Alertmanager, ou les alertes de Grafana.
- **Le port 6060 n'a pas de mot de passe.** Ses chiffres montrent les scénarios installés et l'activité : utile à un attaquant. Il est joignable par les conteneurs du lab seulement, Juice Shop compris. En production, le réserver à Prometheus.
- **Grafana est en lecture seule, sans compte**, et ouvert sur ce poste uniquement. Un tableau se modifie dans `crowdsec/mesures/tableaux/`.
- **Une machine retirée du lab reste « muette »** tant qu'elle est inscrite : `cscli machines delete NOM`.
