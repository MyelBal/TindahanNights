<#
.SYNOPSIS
  Downloads the official Godot 4.7.2-stable export templates and installs them where the
  editor and `--export-release` look for them:
    %APPDATA%\Godot\export_templates\4.7.2.stable\

.DESCRIPTION
  Source: https://github.com/godotengine/godot/releases/tag/4.7.2-stable
  The .tpz file is about 1.2 GB (1,281,349,702 bytes). The script checks its SHA-512 against
  the release's SHA512-SUMS.txt before extracting.

.PARAMETER Yes
  Skip the confirmation prompt.

.PARAMETER Force
  Reinstall even if the templates are already present.

.PARAMETER KeepDownload
  Keep the downloaded .tpz in %TEMP% after installing.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\install_export_templates.ps1
#>
[CmdletBinding()]
param(
    [switch]$Yes,
    [switch]$Force,
    [switch]$KeepDownload
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Version     = '4.7.2'
$VersionDir  = "$Version.stable"
$Tag         = "$Version-stable"
$FileName    = "Godot_v$Version-stable_export_templates.tpz"
$BaseUrl     = "https://github.com/godotengine/godot/releases/download/$Tag"
$Url         = "$BaseUrl/$FileName"
$SumsUrl     = "$BaseUrl/SHA512-SUMS.txt"
$Dest        = Join-Path $env:APPDATA "Godot\export_templates\$VersionDir"
$TmpDir      = Join-Path $env:TEMP "godot-templates-$Tag"
$TmpFile     = Join-Path $TmpDir $FileName
$CheckFile   = Join-Path $Dest 'windows_release_x86_64.exe'

function Fail([string]$msg) {
    Write-Host "ERROR: $msg" -ForegroundColor Red
    exit 1
}

if ((Test-Path $CheckFile) -and -not $Force) {
    Write-Host "Export templates $VersionDir are already installed in:"
    Write-Host "  $Dest"
    Write-Host "Use -Force to reinstall."
    exit 0
}

Write-Host "This downloads the official Godot $Tag export templates (about 1.2 GB) from:"
Write-Host "  $Url"
Write-Host "and installs them to:"
Write-Host "  $Dest"
if (-not $Yes) {
    $answer = Read-Host 'Continue? [y/N]'
    if ($answer -notmatch '^(y|yes)$') {
        Write-Host 'Cancelled.'
        exit 1
    }
}

New-Item -ItemType Directory -Force -Path $TmpDir | Out-Null

# 1. Expected checksum from the release.
Write-Host 'Fetching SHA512-SUMS.txt ...'
$ProgressPreference = 'SilentlyContinue'
try {
    $sums = (Invoke-WebRequest -Uri $SumsUrl -UseBasicParsing).Content
} catch {
    Fail "Could not download $SumsUrl ($($_.Exception.Message))"
}
if ($sums -is [byte[]]) { $sums = [System.Text.Encoding]::UTF8.GetString($sums) }
$line = ($sums -split "`n") | Where-Object { $_ -match "\s\*?$([regex]::Escape($FileName))\s*$" } | Select-Object -First 1
if (-not $line) { Fail "No checksum for $FileName in SHA512-SUMS.txt" }
$expected = ($line.Trim() -split '\s+')[0].ToLowerInvariant()

# 2. Download (curl.exe ships with Windows 10 1803+ and shows progress; fall back to Invoke-WebRequest).
$haveGood = (Test-Path $TmpFile) -and `
    ((Get-FileHash -Algorithm SHA512 -Path $TmpFile).Hash.ToLowerInvariant() -eq $expected)
if ($haveGood) {
    Write-Host "Reusing earlier download $TmpFile"
} else {
    Remove-Item -Force $TmpFile -ErrorAction SilentlyContinue
    Write-Host "Downloading $FileName ..."
    $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
    if ($curl) {
        & $curl.Source -L --fail --retry 3 -o $TmpFile $Url
        if ($LASTEXITCODE -ne 0) { Fail "Download failed (curl exit code $LASTEXITCODE)" }
    } else {
        try {
            Invoke-WebRequest -Uri $Url -OutFile $TmpFile -UseBasicParsing
        } catch {
            Fail "Download failed ($($_.Exception.Message))"
        }
    }
}

# 3. Verify.
Write-Host 'Checking SHA-512 ...'
$actual = (Get-FileHash -Algorithm SHA512 -Path $TmpFile).Hash.ToLowerInvariant()
if ($actual -ne $expected) {
    Remove-Item -Force $TmpFile -ErrorAction SilentlyContinue
    Fail "Checksum mismatch. Expected $expected, got $actual. The bad file was deleted; run the script again."
}

# 4. Extract. The .tpz is a zip with every file under "templates/".
Write-Host "Extracting to $Dest ..."
Add-Type -AssemblyName System.IO.Compression.FileSystem
if (Test-Path $Dest) { Remove-Item -Recurse -Force $Dest }
New-Item -ItemType Directory -Force -Path $Dest | Out-Null
$destFull = [System.IO.Path]::GetFullPath($Dest).TrimEnd('\') + '\'
$zip = [System.IO.Compression.ZipFile]::OpenRead($TmpFile)
try {
    foreach ($entry in $zip.Entries) {
        $rel = $entry.FullName -replace '^templates/', ''
        if ([string]::IsNullOrEmpty($rel) -or $rel.EndsWith('/')) { continue }
        $target = [System.IO.Path]::GetFullPath((Join-Path $Dest $rel))
        if (-not $target.StartsWith($destFull, [System.StringComparison]::OrdinalIgnoreCase)) {
            Fail "Unsafe path in archive: $($entry.FullName)"
        }
        New-Item -ItemType Directory -Force -Path (Split-Path $target -Parent) | Out-Null
        [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $target, $true)
    }
} finally {
    $zip.Dispose()
}

# 5. Sanity check.
$versionTxt = Join-Path $Dest 'version.txt'
if (Test-Path $versionTxt) {
    $v = (Get-Content -Raw $versionTxt).Trim()
    if ($v -ne $VersionDir) { Write-Host "WARNING: version.txt says '$v', expected '$VersionDir'." -ForegroundColor Yellow }
}
if (-not (Test-Path $CheckFile)) { Fail "Extraction finished but $CheckFile is missing." }

if (-not $KeepDownload) { Remove-Item -Recurse -Force $TmpDir -ErrorAction SilentlyContinue }

Write-Host "Done. Godot $VersionDir export templates installed in $Dest" -ForegroundColor Green
Write-Host 'Next: powershell -ExecutionPolicy Bypass -File tools\export_windows.ps1'
