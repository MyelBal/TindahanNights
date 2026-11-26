<#
.SYNOPSIS
  Builds a copy of the game that Windows Smart App Control lets run: export\signed\ and
  export\TindahanNights_signed.zip.

.DESCRIPTION
  Smart App Control blocks unsigned programs, and an exported Godot game is unsigned (the export
  template is rewritten with the game inside). The official Godot program is code-signed, and it runs a
  game pack that sits next to it with the same name. So this ships:
    TindahanNights.exe  the official, signed Godot 4 program, renamed (the signature does not cover the name)
    TindahanNights.pck  the game (--export-pack)
  Godot loads <its own name>.pck at start, so double-clicking TindahanNights.exe starts the game.
  The script refuses to finish if the program's signature is not Valid.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\export_signed.ps1
#>
[CmdletBinding()]
param([string]$Godot)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Root       = Split-Path -Parent $PSScriptRoot
$ProjectDir = Join-Path $Root 'game'
$OutDir     = Join-Path $Root 'export\signed'
$Zip        = Join-Path $Root 'export\TindahanNights_signed.zip'

function Fail([string]$msg) {
    Write-Host "ERROR: $msg" -ForegroundColor Red
    exit 1
}

# 1. The console Godot (to export) and the windowed, signed Godot of the same version (to ship).
$wingetDir = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
if (-not $Godot) { $Godot = $env:GODOT }
if (-not $Godot) {
    $found = Get-ChildItem -Path $wingetDir -Filter 'Godot_v*_win64_console.exe' -Recurse -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending | Select-Object -First 1
    if ($found) { $Godot = $found.FullName }
}
if (-not $Godot -or -not (Test-Path $Godot)) { Fail "Godot console exe not found. Pass -Godot <path>." }
$Runner = $Godot -replace '_console\.exe$', '.exe'
if (-not (Test-Path $Runner)) { Fail "The windowed Godot exe was not found next to $Godot" }
$sig = Get-AuthenticodeSignature $Runner
if ($sig.Status -ne 'Valid') { Fail "Godot's signature is $($sig.Status), not Valid: Smart App Control would block it." }

# 2. Export the game pack.
if (Test-Path $OutDir) { Remove-Item -Recurse -Force $OutDir }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
& $Godot --headless --path $ProjectDir --export-pack 'Windows' '../export/signed/TindahanNights.pck'
if ($LASTEXITCODE -ne 0) { Fail "Godot --export-pack failed with exit code $LASTEXITCODE" }
if (-not (Test-Path (Join-Path $OutDir 'TindahanNights.pck'))) { Fail "No TindahanNights.pck was written" }

# 3. The signed program, under the game's name, and a zip of both.
Copy-Item $Runner (Join-Path $OutDir 'TindahanNights.exe')
if ((Get-AuthenticodeSignature (Join-Path $OutDir 'TindahanNights.exe')).Status -ne 'Valid') { Fail "The copied exe lost its signature" }
if (Test-Path $Zip) { Remove-Item -Force $Zip }
Compress-Archive -Path (Join-Path $OutDir '*') -DestinationPath $Zip
$mb = [math]::Round((Get-Item $Zip).Length / 1MB, 1)
Write-Host "Signed by: $($sig.SignerCertificate.Subject)"
Write-Host "Built $Zip ($mb MB): unzip both files into one folder, run TindahanNights.exe" -ForegroundColor Green
