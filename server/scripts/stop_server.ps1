. "$PSScriptRoot\_common.ps1"; Assert-Admin
Stop-Service $WrkSvc -ErrorAction SilentlyContinue; Stop-Service $ApiSvc
Get-Service $ApiSvc, $WrkSvc | Format-Table Name, Status
