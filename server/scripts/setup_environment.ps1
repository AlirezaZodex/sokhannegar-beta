# Creates .env with freshly generated secrets (never overwrites an existing .env)
. "$PSScriptRoot\_common.ps1"
$envFile = Join-Path $Root ".env"
if (Test-Path $envFile) { Write-Host ".env already exists - left untouched."; exit 0 }
$bytes = New-Object byte[] 48; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$secret = [Convert]::ToBase64String($bytes).Replace("+","-").Replace("/","_").TrimEnd("=")
(Get-Content (Join-Path $Root ".env.example")) -replace "__GENERATED__", $secret | Set-Content $envFile -Encoding UTF8
# restrict the file to Administrators + SYSTEM
icacls $envFile /inheritance:r /grant:r "Administrators:F" "SYSTEM:F" | Out-Null
Write-Host ".env created at $envFile" -ForegroundColor Green
