. "$PSScriptRoot\_common.ps1"; Assert-Admin
Stop-Service $WrkSvc -ErrorAction SilentlyContinue; Restart-Service $ApiSvc; Start-Service $WrkSvc
Get-Service $ApiSvc, $WrkSvc | Format-Table Name, Status
