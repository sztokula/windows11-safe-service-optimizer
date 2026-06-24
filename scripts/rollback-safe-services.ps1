#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Restores services, registry, and tasks from backup created by disable-safe-services.ps1
#>
$ErrorActionPreference = 'Continue'

$scriptDir = $PSScriptRoot
$repoRoot = Split-Path $scriptDir -Parent
$backupFile = Join-Path $repoRoot 'backup\services-backup.json'

if (-not (Test-Path $backupFile)) {
    Write-Host "No backup found at $backupFile" -ForegroundColor Red
    Write-Host 'Run disable-safe-services.ps1 first or place a valid backup file.' -ForegroundColor Yellow
    exit 1
}

$data = Get-Content $backupFile -Raw | ConvertFrom-Json
Write-Host '=== Rollback Safe Service Optimizer ===' -ForegroundColor Cyan
Write-Host "Backup from $($data.CreatedAt) on $($data.Machine)" -ForegroundColor DarkGray
Write-Host ''

$results = @()

foreach ($svc in $data.Services) {
    $name = $svc.Name
    $targetMode = $svc.StartMode
    $startupType = switch ($targetMode) {
        'Auto'     { 'Automatic' }
        'Manual'   { 'Manual' }
        'Disabled' { 'Disabled' }
        default    { $targetMode }
    }

    $service = Get-Service -Name $name -ErrorAction SilentlyContinue
    if (-not $service) {
        $results += [pscustomobject]@{ Item = $name; Result = 'NOT FOUND' }
        continue
    }

    try {
        if ($startupType -eq 'Disabled') {
            Stop-Service -Name $name -Force -ErrorAction SilentlyContinue
            Set-Service -Name $name -StartupType Disabled -ErrorAction Stop
        }
        else {
            Set-Service -Name $name -StartupType $startupType -ErrorAction Stop
            if ($svc.Status -eq 'Running') {
                Start-Service -Name $name -ErrorAction SilentlyContinue
            }
        }
        $results += [pscustomobject]@{ Item = $name; Result = "RESTORED $startupType" }
    }
    catch {
        $results += [pscustomobject]@{ Item = $name; Result = "FAILED $($_.Exception.Message)" }
    }
}

foreach ($reg in $data.Registry) {
  $path = $reg.Path
  $name = $reg.Name
  if (-not (Test-Path $path)) {
    $results += [pscustomobject]@{ Item = $name; Result = 'REG PATH MISSING' }
    continue
  }
  try {
    if ($reg.HadValue -eq $false) {
      Remove-ItemProperty -Path $path -Name $name -ErrorAction SilentlyContinue
      $results += [pscustomobject]@{ Item = $name; Result = 'REG REMOVED' }
    }
    else {
      Set-ItemProperty -Path $path -Name $name -Value $reg.Value -Type DWord -Force
      $results += [pscustomobject]@{ Item = $name; Result = 'REG RESTORED' }
    }
  }
  catch {
    $results += [pscustomobject]@{ Item = $name; Result = "REG FAILED $($_.Exception.Message)" }
  }
}

foreach ($task in $data.Tasks) {
  try {
    if ($task.State -eq 'Ready' -or $task.State -eq 'Running') {
      Enable-ScheduledTask -TaskName $task.TaskName -TaskPath $task.TaskPath -ErrorAction Stop | Out-Null
    }
    $results += [pscustomobject]@{ Item = $task.TaskName; Result = 'TASK RESTORED' }
  }
  catch {
    $results += [pscustomobject]@{ Item = $task.TaskName; Result = "TASK FAILED $($_.Exception.Message)" }
  }
}

$results | Sort-Object Item | Format-Table -AutoSize -Wrap
Write-Host ''
Write-Host '[OK] Rollback finished. Restart recommended.' -ForegroundColor Green
