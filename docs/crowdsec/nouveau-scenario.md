# Mettre un nouveau scénario en production

Un scénario mal réglé bannit de vrais utilisateurs. On le met donc en service en trois temps : tester, observer, bloquer.

## 1. Tester

Écrire un journal d'exemple avec l'attaque **et** les cas qui ne doivent rien déclencher, puis les résultats attendus dans `crowdsec/tests/hubtest/<scénario>/scenario.assert`.

```bash
make hubtest
```

La première ligne à écrire est `len(results) == 1` : elle échoue si un cas innocent déclenche aussi une alerte.

## 2. Observer en simulation

```bash
sudo cscli simulation enable killianbelet/labapp-bf-success
sudo systemctl reload crowdsec
sudo cscli simulation status
```

Le scénario crée ses alertes, mais ses décisions portent la mention `(simul)ban` et ne sont pas transmises aux composants : personne n'est bloqué. Le `reload` est obligatoire, sans lui le réglage est ignoré.

Pour voir un faux positif, simuler une utilisatrice qui se trompe 5 fois avant de retrouver son mot de passe :

```bash
sudo bash labapp-logs.sh oubli 203.0.113.50
sudo cscli alerts list --ip 203.0.113.50
sudo cscli decisions list
```

Laisser tourner plusieurs jours sur du trafic réel, puis classer chaque alerte : vraie attaque ou erreur. S'il y a trop d'erreurs, corriger le scénario ou retirer `remediation: true` pour qu'il alerte sans bannir.

## 3. Bloquer

```bash
sudo cscli simulation disable killianbelet/labapp-bf-success
sudo systemctl reload crowdsec
```

## À savoir

- La simulation ne concerne que le scénario choisi. Les autres continuent de bannir : une force brute suivie d'une réussite déclenche aussi `labapp-bf`, dont le ban est réel.
- `cscli simulation enable --global` met **tous** les scénarios en simulation, donc plus rien n'est bloqué.
- Le réglage est dans `/etc/crowdsec/simulation.yaml`, sur la machine. Il n'est pas versionné dans ce dépôt.
