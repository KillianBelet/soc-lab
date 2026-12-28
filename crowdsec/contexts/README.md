# Contexte des alertes

Un contexte joint des informations à chaque alerte. Sans lui, l'analyste sait **qui** attaque. Avec lui, il sait aussi **quel compte** est visé.

| Fichier | Ajoute |
| --- | --- |
| `labapp.yaml` | `target_user` : le compte visé sur `labapp` |

## Installer sur la VM cible

```bash
multipass transfer crowdsec/contexts/labapp.yaml cible:/home/ubuntu/labapp-contexte.yaml
multipass exec cible -- sudo install -D -m 644 /home/ubuntu/labapp-contexte.yaml /etc/crowdsec/contexts/labapp.yaml
multipass exec cible -- sudo systemctl reload crowdsec
```

## Vérifier

```bash
multipass exec cible -- sudo bash /home/ubuntu/labapp-logs.sh bruteforce 203.0.113.60
sleep 5
multipass exec cible -- sudo cscli alerts list --ip 203.0.113.60
multipass exec cible -- sudo cscli alerts inspect ID
```

Remplacer `ID` par le numéro du tableau. Attendu, à la fin : `Context`, avec `target_user` et `claire`.

Le contexte ne s'ajoute qu'aux nouvelles alertes, pas aux anciennes.
