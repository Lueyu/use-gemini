# Install the use-gemini skill on Windows.
# Usage:
#   powershell -ExecutionPolicy Bypass -File install.ps1
#   powershell -ExecutionPolicy Bypass -File install.ps1 -TargetDir "$env:USERPROFILE\.claude\skills"
[CmdletBinding()]
param(
    [string]$TargetDir = ""
)
$ErrorActionPreference = "Stop"

$src = Join-Path $PSScriptRoot "skills\use-gemini"

if (-not $TargetDir) {
    $agents = Join-Path $env:USERPROFILE ".agents\skills"
    $claude = Join-Path $env:USERPROFILE ".claude\skills"
    if (Test-Path $agents) { $TargetDir = $agents }
    elseif (Test-Path $claude) { $TargetDir = $claude }
    else {
        $pick = Read-Host "Skills dir? [1] $agents  [2] $claude (default 1)"
        if ($pick -eq "2") { $TargetDir = $claude } else { $TargetDir = $agents }
    }
}

New-Item -ItemType Directory -Force -Path $TargetDir | Out-Null
$dest = Join-Path $TargetDir "use-gemini"

if (Test-Path $dest) {
    $bak = "$dest.bak-$(Get-Date -Format yyyyMMdd-HHmmss)"
    Write-Host "Existing skill found -> backing up to $bak" -ForegroundColor Yellow
    Move-Item $dest $bak
}

Copy-Item -Recurse $src $dest
Write-Host "Installed: $dest" -ForegroundColor Green
Write-Host "Restart your agent so it rescans the skills directory." -ForegroundColor Cyan
