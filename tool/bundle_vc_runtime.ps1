<#
  Copies the Visual C++ runtime DLLs the app needs next to ava.exe (app-local deployment).

  A Flutter Windows build links the C++ runtime dynamically, and a machine without the
  "Visual C++ Redistributable" cannot start it. Installing that redistributable needs admin,
  which the per-user installer avoids, so the three DLLs travel with the app instead.
  Microsoft permits redistributing these files from the Visual Studio redistributable folder.

  Usage:
    powershell -ExecutionPolicy Bypass -File tool/bundle_vc_runtime.ps1 -Target build\windows\x64\runner\Release
#>
param(
  [Parameter(Mandatory = $true)][string]$Target
)

$ErrorActionPreference = 'Stop'

# What ava.exe and its plugin DLLs import (checked with a scan of their import tables).
$dlls = @('msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll')

if (-not (Test-Path -LiteralPath $Target -PathType Container)) {
  throw "Target folder not found: $Target"
}

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
if (-not (Test-Path -LiteralPath $vswhere)) {
  throw "vswhere.exe not found ($vswhere). Install Visual Studio with the C++ desktop workload."
}

$found = & $vswhere -latest -products '*' -find 'VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT'
$crt = $found | Where-Object { $_ } | Sort-Object | Select-Object -Last 1
if (-not $crt) {
  throw 'No Visual C++ redistributable folder (VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT) found.'
}

foreach ($dll in $dlls) {
  $src = Join-Path $crt $dll
  if (-not (Test-Path -LiteralPath $src)) { throw "$dll not found in $crt" }
  Copy-Item -LiteralPath $src -Destination $Target -Force
}
Write-Host "Bundled $($dlls -join ', ') from $crt"
