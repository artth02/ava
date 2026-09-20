<#
.SYNOPSIS
  Synthesises 16 kHz mono WAV clips of the intent corpus with Windows' built-in
  speech engine, plus the manifest pipeline_bench.dart reads.

.DESCRIPTION
  A stand-in for real recordings: it gives the STT benchmark a repeatable audio
  set, so a change (threads, model, decoder settings) can be compared against a
  baseline without anyone recording a voice. Synthetic speech is cleaner than a
  real mic in a real room, so treat absolute WER as optimistic — the value is in
  before/after comparisons. Real clips dropped in the same folder (same
  manifest format) work the same way.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tool/bench/make_tts_clips.ps1
  powershell -ExecutionPolicy Bypass -File tool/bench/make_tts_clips.ps1 -Out reports/bench_wavs -Count 30
#>
param(
  [string]$Out = 'reports/bench_wavs',
  [string]$Corpus = 'test/fixtures/intent_corpus.json',
  [int]$Count = 24
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Speech

$cases = (Get-Content -Raw -Encoding UTF8 $Corpus | ConvertFrom-Json).cases |
  Where-Object { $_.expect -and -not $_.gap }

# Spread the picks over the whole corpus rather than taking the first few.
$cases = @($cases)
$Count = [Math]::Min($Count, $cases.Count)
$picked = 0..($Count - 1) | ForEach-Object { $cases[[int][Math]::Floor($_ * $cases.Count / $Count)] }

New-Item -ItemType Directory -Force $Out | Out-Null
$fmt = [System.Speech.AudioFormat.SpeechAudioFormatInfo]::new(
  16000,
  [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen,
  [System.Speech.AudioFormat.AudioChannel]::Mono)
$voice = [System.Speech.Synthesis.SpeechSynthesizer]::new()

$manifest = [ordered]@{}
$n = 0
foreach ($c in $picked) {
  $n++
  $name = ('{0:D2}.wav' -f $n)
  $voice.SetOutputToWaveFile((Join-Path (Resolve-Path $Out) $name), $fmt)
  $voice.Speak($c.say)
  $voice.SetOutputToNull()
  $manifest[$name] = [ordered]@{ transcript = $c.say; action = $c.expect }
}
$voice.Dispose()

# UTF-8 without a BOM (PowerShell 5.1's Set-Content would add one).
[System.IO.File]::WriteAllText(
  (Join-Path (Resolve-Path $Out) 'manifest.json'),
  ($manifest | ConvertTo-Json -Depth 4),
  [System.Text.UTF8Encoding]::new($false))
Write-Host "Wrote $n clips + manifest.json to $Out"
