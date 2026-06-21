# download-build.ps1 — fetch a specific old Rec Room build from Steam using
# DepotDownloader and your own Steam account (which must own Rec Room, app 471710).
#
# This downloads YOUR licensed copy of a specific build — it does not redistribute
# anything. The manifest below is the build Cold Cathode targets.
#
#   .\download-build.ps1 -Username yourSteamName
#
# Requires DepotDownloader (https://github.com/SteamRE/DepotDownloader) on PATH
# or in this folder. If you don't know the depot id, run:
#   DepotDownloader -app 471710 -username yourSteamName
# to list depots, then pass the right one with -Depot.

param(
    [Parameter(Mandatory = $true)][string]$Username,
    [string]$AppId    = "471710",                 # Rec Room on Steam
    [string]$Manifest = "7935806666775951302",    # target build manifest
    [string]$Depot    = "",                        # depot id (leave blank to be prompted)
    [string]$Out      = (Join-Path (Split-Path $PSScriptRoot -Parent) "game-build")
)

$ErrorActionPreference = "Stop"

$dd = (Get-Command DepotDownloader -ErrorAction SilentlyContinue)?.Source
if (-not $dd) { $dd = Join-Path $PSScriptRoot "DepotDownloader.exe" }
if (-not (Test-Path $dd)) {
    throw "DepotDownloader not found. Get it from https://github.com/SteamRE/DepotDownloader and put DepotDownloader.exe in tools\, or add it to PATH."
}

if (-not $Depot) {
    Write-Host "No -Depot given. Listing depots for app $AppId first..." -ForegroundColor Yellow
    & $dd -app $AppId -username $Username
    throw "Re-run with the correct -Depot <id> for manifest $Manifest."
}

New-Item -ItemType Directory -Force -Path $Out | Out-Null
Write-Host "Downloading app $AppId depot $Depot manifest $Manifest -> $Out" -ForegroundColor Green
& $dd -app $AppId -depot $Depot -manifest $Manifest -username $Username -dir $Out

# Old builds expect this next to the exe so Steam APIs initialise offline.
Set-Content -Path (Join-Path $Out "steam_appid.txt") -Value $AppId -NoNewline
Write-Host "Wrote steam_appid.txt ($AppId). Build is in $Out." -ForegroundColor Green
