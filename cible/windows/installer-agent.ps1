# Installe Sysmon et l'agent Wazuh dans la VM Windows, puis l'inscrit dans le groupe windows-lab.
# À lancer depuis le poste avec Invoke-Command : voir cible/windows.md.
param([Parameter(Mandatory)][string]$MotDePasse)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$serveur = '10.98.0.1'
$adresse = '10.98.0.2'
$agent = Join-Path ${env:ProgramFiles(x86)} 'ossec-agent'
$cles = Join-Path $agent 'client.keys'

# Sysmon note tous les programmes lancés : jamais sur un vrai poste.
if ((Get-CimInstance Win32_ComputerSystem).Model -ne 'Virtual Machine') {
    throw 'Refus : ce script est prévu pour la VM Hyper-V, pas pour le poste.'
}
if ((Test-Path $cles) -and (Get-Item $cles).Length -gt 0) {
    Write-Output 'Cette machine est déjà inscrite. Rien à faire.'
    return
}

function Get-FichierVerifie($Url, $Nom, $Sha256) {
    $chemin = Join-Path $dossier $Nom
    Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $chemin
    if ((Get-FileHash $chemin -Algorithm SHA256).Hash -ne $Sha256) {
        throw "$Nom ne correspond pas au fichier attendu : installation arrêtée."
    }
    $chemin
}

function Invoke-Installation($Programme, $Arguments) {
    $code = (Start-Process $Programme -ArgumentList $Arguments -Wait -PassThru -WindowStyle Hidden).ExitCode
    if ($code -ne 0) { throw "$Programme a échoué, code $code." }
}

Write-Output "1. Réseau : $adresse"
if (-not (Get-NetIPAddress -IPAddress $adresse -ErrorAction SilentlyContinue)) {
    # La carte du réseau privé est celle qui n'a pas de passerelle.
    $carte = Get-NetIPConfiguration | Where-Object { -not $_.IPv4DefaultGateway } | Select-Object -First 1
    if (-not $carte) { throw 'Carte du réseau soc-lab introuvable.' }
    New-NetIPAddress -InterfaceIndex $carte.InterfaceIndex -IPAddress $adresse -PrefixLength 24 | Out-Null
    Start-Sleep -Seconds 5
}
if (-not (Test-NetConnection $serveur -Port 1515 -WarningAction SilentlyContinue).TcpTestSucceeded) {
    throw "Le port 1515 de $serveur ne répond pas : démarrer Wazuh, puis relancer preparer-poste.ps1 sur le poste."
}

$dossier = Join-Path $env:TEMP 'soc-lab'
New-Item -ItemType Directory -Force $dossier | Out-Null

Write-Output '2. Sysmon 15.31, avec la configuration de SwiftOnSecurity'
if (-not (Get-Service Sysmon64 -ErrorAction SilentlyContinue)) {
    $regles = Get-FichierVerifie `
        'https://raw.githubusercontent.com/SwiftOnSecurity/sysmon-config/1836897f12fbd6a0a473665ef6abc34a6b497e31/sysmonconfig-export.xml' `
        'sysmon.xml' '055FEBC600E6D7448CDF3812307275912927A62B1F94D0D933B64B294BC87162'
    # Microsoft ne publie que la dernière version : si le fichier change, l'empreinte est à revoir.
    $archive = Get-FichierVerifie 'https://download.sysinternals.com/files/Sysmon.zip' `
        'sysmon.zip' '7F9A33D68973834B02F0B37409AAF46F1D0B69E5F2EA3B1B5006B48B9DA8660C'
    Expand-Archive $archive -DestinationPath $dossier -Force
    Invoke-Installation (Join-Path $dossier 'Sysmon64.exe') "-accepteula -i `"$regles`""
}

Write-Output '3. Agent Wazuh 4.14.11'
$paquet = Get-FichierVerifie 'https://packages.wazuh.com/4.x/windows/wazuh-agent-4.14.11-1.msi' `
    'wazuh-agent.msi' '6927D6579A87C8AD2DE09DEC99BFBFB233271260BC670FBA6199555313EBBB4B'
Invoke-Installation 'msiexec.exe' `
    "/i `"$paquet`" /q WAZUH_MANAGER=$serveur WAZUH_AGENT_NAME=windows WAZUH_AGENT_GROUP=windows-lab"

Write-Output '4. Inscription'
# Dans un fichier plutôt que dans la commande msiexec : Sysmon note les commandes, mot de passe compris.
$secret = Join-Path $agent 'authd.pass'
try {
    [IO.File]::WriteAllText($secret, "$MotDePasse`n")
    Start-Service WazuhSvc
    foreach ($essai in 1..30) {
        if ((Test-Path $cles) -and (Get-Item $cles).Length -gt 0) { break }
        Start-Sleep -Seconds 2
    }
} finally {
    # L'agent a maintenant sa propre clé : le mot de passe ne sert plus.
    Remove-Item $secret -Force -ErrorAction SilentlyContinue
}
if (-not (Test-Path $cles) -or (Get-Item $cles).Length -eq 0) {
    Stop-Service WazuhSvc
    Get-Content (Join-Path $agent 'ossec.log') | Select-String 'ERROR' | Select-Object -Last 3
    throw 'Inscription refusée.'
}
Remove-Item $dossier -Recurse -Force
Write-Output 'Inscription réussie.'
