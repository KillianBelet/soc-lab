# Scénarios maison

| Fichier | Type de seau | Déclenche quand |
| --- | --- | --- |
| `labapp-bf.yaml` | `leaky` | une IP échoue 6 fois de suite sur `labapp`, trop vite pour que le seau se vide |
| `labapp-bf-success.yaml` | `conditional` | une IP réussit à se connecter après au moins 5 échecs récents |

Les deux demandent un ban (`remediation: true`). Ils ont besoin du parseur [`labapp-logs`](../parsers/README.md), qui remplit `source_ip` et `log_type`.

## Lire les réglages

- **`labapp-bf`** : le seau contient 5 échecs et en perd un toutes les 10 secondes. Le 6e échec rapproché déborde. Limite connue : un attaquant qui essaie toutes les 11 secondes ne déborde jamais.
- **`labapp-bf-success`** : la taille du seau est illimitée (`capacity: -1`), c'est la `condition` qui décide. Elle exige que le dernier événement soit la réussite : une connexion réussie suivie de 5 erreurs ne déclenche rien.
- **`blackhole: 1m`** : après une alerte, la même IP est ignorée une minute, pour ne pas répéter l'alerte.

Attention, `labapp-bf-success` peut viser un utilisateur légitime qui se trompe 5 fois avant de réussir. L'essayer en simulation avant de le rendre bloquant : voir [mettre un scénario en production](../../docs/crowdsec/nouveau-scenario.md).

## Essayer sans la VM

```bash
export LABAPP_LOG=/tmp/labapp/auth.log
rm -f "$LABAPP_LOG"
scripts/labapp-logs.sh normal
scripts/labapp-logs.sh bruteforce 203.0.113.7
scripts/labapp-logs.sh bruteforce-puis-succes 203.0.113.8
scripts/rejeu.sh labapp "$LABAPP_LOG"
```

Attendu, trois alertes : `labapp-bf` pour les deux adresses, `labapp-bf-success` pour `203.0.113.8` seulement. Rien pour le trafic normal (`198.51.100.x`).

## Tester

```bash
make hubtest
```

Attendu : `labapp-bf ✅ 10` et `labapp-bf-success ✅ 10`. Chaque journal d'exemple contient une seule attaque, entourée de cas qui ne doivent rien déclencher : trafic normal, 5 échecs seulement, attaque lente, réussite suivie d'échecs.

## Installer sur la VM cible

Le parseur `labapp-logs` doit déjà être installé.

```bash
for s in labapp-bf labapp-bf-success; do
  multipass transfer "crowdsec/scenarios/$s.yaml" "cible:/home/ubuntu/$s.yaml"
  multipass exec cible -- sudo install -m 644 "/home/ubuntu/$s.yaml" "/etc/crowdsec/scenarios/$s.yaml"
done
multipass exec cible -- sudo systemctl restart crowdsec
multipass exec cible -- sudo cscli scenarios list | grep killianbelet
```

## Publier sur le Hub

Les labels suivent la taxonomie du Hub (`behavior: generic:bruteforce`, techniques MITRE T1110 et T1078). Il manquerait une collection qui les regroupe avec le parseur.
