# Fiche réflexe : bloquer ou débloquer en urgence

Version : CrowdSec 1.8.3 en Docker. Dans un terminal, à la racine du dépôt, créer d'abord un raccourci valable jusqu'à sa fermeture :

```bash
cs() { docker compose -f crowdsec/compose.yaml exec -T crowdsec cscli "$@"; }
```

## Débloquer quelqu'un

1. Chercher pourquoi il est bloqué. `-a` ajoute les adresses venues de la liste communautaire, masquées par défaut :

   ```bash
   cs decisions list -a --ip 203.0.113.50
   ```

2. Regarder les colonnes `Reason` (la raison) et `Scope:Value` (une adresse seule, ou toute une plage).
3. Débloquer, puis vérifier que la première commande ne renvoie plus rien :

   ```bash
   cs decisions delete --ip 203.0.113.50
   ```

4. S'il doit ne plus jamais être bloqué : [autoriser.md](autoriser.md).

**Piège** : si le blocage porte sur une plage (`Range:203.0.113.0/24`), cette commande lève le blocage de **toute** la plage, pas seulement de cette adresse. Pour garder le reste bloqué, bloquer à nouveau des plages plus petites, sans cette adresse.

## Bloquer quelqu'un

```bash
cs decisions add --ip 203.0.113.50 --duration 2h --reason "incident 42 : vol de compte"
cs decisions add --range 198.51.100.0/24 --duration 30m --type captcha --reason "plage suspecte"
```

- **Toujours mettre `--reason`.** Sans raison, personne ne saura dans trois mois s'il faut garder ce blocage.
- **Commencer par une durée courte.** Prolonger est facile, réparer un blocage trop large l'est moins.
- **Pour une plage, préférer le captcha** : elle contient souvent des visiteurs innocents.
- Une adresse de l'allowlist est refusée, tout comme une plage qui en contient une. `--bypass-allowlist` force le blocage, et l'adresse autorisée est alors bloquée elle aussi.

OpenResty applique la décision en une ou deux secondes.

## Bloquer une liste d'adresses

Un partenaire envoie un fichier avec une adresse par ligne :

```bash
cs decisions import -i - --format values --duration 1h --reason "liste du partenaire" <liste.txt
cs decisions list --origin cscli-import
```

Les adresses de l'allowlist sont sautées et signalées. Pour tout annuler d'un coup :

```bash
cs decisions delete --origin cscli-import
```

## D'où vient une décision ?

Colonne `Source` du tableau, filtre `--origin` :

| Origine | Décidée par |
| --- | --- |
| `crowdsec` | un scénario, puis un profil |
| `cscli` | une personne, à la main |
| `cscli-import` | une personne, avec un fichier |
| `CAPI` | la liste communautaire de CrowdSec |
| `lists` | une liste à laquelle on s'est abonné |

## À éviter

`cs decisions delete --all` lève tous les blocages, y compris ceux des vraies attaques en cours.
