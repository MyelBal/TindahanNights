<#
.SYNOPSIS
  Builds the Android APK: export\TindahanNights.apk (arm64 phones + x86_64 emulators / Chromebooks).

.DESCRIPTION
  Uses the self-contained Godot 4.7.2 in D:\DevTools\Godot (its editor_data holds the export templates and the
  Android SDK / JDK paths) so nothing is installed on C:. Release builds are signed with the key in
  .keys\tindahan-release.keystore (password in .keys\release.env; both gitignored). Every APK for one phone
  must be signed with the SAME key, or Android refuses the update and the save data would have to go.

  Refuses to run while the user's game is open (docs/LIMITS.md).

.PARAMETER DebugBuild
  A debug build (debug keystore). It has the same package name but another key, so it replaces a release
  install only after that is uninstalled (which deletes the app's saves).

.PARAMETER Install
  Install the APK on the connected phone or emulator with adb afterwards (keeps the app's data).

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\export_android.ps1 -Install
#>
[CmdletBinding()]
param(
    [switch]$DebugBuild,
    [switch]$Install,
    [string]$Serial = ''
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Root    = Split-Path $PSScriptRoot -Parent
$Game    = Join-Path $Root 'game'
$Out     = Join-Path $Root 'export\TindahanNights.apk'
$Godot   = 'D:\DevTools\Godot\Godot_v4.7.2-stable_win64_console.exe'
$Sdk     = 'D:\DevTools\Android\Sdk'
$Adb     = Join-Path $Sdk 'platform-tools\adb.exe'
$Signer  = Join-Path $Sdk 'build-tools\35.0.1\apksigner.bat'
$KeyEnv  = Join-Path $Root '.keys\release.env'

if (Get-Process -Name 'TindahanNights' -ErrorAction SilentlyContinue) {
    throw 'Tindahan Nights is running. Close it before exporting.'
}
foreach ($p in @($Godot, $Adb, $Signer)) {
    if (-not (Test-Path $p)) { throw "Missing $p (see docs/ANDROID.md, 'Build tools')." }
}
$env:JAVA_HOME = 'D:\DevTools\jdk17'
$env:ANDROID_HOME = $Sdk
$env:ANDROID_USER_HOME = 'D:\DevTools\Android\user'

$mode = '--export-release'
if ($DebugBuild) {
    $mode = '--export-debug'
} else {
    if (-not (Test-Path $KeyEnv)) { throw "No release key: $KeyEnv (see docs/ANDROID.md, 'Signing key')." }
    $keys = @{}
    Get-Content $KeyEnv | Where-Object { $_ -match '^[A-Z_]+=' } | ForEach-Object {
        $k, $v = $_ -split '=', 2
        $keys[$k] = $v
    }
    # Godot reads the release key from these for command-line exports (never written to export_presets.cfg).
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $keys['KEYSTORE_PATH']
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = $keys['KEYSTORE_USER']
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $keys['KEYSTORE_PASSWORD']
}

New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
if (Test-Path $Out) { Remove-Item $Out }
Write-Host "Exporting ($mode) to $Out ..."
$log = Join-Path $Root 'export\android_export.log'
& $Godot --headless --path $Game $mode 'Android' $Out *> $log
$code = $LASTEXITCODE
Remove-Item Env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD -ErrorAction SilentlyContinue
if ($code -ne 0 -or -not (Test-Path $Out)) {
    Get-Content $log | Select-String -Pattern 'ERROR|error' | Select-Object -Last 15 | ForEach-Object { $_.Line }
    throw "Export failed (exit $code). Full log: $log"
}

# The signature must verify, or Android will not install it.
& $Signer verify --print-certs $Out | Select-String 'Signer #1 certificate DN|SHA-256' | ForEach-Object { $_.Line }
if ($LASTEXITCODE -ne 0) { throw 'apksigner could not verify the APK signature.' }
$mb = [math]::Round((Get-Item $Out).Length / 1MB, 1)
Write-Host "OK: $Out ($mb MB)"

if ($Install) {
    $target = @()
    if ($Serial -ne '') { $target = @('-s', $Serial) }
    & $Adb @target install -r $Out
    if ($LASTEXITCODE -ne 0) { throw 'adb install failed (a phone with an APK signed by another key: uninstall it first).' }
}
