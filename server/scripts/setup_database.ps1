# Creates tables (SQLite by default) and the first admin account (+ optional 2FA)
. "$PSScriptRoot\_common.ps1"
Push-Location $Root
& $Python manage.py initdb
$name = Read-Host "Admin username"
$totp = Read-Host "Enable two-factor (TOTP) for this admin? (y/N)"
if ($totp -eq "y") { & $Python manage.py create-admin $name --totp } else { & $Python manage.py create-admin $name }
Pop-Location
