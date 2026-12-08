# ONE command for the whole server setup. Run in PowerShell "as Administrator":
#   cd C:\SokhanNegar\server ; Set-ExecutionPolicy -Scope Process Bypass ; .\scripts\install_all.ps1
. "$PSScriptRoot\_common.ps1"; Assert-Admin
Write-Host "== 1/6 Installing Python, FFmpeg, NSSM ..." -ForegroundColor Cyan
& "$PSScriptRoot\install_dependencies.ps1"
if (-not (Test-Path $Python) -or -not (Get-Command nssm -ErrorAction SilentlyContinue)) {
    Write-Host "`nPython/NSSM were just installed. CLOSE this window, open PowerShell as Administrator again and run this same command once more." -ForegroundColor Yellow
    exit 0
}
Write-Host "== 2/6 Creating secret settings (.env) ..." -ForegroundColor Cyan;  & "$PSScriptRoot\setup_environment.ps1"
Write-Host "== 3/6 Creating database + admin account ..." -ForegroundColor Cyan; & "$PSScriptRoot\setup_database.ps1"
Write-Host "== 4/6 Downloading speech model (a few hundred MB) ..." -ForegroundColor Cyan; & "$PSScriptRoot\download_ai_models.ps1" -Model small
Write-Host "== 5/6 Installing Windows services ..." -ForegroundColor Cyan; & "$PSScriptRoot\install_services.ps1"
Write-Host "== 6/6 Health check ..." -ForegroundColor Cyan; Start-Sleep 6; & "$PSScriptRoot\health_check.ps1"
Write-Host "`nDone. From your phone's browser open: http://5.57.32.75:8000/api/health" -ForegroundColor Green
