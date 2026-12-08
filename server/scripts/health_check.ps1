# Exit code 0 = healthy. Safe to run from Task Scheduler.
. "$PSScriptRoot\_common.ps1"
$ok = $true
foreach ($s in $ApiSvc, $WrkSvc) { $st = (Get-Service $s -ErrorAction SilentlyContinue).Status; Write-Host "$s : $st"; if ($st -ne "Running") { $ok = $false } }
try { $h = Invoke-RestMethod "http://127.0.0.1:8000/api/health" -TimeoutSec 8; Write-Host "API: $($h.status) v$($h.version)" } catch { Write-Host "API: DOWN ($($_.Exception.Message))" -ForegroundColor Red; $ok = $false }
$free = [math]::Round((Get-PSDrive -Name ((Get-Item $Root).PSDrive.Name)).Free / 1GB, 1)
Write-Host "Free disk: $free GB"; if ($free -lt 2) { Write-Warning "Low disk space"; $ok = $false }
if ($ok) { Write-Host "HEALTHY" -ForegroundColor Green; exit 0 } else { Write-Host "UNHEALTHY" -ForegroundColor Red; exit 1 }
