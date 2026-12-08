# Installs Python, FFmpeg, NSSM (via winget) and the Python packages into .venv
. "$PSScriptRoot\_common.ps1"; Assert-Admin
function Ensure($cmd, $id) { if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) { Write-Host "Installing $id ..."; winget install --id $id -e --accept-package-agreements --accept-source-agreements } }
Ensure "python" "Python.Python.3.12"
Ensure "ffprobe" "Gyan.FFmpeg"
Ensure "nssm" "NSSM.NSSM"
Write-Host "Open a NEW PowerShell if python/ffprobe were just installed (PATH refresh), then re-run this script if it stopped here."
if (-not (Test-Path $Python)) { python -m venv $Venv }
& $Python -m pip install --upgrade pip
& $Python -m pip install -r (Join-Path $Root "requirements.txt")
if (-not (Get-Command ffprobe -ErrorAction SilentlyContinue)) { Write-Warning "ffprobe is not on PATH yet - open a new terminal." }
Write-Host "Dependencies ready." -ForegroundColor Green
