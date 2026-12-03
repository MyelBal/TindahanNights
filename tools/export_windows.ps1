<#
.SYNOPSIS
  Exports the game as a single Windows .exe (PCK embedded) to export\TindahanNights.exe.

.DESCRIPTION
  Runs:  <godot> --headless --path game --export-release "Windows" ../export/TindahanNights.exe
  using the "Windows" preset in game\export_presets.cfg.
  Needs the matching export templates; install them with tools\install_export_templates.ps1.

.PARAMETER Godot
  Path to the Godot console exe. Defaults to $env:GODOT, then the WinGet install location,
  then any godot*console*.exe on PATH.

.PARAMETER DebugBuild
  Export a debug build (--export-debug) instead of release.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\export_windows.ps1
#>
[CmdletBinding()]
param(
    [string]$Godot,
    [switch]$DebugBuild
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Root       = Split-Path -Parent $PSScriptRoot
$ProjectDir = Join-Path $Root 'game'
$OutRel     = '../export/TindahanNights.exe'          # relative to the project dir, as Godot expects
$OutFile    = Join-Path $Root 'export\TindahanNights.exe'
$Preset     = 'Windows'

function Fail([string]$msg) {
    Write-Host "ERROR: $msg" -ForegroundColor Red
    exit 1
}

# 1. Find Godot.
if (-not $Godot) { $Godot = $env:GODOT }
if (-not $Godot) {
    $wingetDir = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
    $found = Get-ChildItem -Path $wingetDir -Filter 'Godot_v*_win64_console.exe' -Recurse -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending | Select-Object -First 1
    if ($found) { $Godot = $found.FullName }
}
if (-not $Godot) {
    $cmd = Get-Command 'godot*console*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { $Godot = $cmd.Source }
}
if (-not $Godot -or -not (Test-Path $Godot)) {
    Fail "Godot console exe not found. Pass -Godot <path> or set the GODOT environment variable."
}

if (-not (Test-Path (Join-Path $ProjectDir 'project.godot'))) { Fail "No project.godot in $ProjectDir" }
if (-not (Test-Path (Join-Path $ProjectDir 'export_presets.cfg'))) { Fail "No export_presets.cfg in $ProjectDir" }

# 2. Check export templates for this exact Godot version (e.g. "4.7.2.stable").
$verOut = (& $Godot --version 2>$null | Select-Object -Last 1)
if (-not $verOut) { Fail "Could not read the Godot version from $Godot" }
$parts = $verOut.Trim().Split('.')
$verDir = ($parts | Select-Object -First 4) -join '.'          # 4.7.2.stable
if ($parts.Count -ge 3 -and $parts[2] -notmatch '^\d+$') {
    $verDir = ($parts | Select-Object -First 3) -join '.'      # 4.7.stable style (x.y.0)
}
# A self-contained Godot (a "_sc_" file beside the exe, as D:\DevTools\Godot) keeps its templates in its own
# editor_data folder instead of %APPDATA%.
$scDir = Split-Path $Godot -Parent
$tplDir = if (Test-Path (Join-Path $scDir '_sc_')) { Join-Path $scDir "editor_data\export_templates\$verDir" } `
    else { Join-Path $env:APPDATA "Godot\export_templates\$verDir" }
$kind = if ($DebugBuild) { 'debug' } else { 'release' }
$tpl = Join-Path $tplDir "windows_${kind}_x86_64.exe"
if (-not (Test-Path $tpl)) {
    Write-Host "ERROR: Godot export templates for $verDir are not installed." -ForegroundColor Red
    Write-Host "  Missing: $tpl"
    Write-Host "  Install: powershell -ExecutionPolicy Bypass -File tools\install_export_templates.ps1"
    Write-Host "  (or in the editor: Editor > Manage Export Templates > Download and Install)"
    exit 2
}

# 3. Bake the terrain cache into the export: copy this machine's built terrain chunks
#    (%APPDATA%/Godot/app_userdata/Tindahan Nights/terrain_cache/<key>) to game/terrain_bake, so the
#    first launch on another PC loads the hills instead of building them. The game ignores a bake whose
#    key no longer matches its terrain rules. Run the game once after terrain changes before exporting.
$cacheRoot = Join-Path $env:APPDATA 'Godot/app_userdata/Tindahan Nights/terrain_cache'
$bakeRoot  = Join-Path $ProjectDir 'terrain_bake'
if (Test-Path $cacheRoot) {
    $latest = Get-ChildItem -Path $cacheRoot -Directory | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($latest) {
        if (Test-Path $bakeRoot) { Remove-Item -Recurse -Force $bakeRoot }
        New-Item -ItemType Directory -Force -Path (Join-Path $bakeRoot $latest.Name) | Out-Null
        Copy-Item -Path (Join-Path $latest.FullName '*.scn') -Destination (Join-Path $bakeRoot $latest.Name)
        $n = (Get-ChildItem (Join-Path $bakeRoot $latest.Name)).Count
        Write-Host "Terrain:  baked $n chunks ($($latest.Name))"
    }
}

# 4. Export.
New-Item -ItemType Directory -Force -Path (Split-Path $OutFile -Parent) | Out-Null
$flag = if ($DebugBuild) { '--export-debug' } else { '--export-release' }
Write-Host "Godot:    $Godot ($verOut)"
Write-Host "Preset:   $Preset ($kind)"
Write-Host "Output:   $OutFile"
& $Godot --headless --path $ProjectDir $flag $Preset $OutRel
$code = $LASTEXITCODE

if ($code -ne 0) { Fail "Godot export failed with exit code $code (see the log above)." }
if (-not (Test-Path $OutFile)) { Fail "Godot finished but $OutFile was not created (see the log above)." }

$sizeMb = [math]::Round((Get-Item $OutFile).Length / 1MB, 1)
Write-Host "Exported $OutFile ($sizeMb MB)" -ForegroundColor Green
