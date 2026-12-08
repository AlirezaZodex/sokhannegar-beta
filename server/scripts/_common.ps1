# Shared helpers (dot-sourced by the other scripts)
$ErrorActionPreference = "Stop"
$Root   = Split-Path -Parent $PSScriptRoot
$Venv   = Join-Path $Root ".venv"
$Python = Join-Path $Venv "Scripts\python.exe"
$ApiSvc = "SokhanNegarAPI"
$WrkSvc = "SokhanNegarWorker"
function Assert-Admin {
    $p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw "Run this script in an elevated (Administrator) PowerShell." }
}
function Get-Nssm {
    $c = Get-Command nssm -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    $local = Join-Path $Root "tools\nssm.exe"
    if (Test-Path $local) { return $local }
    throw "NSSM not found. Run: winget install NSSM.NSSM   (or download nssm.exe from https://nssm.cc and put it in $Root\tools)"
}
