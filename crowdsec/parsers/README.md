# Parseurs maison

| Fichier | Rôle |
| --- | --- |
| `s01-parse/labapp-logs.yaml` | Journaux d'authentification JSON de `labapp` : remplit `source_ip`, `target_user` et `log_type` (`labapp_login_failed`, `labapp_login_success`) |
| `s02-enrich/lab-whitelist.yaml` | Liste blanche : ignore la sonde de supervision de Juice Shop. Chargée par `compose.yaml` |

## Installer sur la VM cible

Depuis le poste, à la racine du dépôt. La source `cible/acquis.d/labapp.yaml` doit déjà être dans `/etc/crowdsec/acquis.d/`.

```bash
multipass transfer crowdsec/parsers/s01-parse/labapp-logs.yaml cible:/home/ubuntu/labapp-logs.yaml
multipass exec cible -- sudo install -m 644 /home/ubuntu/labapp-logs.yaml /etc/crowdsec/parsers/s01-parse/labapp-logs.yaml
multipass exec cible -- sudo systemctl restart crowdsec
```

## Vérifier

```bash
multipass transfer scripts/labapp-logs.sh cible:/home/ubuntu/labapp-logs.sh
multipass exec cible -- sudo bash /home/ubuntu/labapp-logs.sh bruteforce 203.0.113.7
multipass exec cible -- sudo bash -c 'cscli explain -v --type labapp --log "$(tail -n 1 /var/log/labapp/auth.log)"'
multipass exec cible -- sudo cscli metrics show acquisition
```

Attendu : `killianbelet/labapp-logs` en vert à `s01-parse`, puis 10 lignes lues et 10 parsées pour `file:/var/log/labapp/auth.log`.

## Tester sans la VM

```bash
make hubtest
```

Attendu : `labapp-logs ✅ 27`. Le test compare le résultat du parseur sur 5 lignes d'exemple aux affirmations de `../tests/hubtest/labapp-logs/parser.assert`. La CI le lance à chaque demande de fusion.
