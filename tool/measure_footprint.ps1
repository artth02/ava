<#
.SYNOPSIS
  Samples CPU and memory of a running A.V.A (and its whisper-server and llama-server children).

.DESCRIPTION
  Read-only: it only reads process counters. Start the app, put it in the state
  you want to measure (idle-listening, or speak commands during the run), then:

    powershell -ExecutionPolicy Bypass -File tool/measure_footprint.ps1 -Seconds 60

  CPU is reported as percent of ONE core (so 100 = one core fully busy, and a
  burst on 4 threads can read 400); "machine" divides by the logical core count.
  Compare the numbers before and after a change, in the same state.
#>
param(
  [int]$Seconds = 30,
  [int]$IntervalMs = 500,
  [string[]]$Names = @('ava', 'whisper-server', 'llama-server'),
  [string]$Json = 'reports/footprint.json'
)

$ErrorActionPreference = 'Stop'
$cores = [Environment]::ProcessorCount
$stats = @{}

function Snapshot($name) {
  Get-Process -Name $name -ErrorAction SilentlyContinue | ForEach-Object {
    [pscustomobject]@{
      Id      = $_.Id
      Cpu     = $_.TotalProcessorTime.TotalSeconds
      Working = $_.WorkingSet64 / 1MB
      Private = $_.PrivateMemorySize64 / 1MB
    }
  }
}

$prev = @{}
foreach ($n in $Names) {
  $stats[$n] = [pscustomobject]@{ Cpu = @(); Working = @(); Private = @() }
  $prev[$n] = @{}
  foreach ($s in Snapshot $n) { $prev[$n][$s.Id] = $s.Cpu }
}
if (-not ($Names | Where-Object { $prev[$_].Count -gt 0 })) {
  Write-Error "None of: $($Names -join ', ') is running - start the app first."
}

$clock = [Diagnostics.Stopwatch]::StartNew()
$last = 0.0
while ($clock.Elapsed.TotalSeconds -lt $Seconds) {
  Start-Sleep -Milliseconds $IntervalMs
  $now = $clock.Elapsed.TotalSeconds
  $dt = $now - $last
  $last = $now
  foreach ($n in $Names) {
    $cpu = 0.0; $ws = 0.0; $pm = 0.0; $seen = $false
    foreach ($s in Snapshot $n) {
      $seen = $true
      if ($prev[$n].ContainsKey($s.Id)) { $cpu += ($s.Cpu - $prev[$n][$s.Id]) / $dt * 100 }
      $prev[$n][$s.Id] = $s.Cpu
      $ws += $s.Working; $pm += $s.Private
    }
    if ($seen) {
      $stats[$n].Cpu += $cpu; $stats[$n].Working += $ws; $stats[$n].Private += $pm
    }
  }
}

function Pct($values, $p) {
  $sorted = $values | Sort-Object
  $sorted[[int][Math]::Floor(($sorted.Count - 1) * $p)]
}

$rows = foreach ($n in $Names) {
  $s = $stats[$n]
  if ($s.Cpu.Count -eq 0) { continue }
  [pscustomobject][ordered]@{
    process         = $n
    samples         = $s.Cpu.Count
    cpu_avg_pct     = [Math]::Round(($s.Cpu | Measure-Object -Average).Average, 1)
    cpu_p95_pct     = [Math]::Round((Pct $s.Cpu 0.95), 1)
    cpu_max_pct     = [Math]::Round(($s.Cpu | Measure-Object -Maximum).Maximum, 1)
    machine_avg_pct = [Math]::Round(($s.Cpu | Measure-Object -Average).Average / $cores, 2)
    ram_working_mb  = [Math]::Round(($s.Working | Measure-Object -Average).Average, 0)
    ram_peak_mb     = [Math]::Round(($s.Working | Measure-Object -Maximum).Maximum, 0)
    private_peak_mb = [Math]::Round(($s.Private | Measure-Object -Maximum).Maximum, 0)
  }
}

Write-Host ""
Write-Host ("Footprint over {0}s, {1} logical cores (cpu % = of one core)" -f $Seconds, $cores)
$rows | Format-Table -AutoSize

New-Item -ItemType Directory -Force (Split-Path $Json) | Out-Null
[System.IO.File]::WriteAllText(
  (Join-Path (Get-Location) $Json),
  ($rows | ConvertTo-Json -Depth 3),
  [System.Text.UTF8Encoding]::new($false))
Write-Host "Wrote $Json"
