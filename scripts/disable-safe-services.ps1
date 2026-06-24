#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Safe Windows 11 service and privacy tweaks for dev workstations.
.NOTES
    Skips Hyper-V core services (Docker Desktop / WSL2).
    Creates backup before changes for rollback-safe-services.ps1
#>
$ErrorActionPreference = 'Continue'

$scriptDir = $PSScriptRoot
$repoRoot = Split-Path $scriptDir -Parent
$backupDir = Join-Path $repoRoot 'backup'
$backupFile = Join-Path $backupDir 'services-backup.json'

$skipServices = @(
    'vmms'
    'HvHost'
    'vmcompute'
    'WSLService'
    'WinDefend'
    'MDCoreSvc'
    'BITS'
    'bthserv'
    'TermService'
    'SharedAccess'
)

$servicesToDisable = @(
  @{ Name = 'PcaSvc'; Note = 'Program Compatibility Assistant' }
  @{ Name = 'CDPSvc'; Note = 'Connected Devices Platform' }
  @{ Name = 'TrkWks'; Note = 'Distributed Link Tracking Client' }
  @{ Name = 'WerSvc'; Note = 'Windows Error Reporting' }
  @{ Name = 'wercplsupport'; Note = 'Problem Reports Control Panel' }
  @{ Name = 'dmwappushservice'; Note = 'WAP Push Message Routing' }
  @{ Name = 'WpnService'; Note = 'Windows Push Notifications' }
)

function Save-ServiceBackup {
    param([array]$Entries)
    if (-not (Test-Path $backupDir)) {
        New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
    }
    $payload = @{
        CreatedAt = (Get-Date).ToString('o')
        Machine   = $env:COMPUTERNAME
        Services  = $Entries
        Registry  = @()
        Tasks     = @()
    }
    $payload | ConvertTo-Json -Depth 6 | Set-Content -Path $backupFile -Encoding UTF8
}

function Backup-RegistryValue {
    param(
        [string]$Path,
        [string]$Name,
        [hashtable]$Store
    )
    if (-not (Test-Path $Path)) { return }
    $item = Get-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue
    if ($null -ne $item) {
        $Store += @{
            Path  = $Path
            Name  = $Name
            Value = $item.$Name
            Type  = 'DWord'
        }
    }
}

Write-Host '=== Windows 11 Safe Service Optimizer ===' -ForegroundColor Cyan
Write-Host "Backup: $backupFile" -ForegroundColor DarkGray
Write-Host ''

$backupEntries = @()
$results = @()

foreach ($entry in $servicesToDisable) {
    $name = $entry.Name
    if ($skipServices -contains $name) {
        $results += [pscustomobject]@{ Item = $name; Result = 'SKIPPED protected' }
        continue
    }

    $svc = Get-Service -Name $name -ErrorAction SilentlyContinue
    if (-not $svc) {
        $results += [pscustomobject]@{ Item = $name; Result = 'NOT FOUND' }
        continue
    }

    $cim = Get-CimInstance Win32_Service -Filter "Name='$name'" -ErrorAction SilentlyContinue
    $startMode = if ($cim) { $cim.StartMode } else { $svc.StartType.ToString() }

    $backupEntries += @{
        Name      = $name
        StartMode = $startMode
        Status    = $svc.Status.ToString()
    }

    try {
        if ($svc.Status -eq 'Running') {
            Stop-Service -Name $name -Force -ErrorAction Stop
        }
        Set-Service -Name $name -StartupType Disabled -ErrorAction Stop
        $results += [pscustomobject]@{ Item = $name; Result = 'DISABLED' }
    }
    catch {
        $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$name"
        try {
            Set-ItemProperty -Path $regPath -Name 'Start' -Value 4 -Type DWord -ErrorAction Stop
            $results += [pscustomobject]@{ Item = $name; Result = 'DISABLED registry' }
        }
        catch {
            $results += [pscustomobject]@{ Item = $name; Result = "FAILED $($_.Exception.Message)" }
        }
    }
}

$registryBackup = [System.Collections.ArrayList]@()
$registryChanges = @(
    @{
        Path  = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'
        Name  = 'AllowTelemetry'
        Value = 0
        Create = $true
    }
    @{
        Path  = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'
        Name  = 'AllowGameDVR'
        Value = 0
        Create = $true
    }
    @{
        Path  = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'
        Name  = 'AllowCortana'
        Value = 0
        Create = $true
    }
    @{
        Path  = 'HKCU:\System\GameConfigStore'
        Name  = 'GameDVR_Enabled'
        Value = 0
        Create = $false
    }
    @{
        Path  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
        Name  = 'SoftLandingEnabled'
        Value = 0
        Create = $false
    }
    @{
        Path  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
        Name  = 'SubscribedContent-338388Enabled'
        Value = 0
        Create = $false
    }
    @{
        Path  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
        Name  = 'SubscribedContent-338389Enabled'
        Value = 0
        Create = $false
    }
    @{
        Path  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
        Name  = 'SubscribedContent-310093Enabled'
        Value = 0
        Create = $false
    }
)

foreach ($reg in $registryChanges) {
    if ($reg.Create -and -not (Test-Path $reg.Path)) {
        New-Item -Path $reg.Path -Force | Out-Null
    }
    if (-not (Test-Path $reg.Path)) {
        $results += [pscustomobject]@{ Item = "$($reg.Path)\$($reg.Name)"; Result = 'PATH MISSING' }
        continue
    }

    $existing = Get-ItemProperty -Path $reg.Path -Name $reg.Name -ErrorAction SilentlyContinue
    if ($existing) {
        [void]$registryBackup.Add(@{
            Path  = $reg.Path
            Name  = $reg.Name
            Value = $existing.$($reg.Name)
            HadValue = $true
        })
    }
    else {
        [void]$registryBackup.Add(@{
            Path  = $reg.Path
            Name  = $reg.Name
            Value = $null
            HadValue = $false
        })
    }

    try {
        Set-ItemProperty -Path $reg.Path -Name $reg.Name -Value $reg.Value -Type DWord -Force
        $results += [pscustomobject]@{ Item = "$($reg.Name)"; Result = 'REGISTRY SET' }
    }
    catch {
        $results += [pscustomobject]@{ Item = "$($reg.Name)"; Result = "REG FAILED $($_.Exception.Message)" }
    }
}

$taskBackup = @()
$telemetryTasks = Get-ScheduledTask -ErrorAction SilentlyContinue |
    Where-Object { $_.TaskName -match 'Telemetry|CEIP|Customer' }

foreach ($task in $telemetryTasks) {
    $taskBackup += @{
        TaskName = $task.TaskName
        TaskPath = $task.TaskPath
        State    = $task.State.ToString()
    }
    try {
        Disable-ScheduledTask -TaskName $task.TaskName -TaskPath $task.TaskPath -ErrorAction Stop | Out-Null
        $results += [pscustomobject]@{ Item = "Task $($task.TaskName)"; Result = 'TASK DISABLED' }
    }
    catch {
        $results += [pscustomobject]@{ Item = "Task $($task.TaskName)"; Result = "TASK FAILED $($_.Exception.Message)" }
    }
}

$backupPayload = @{
    CreatedAt = (Get-Date).ToString('o')
    Machine   = $env:COMPUTERNAME
    Services  = $backupEntries
    Registry  = @($registryBackup)
    Tasks     = $taskBackup
}
if (-not (Test-Path $backupDir)) {
    New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
}
$backupPayload | ConvertTo-Json -Depth 8 | Set-Content -Path $backupFile -Encoding UTF8

Write-Host ''
$results | Sort-Object Item | Format-Table -AutoSize -Wrap
Write-Host ''
Write-Host '[OK] Backup saved for rollback' -ForegroundColor Green
Write-Host 'Restart recommended for full effect.' -ForegroundColor Yellow
