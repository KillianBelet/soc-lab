# Pipeline de parsing CrowdSec
 
Comment une ligne de journal devient un événement exploitable par un scénario, sur 5 lignes réelles du lab (CrowdSec 1.8.3, 24 décembre 2026).
 
## Vue d'ensemble
 
```mermaid
flowchart TD
  J["Journal : fichier, journald ou docker"] --> A["Acquisition : lit la ligne, ajoute le label type"]
  A --> S0["s00-raw : déballe<br/>program, message"]
  S0 --> S1["s01-parse : comprend<br/>source_ip, log_type"]
  S1 --> S2["s02-enrich : complète<br/>date, pays, détails HTTP"]
  S2 --> SC["Scénarios : jugent"]
  SC --> AL["Alerte, puis décision"]
  S1 -.->|"aucun parseur ne reconnaît la ligne"| X["Ligne non parsée : aucune détection"]
```
 
| Étape | Question | Champs remplis |
| --- | --- | --- |
| `s00-raw` | Quel programme a écrit la ligne ? | `evt.Parsed.program`, `evt.Parsed.message` |
| `s01-parse` | Qui a fait quoi ? | `evt.Meta.source_ip`, `evt.Meta.log_type` |
| `s02-enrich` | Que peut-on ajouter ? | `evt.Enriched`, `evt.Meta.timestamp` |
 
- `evt.Parsed` : tous les morceaux découpés dans la ligne.
- `evt.Meta` : ce que les scénarios utilisent. Sans `source_ip`, aucun scénario par IP ne peut fonctionner.
- `evt.Enriched` : ce que la ligne ne disait pas (date normalisée, GeoIP).
 
À `s00-raw`, deux parseurs se partagent le travail :
 
- `syslog-logs` si `type: syslog` : le nom du programme est dans l'en-tête de la ligne ;
- `non-syslog` pour les autres types : le `type` lui-même devient le nom du programme.
 
## Les 5 lignes
 
| Ligne | `s00-raw` | `s01-parse` | `log_type` | Scénarios intéressés |
| --- | --- | --- | --- | --- |
| 1. SSH ratée | `syslog-logs` | `sshd-logs` | `ssh_failed-auth` | 6 |
| 2. SSH réussie | `syslog-logs` | `sshd-success-logs` | `auth_success` | 2 |
| 3. nginx 200 | `non-syslog` | `nginx-logs` | `http_access-log` | 1 |
| 4. nginx 404 | `non-syslog` | `nginx-logs` | `http_access-log` | 2 |
| 5. Juice Shop | `non-syslog` | **aucun** | aucun | 0 |
 
### 1. Connexion SSH ratée
 
```text
Dec 24 15:29:51 cible sshd[3902]: Invalid user intrus from 10.97.0.1 port 36154
```
 
- **s00** : `program: sshd`, `message: Invalid user intrus from 10.97.0.1 port 36154`.
- **s01** : `source_ip: 10.97.0.1`, `target_user: intrus`, `log_type: ssh_failed-auth`, `service: ssh`.
- **s02** : date normalisée. `geoip-enrich` ne s'applique pas : l'adresse est privée.
- **Scénarios** : `ssh-bf`, `ssh-slow-bf`, `ssh-time-based-bf` et leurs variantes `_user-enum`. Une ligne alimente donc 6 seaux.
 
### 2. Connexion SSH réussie
 
```text
Dec 24 16:02:06 cible sshd[4427]: Accepted publickey for ubuntu from 10.97.0.1 port 36060 ssh2: RSA SHA256:...
```
 
- **s01** : `sshd-logs` ne la reconnaît pas, `sshd-success-logs` si. `user: ubuntu`, `log_type: auth_success`.
- **Scénarios** : `ssh-time-based-bf` et sa variante. Une réussite y annule le seau de l'IP (`cancel_on`), ce qui limite les faux positifs.
 
### 3. nginx, page trouvée
 
```text
10.97.0.1 - - [24/Dec/2026:15:29:51 +0100] "GET / HTTP/1.1" 200 615 "-" "curl/8.18.0"
```
 
- **s00** : pas d'en-tête syslog, donc `program: nginx` vient du label `type`.
- **s01** : `source_ip`, `http_path: /`, `http_status: 200`, `http_verb: GET`, `http_user_agent`.
- **s02** : `http-logs` ajoute le détail du chemin et `static_ressource: false`.
- **Scénario** : `http-crawl-non_statics`.
 
### 4. nginx, page absente
 
```text
10.97.0.1 - - [24/Dec/2026:15:29:51 +0100] "GET /absent HTTP/1.1" 404 162 "-" "curl/8.18.0"
```
 
Même parcours, avec `http_status: 404`. Un scénario de plus s'y intéresse : `http-probing`, qui suit les 404, 403 et 400.
 
### 5. Juice Shop, ligne non parsée
 
```text
info: Server listening on port 3000
```
 
- **s00** : `program: juice-shop`, repris du label `type`.
- **s01** : échec. `nginx-logs` attend un programme `nginx`, les deux parseurs SSH attendent `sshd`.
- **Conséquence** : ni `source_ip` ni `log_type`, donc aucune détection possible sur cette source.
 
## Lire un parseur : `crowdsecurity/sshd-logs`
 
Extrait réduit à la partie qui traite la ligne 1 :
 
```yaml
filter: "evt.Parsed.program in ['sshd-session', 'sshd']"
onsuccess: next_stage
nodes:
  - grok:
      name: "SSHD_INVALID_USER"
      apply_on: message
      statics:
        - meta: log_type
          value: ssh_failed-auth
statics:
  - meta: source_ip
    expression: "evt.Parsed.sshd_client_ip"
```
 
| Mot-clé | Rôle |
| --- | --- |
| `filter` | La ligne est-elle pour ce parseur ? |
| `grok` | Modèle de texte qui découpe le message |
| `statics` | Champs à remplir quand le parseur réussit |
| `onsuccess` | `next_stage` : passer à l'étape suivante |
 
## Piège : le fuseau horaire
 
L'en-tête syslog ne contient pas de fuseau. La ligne 1, écrite à 15:29:51 heure de Paris, devient `15:29:51Z` (UTC) dans `cscli explain` : une heure de trop. nginx écrit `+0100`, sa date est donc juste. À prendre en compte avant de rejouer d'anciens journaux ou de croiser deux sources.
 
## Reproduire
 
```bash
# Dans la VM cible
sudo cscli explain --type syslog -v --log 'Dec 24 15:29:51 cible sshd[3902]: Invalid user intrus from 10.97.0.1 port 36154'
sudo cscli explain --type nginx --file /var/log/nginx/access.log
 
# Sur le poste, depuis crowdsec/
docker compose exec crowdsec cscli explain --type juice-shop -v --log 'info: Server listening on port 3000'
```
 
`cscli explain` est un essai à blanc : il ne crée ni alerte ni décision. Attendu : `parser success` pour les lignes 1 à 4, `parser failure` à `s01-parse` pour la ligne 5.
 
Méthode de lecture :
 
1. `parser success` ou `parser failure` ?
2. En cas d'échec, à quelle étape ?
3. En cas de succès, `source_ip` et `log_type` sont-ils remplis ?
4. Quels scénarios sont listés ? Un scénario listé reçoit la ligne ; il ne déclenche d'alerte que si son seau déborde.