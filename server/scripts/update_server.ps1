# After copying new server files over the old ones: backup, update packages, migrate, restart.
. "$PSScriptRoot\_common.ps1"; Assert-Admin
& "$PSScriptRoot\backup_database.ps1"
Stop-Service $WrkSvc -ErrorAction SilentlyContinue; Stop-Service $ApiSvc -ErrorAction SilentlyContinue
& $Python -m pip install -r (Join-Path $Root "requirements.txt")
Push-Location $Root; & $Python manage.py initdb; Pop-Location
Start-Service $ApiSvc; Start-Service $WrkSvc
Start-Sleep 5; & "$PSScriptRoot\health_check.ps1"
