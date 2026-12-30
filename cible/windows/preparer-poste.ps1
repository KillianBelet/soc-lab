# Prépare le poste Windows : réseau privé, passage vers Wazuh, puis VM « windows ».
# À lancer dans PowerShell, en administrateur :
#   .\preparer-poste.ps1 -Iso C:\chemin\vers\windows11.iso
# Relancé, il ne refait que ce qui manque.
param([Parameter(Mandatory)][string]$Iso)
$ErrorActionPreference = 'Stop'

$nom = 'windows'
$reseau = 'soc-lab'
$adressePoste = '10.98.0.1'
$ports = 1514, 1515

$moi = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $moi.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Ouvrir PowerShell en administrateur, puis relancer.'
}
if (-not (Get-Command Get-VM -ErrorAction SilentlyContinue)) {
    throw 'Hyper-V est absent : voir cible/windows.md.'
}
if (-not (Test-Path -LiteralPath $Iso -PathType Leaf)) { throw "Fichier introuvable : $Iso" }
$Iso = (Resolve-Path -LiteralPath $Iso).ProviderPath

Write-Host "1. Réseau privé $reseau, entre le poste et la VM"
if (-not (Get-VMSwitch -Name $reseau -ErrorAction SilentlyContinue)) {
    New-VMSwitch -Name $reseau -SwitchType Internal | Out-Null
}
$carte = "vEthernet ($reseau)"
if (-not (Get-NetIPAddress -IPAddress $adressePoste -ErrorAction SilentlyContinue)) {
    New-NetIPAddress -InterfaceAlias $carte -IPAddress $adressePoste -PrefixLength 24 | Out-Null
}
# Windows vérifie d'abord que l'adresse est libre. Un relais créé avant n'écouterait pas.
foreach ($essai in 1..20) {
    if ((Get-NetIPAddress -IPAddress $adressePoste).AddressState -eq 'Preferred') { break }
    Start-Sleep -Seconds 1
}

Write-Host "2. Passage vers Wazuh : ports $($ports -join ' et ') seulement"
# Wazuh écoute dans WSL, sur 127.0.0.1. Windows y relaie ce qui arrive du réseau privé.
foreach ($port in $ports) {
    # Retiré puis recréé : c'est ce qui le remet en écoute s'il s'était endormi.
    netsh interface portproxy delete v4tov4 listenaddress=$adressePoste listenport=$port | Out-Null
    netsh interface portproxy add v4tov4 listenaddress=$adressePoste listenport=$port `
        connectaddress=127.0.0.1 connectport=$port | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Le relais du port $port a échoué." }
    foreach ($essai in 1..10) {
        $ecoute = Get-NetTCPConnection -LocalAddress $adressePoste -LocalPort $port -State Listen -ErrorAction SilentlyContinue
        if ($ecoute) { break }
        Start-Sleep -Seconds 1
    }
    if (-not $ecoute) { throw "Le relais du port $port n'écoute pas sur $adressePoste." }
}
$regle = 'SOC Lab : agents Wazuh'
if (-not (Get-NetFirewallRule -DisplayName $regle -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -DisplayName $regle -Direction Inbound -Action Allow -Protocol TCP `
        -LocalAddress $adressePoste -LocalPort $ports -RemoteAddress '10.98.0.0/24' | Out-Null
}

Write-Host "3. VM $nom : 4 Go de mémoire, 2 processeurs, disque de 64 Go au plus"
if (Get-VM -Name $nom -ErrorAction SilentlyContinue) {
    Write-Host '   Elle existe déjà. Rien à faire.'
    return
}
$disque = Join-Path (Get-VMHost).VirtualHardDiskPath "$nom.vhdx"
New-VM -Name $nom -Generation 2 -MemoryStartupBytes 4GB -SwitchName 'Default Switch' `
    -NewVHDPath $disque -NewVHDSizeBytes 64GB | Out-Null
Set-VM -Name $nom -ProcessorCount 2 -StaticMemory -AutomaticStartAction Nothing `
    -AutomaticStopAction ShutDown -AutomaticCheckpointsEnabled $false
# Deuxième carte réseau : la première donne Internet, celle-ci mène à Wazuh.
Add-VMNetworkAdapter -VMName $nom -SwitchName $reseau
# Windows 11 exige une puce de sécurité (TPM) : Hyper-V en simule une.
Set-VMKeyProtector -VMName $nom -NewLocalKeyProtector
Enable-VMTPM -VMName $nom
$lecteur = Add-VMDvdDrive -VMName $nom -Path $Iso -Passthru
Set-VMFirmware -VMName $nom -FirstBootDevice $lecteur
Write-Host "Prêt. Ouvrir la VM : vmconnect localhost $nom"
