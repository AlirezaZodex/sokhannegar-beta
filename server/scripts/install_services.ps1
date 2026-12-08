# Installs API + Worker as Windows services that start automatically and restart on failure.
. "$PSScriptRoot\_common.ps1"; Assert-Admin
$nssm = Get-Nssm
if (-not (Test-Path $Python)) { throw "Run install_dependencies.ps1 first." }
if (-not (Test-Path (Join-Path $Root ".env"))) { throw "Run setup_environment.ps1 first." }
$logs = Join-Path $Root "logs"; New-Item -ItemType Directory -Force $logs | Out-Null
function Install-Svc($name, $svcArgs) {
    if (Get-Service $name -ErrorAction SilentlyContinue) { & $nssm stop $name | Out-Null; & $nssm remove $name confirm | Out-Null }
    & $nssm install $name $Python $svcArgs | Out-Null
    & $nssm set $name AppDirectory $Root | Out-Null
    & $nssm set $name Start SERVICE_AUTO_START | Out-Null
    & $nssm set $name AppExit Default Restart | Out-Null
    & $nssm set $name AppRestartDelay 5000 | Out-Null
    & $nssm set $name AppStdout (Join-Path $logs "$name.out.log") | Out-Null
    & $nssm set $name AppStderr (Join-Path $logs "$name.err.log") | Out-Null
    & $nssm set $name AppRotateFiles 1 | Out-Null
    & $nssm set $name AppRotateBytes 5000000 | Out-Null
    sc.exe failure $name reset= 86400 actions= restart/5000/restart/15000/restart/60000 | Out-Null
}
Install-Svc $ApiSvc "-m uvicorn app.main:app --host 0.0.0.0 --port 8000 --workers 1"
Install-Svc $WrkSvc "worker.py"
& $nssm set $WrkSvc DependOnService $ApiSvc | Out-Null
if (-not (Get-NetFirewallRule -DisplayName "SokhanNegar API" -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -DisplayName "SokhanNegar API" -Direction Inbound -Protocol TCP -LocalPort 8000 -Action Allow | Out-Null
}
Start-Service $ApiSvc; Start-Service $WrkSvc
Write-Host "Services installed and started. Port 8000 opened. (Do NOT open database ports.)" -ForegroundColor Green
