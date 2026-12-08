. "$PSScriptRoot\_common.ps1"; Assert-Admin
Start-Service $ApiSvc; Start-Service $WrkSvc
Get-Service $ApiSvc, $WrkSvc | Format-Table Name, Status
