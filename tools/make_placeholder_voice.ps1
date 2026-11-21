# Renders each memory line in game/data/memories.json to
# game/voice/placeholder/<id>.wav using the Windows built-in speech synthesizer.
# Usage (from repo root or anywhere):
#   powershell -ExecutionPolicy Bypass -File tools/make_placeholder_voice.ps1
# Real recordings dropped in game/voice/<id>.ogg (or .wav) take priority in game.

param(
    [string]$DataFile = (Join-Path $PSScriptRoot "..\game\data\memories.json"),
    [string]$OutDir = (Join-Path $PSScriptRoot "..\game\voice\placeholder"),
    [int]$Rate = -1
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Speech

$DataFile = (Resolve-Path $DataFile).Path
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$OutDir = (Resolve-Path $OutDir).Path

$entries = Get-Content -Raw -Encoding UTF8 -Path $DataFile | ConvertFrom-Json

$synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
$male = $synth.GetInstalledVoices() |
    Where-Object { $_.Enabled -and $_.VoiceInfo.Gender -eq [System.Speech.Synthesis.VoiceGender]::Male } |
    Select-Object -First 1
if ($male) {
    $synth.SelectVoice($male.VoiceInfo.Name)
} else {
    try { $synth.SelectVoiceByHints([System.Speech.Synthesis.VoiceGender]::Male) } catch {}
}
$synth.Rate = $Rate
Write-Host "Voice: $($synth.Voice.Name)"

# 22.05 kHz, 16-bit, mono PCM: small and readable by Godot's AudioStreamWAV.
$fmt = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(
    22050, [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen, [System.Speech.AudioFormat.AudioChannel]::Mono)

foreach ($e in $entries) {
    $out = Join-Path $OutDir ("{0}.wav" -f $e.id)
    # Slashes mark line breaks in verse; speak them as a pause.
    $text = ($e.text -replace '\s*/\s*', ', ')
    $synth.SetOutputToWaveFile($out, $fmt)
    $synth.Speak($text)
    $synth.SetOutputToNull()
    Write-Host "Wrote $out"
}
$synth.Dispose()
