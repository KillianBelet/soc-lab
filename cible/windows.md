# VM Windows

Une VM **Windows 11** surveillée par Wazuh, avec **Sysmon** : un outil de Microsoft qui note chaque programme lancé, par qui, et vers quelle adresse il se connecte.

Jamais Sysmon ni l'agent sur le poste lui-même : ils enregistreraient toute son activité. Le script d'installation refuse de tourner ailleurs que dans une VM Hyper-V.

## Le trajet

```text
VM windows (10.98.0.2) -> poste (10.98.0.1) -> relais Windows -> WSL (127.0.0.1) -> wazuh.manager
```

La VM a deux cartes réseau : une pour Internet, une pour Wazuh. Sur la seconde, seuls les ports 1514 et 1515 répondent. Le tableau de bord, l'API et l'indexeur restent fermés.

## Prérequis

- Windows 11 Professionnel, 4 Go de mémoire libre, 64 Go de disque au plus.
- Hyper-V. Dans PowerShell, en administrateur, puis redémarrer :

  ```powershell
  Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -All
  ```

- L'image [Windows 11 Entreprise d'évaluation](https://www.microsoft.com/en-us/evalcenter/download-windows-11-enterprise), valable 90 jours.

## 1. Créer la VM

Dans PowerShell, en administrateur :

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
$lab = wsl --cd '~' -- wslpath -w projets/soc-lab
& "$lab\cible\windows\preparer-poste.ps1" -Iso C:\chemin\vers\windows11.iso
vmconnect localhost windows
```

`Set-ExecutionPolicy` ne vaut que pour cette fenêtre. Dans la fenêtre de la VM : « Démarrer », puis appuyer tout de suite sur une touche pour lancer l'installation. Créer un compte **local** avec un mot de passe : « Options de connexion », puis « Joindre le domaine à la place ».

## 2. Installer Sysmon et l'agent

Wazuh doit tourner. Dans la même fenêtre PowerShell :

```powershell
$compte = Get-Credential    # le compte créé dans la VM
$mdp = wsl --cd '~' -- sed -n 's/^INSCRIPTION_PASSWORD=//p' projets/soc-lab/wazuh/.env
Invoke-Command -VMName windows -Credential $compte -FilePath "$lab\cible\windows\installer-agent.ps1" -ArgumentList $mdp
Remove-Variable mdp
```

Attendu : `Inscription réussie.` Le mot de passe d'inscription n'est ni affiché, ni gardé dans la VM.

| Élément | Version | Contrôle |
| --- | --- | --- |
| Agent Wazuh | 4.14.11, comme le serveur | empreinte SHA-256 |
| Sysmon | 15.31 | empreinte SHA-256 |
| Configuration Sysmon | SwiftOnSecurity, commit `1836897` | empreinte SHA-256 |

Microsoft ne publie que la dernière version de Sysmon. À la prochaine, le script s'arrêtera : vérifier la nouvelle version, puis mettre à jour l'empreinte.

## Vérifier

```powershell
Invoke-Command -VMName windows -Credential $compte {
    foreach ($port in 1514, 1515, 8443, 9200, 55000) {
        "$port " + (Test-NetConnection 10.98.0.1 -Port $port -WarningAction SilentlyContinue).TcpTestSucceeded
    }
    net user
}
```

Attendu : `True` pour 1514 et 1515, `False` pour les trois autres. Dans le tableau de bord, `net user` donne deux alertes *Discovery activity*, niveau 3 : lister les comptes est souvent le premier geste d'un intrus. La règle 92033 voit `net.exe`, lancé par PowerShell. La 92031 voit `net1.exe`, que `net.exe` lance à son tour.

Une commande comme `whoami` est bien notée par Sysmon, mais aucune règle de Wazuh ne la signale : l'événement arrive au serveur sans créer d'alerte.

## Les fausses alertes de l'agent

Mesuré le 30 décembre 2026 : des alertes 92205, niveau 9, « Powershell process created an executable file in Windows root folder ». Le fichier est `__PSScriptPolicyTest_*.ps1`, un essai que PowerShell écrit à son démarrage.

C'est l'agent Wazuh qui lance ce PowerShell, pour comparer la VM aux bonnes pratiques du CIS (SCA). Pour savoir qui a lancé un programme, lire `ParentImage` dans l'événement Sysmon numéro 1 :

```powershell
Invoke-Command -VMName windows -Credential $compte {
    Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Sysmon/Operational'; Id=1} |
        Where-Object Message -like '*SysWOW64\WindowsPowerShell*' | Select-Object -First 3 |
        ForEach-Object { ($_.Message -split "`r?`n") -match '^(UtcTime|CommandLine|ParentImage):'; '---' }
}
```

Note CIS de la VM neuve : 24 %.

## Dépannage

- **Aucune alerte dans le tableau de bord** : retirer l'étiquette `rule.level`, qui cache les niveaux bas.
- **Le port 1515 ne répond pas** : vérifier que Wazuh tourne, puis relancer `preparer-poste.ps1`. Il remet le relais en place sans toucher à la VM.
- **Mémoire** : arrêter la VM après chaque séance, `Stop-VM windows`.

## Tout retirer

Dans PowerShell, en administrateur. La VM et son disque sont effacés :

```powershell
Stop-VM windows -TurnOff
$disque = (Get-VMHardDiskDrive -VMName windows).Path
Remove-VM windows -Force
Remove-Item $disque
Remove-NetFirewallRule -DisplayName 'SOC Lab : agents Wazuh'
foreach ($port in 1514, 1515) { netsh interface portproxy delete v4tov4 listenaddress=10.98.0.1 listenport=$port }
Remove-VMSwitch soc-lab -Force
```
