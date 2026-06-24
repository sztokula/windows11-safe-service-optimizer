# Windows 11 Safe Service Optimizer

A small PowerShell toolkit for developers who want a quieter Windows 11 without breaking Docker Desktop, WSL2, or Hyper V.

Most generic debloat scripts turn off too much at once. They often touch remote desktop, Bluetooth, print spooler, or core Hyper V services. This project takes a narrower path. It targets background noise, telemetry helpers, and push services that rarely help a solo dev machine.

## What this project does for you

You should notice fewer compatibility popups from Program Compatibility Assistant. Connected Devices Platform stops chewing memory in the background. Distributed Link Tracking and error reporting upload less data. Push notification plumbing runs less often. Game DVR and tips style registry flags move toward off. Scheduled tasks tied to CEIP and telemetry get disabled.

You keep Docker, WSL, Defender, Windows Update transfer helpers, Bluetooth, and Hyper V host services alone.

## Services touched

**PcaSvc** stops compatibility assistant popups.

**CDPSvc** reduces connected devices background sync.

**TrkWks** turns off link tracking on a standalone PC.

**WerSvc** and **wercplsupport** reduce crash reports sent to Microsoft.

**dmwappushservice** disables WAP push routing used by telemetry.

**WpnService** quiets system push notifications.

## Services never touched

vmms, HvHost, vmcompute, WSLService, WinDefend, MDCoreSvc, BITS, bthserv, TermService, SharedAccess

## Registry and tasks

Telemetry policy moves to minimal collection where the key exists. Game DVR recording is turned off through policy and user store keys. Cortana is blocked through search policy. Content delivery tips and suggestions are toned down. Tasks whose names match Telemetry, CEIP, or Customer are disabled after a backup of their prior state.

## Requirements

Windows 10 or Windows 11. PowerShell 5.1 or newer. Administrator rights. A system restore point is wise before the first run.

## Quick start

Clone the repository. Right click `run optimize.cmd` and choose Run as administrator. Reboot when finished.

```powershell
git clone https://github.com/sztokula/windows11-safe-service-optimizer.git
cd windows11-safe-service-optimizer
```

The batch file on disk is `run-optimize.cmd`. Run it as administrator.

## Manual PowerShell

```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force
.\scripts\disable-safe-services.ps1
```

## Rollback

Every optimize run writes `backup\services-backup.json` with service start modes, registry values, and task states from before the change.

Right click `run rollback.cmd` and run as administrator. The file on disk is `run-rollback.cmd`.

```powershell
.\scripts\rollback-safe-services.ps1
```

Reboot after rollback if services behave oddly.

## What you should not expect

This is not a magic fps booster. It will not free dozens of gigabytes alone. It will not replace a full privacy hardening guide. It will not uninstall bundled apps. It simply trims services and tasks that are safe to drop on a dev box with Docker.

## Tradeoffs

Toast notifications may become less reliable. Microsoft may get fewer automatic crash reports. Phone Link style sync may stop working. Windows may turn some services back on after a major update. Run the optimizer again or restore from backup if that happens.

## Project layout

```
windows11-safe-service-optimizer/
  scripts/
    disable-safe-services.ps1
    rollback-safe-services.ps1
  run-optimize.cmd
  run-rollback.cmd
  backup/          (created on first run, gitignored)
  LICENSE
  README.md
```

## Safety notes

Review the scripts before you run them. The backup file is per machine. Do not commit your local backup folder. If you use fingerprint login, read the service list before you extend it.

## License

MIT. See LICENSE file.

## Author

**Piotr Bujanowski**  
FlowSiteDev

Maintained for a real Windows dev workstation profile with Laragon, Cursor, and Docker Desktop.
