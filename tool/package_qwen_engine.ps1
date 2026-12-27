<#
  Packs the Qwen voice server for the app's download (DependencyId.qwenEngine):
  tts-server.exe and the ggml DLLs built from qwentts.cpp (MIT) + the Visual C++
  runtime DLLs the program imports (app-local, like tool/bundle_vc_runtime.ps1;
  it also needs vcomp140.dll) + the licence. Prints the zip's size and SHA-256.

  Build for AVX2 CPUs, NOT the build machine's own (-DGGML_NATIVE=ON crashes older CPUs):
    cmake .. -G "Ninja Multi-Config" -DGGML_NATIVE=OFF -DGGML_AVX2=ON -DGGML_FMA=ON -DGGML_F16C=ON -DGGML_BMI2=ON -DGGML_AVX512=OFF
    cmake --build . --config Release --target tts-server

  Usage:
    powershell -ExecutionPolicy Bypass -File tool/package_qwen_engine.ps1 -Build build\qwentts\src\build-dist\Release -Source build\qwentts\src

  Then publish the zip as the asset of the release tagged kQwenEngineTag
  (lib/core/setup/artifact_manifest.dart) and pin its size and hash there.
#>
param(
  [Parameter(Mandatory = $true)][string]$Build,
  [Parameter(Mandatory = $true)][string]$Source,
  [string]$Out = 'build\qwentts\qwen-engine-win-x64.zip'
)
$ErrorActionPreference = 'Stop'

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$crt = & $vswhere -latest -products '*' -find 'VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT'
$omp = & $vswhere -latest -products '*' -find 'VC\Redist\MSVC\*\x64\Microsoft.VC*.OpenMP'
if (-not $crt -or -not $omp) { throw 'Visual C++ redistributable folders not found' }
$crt = @($crt)[-1]; $omp = @($omp)[-1]

$stage = Join-Path $env:TEMP "qwen-engine-$(Get-Random)"
New-Item -ItemType Directory -Path $stage | Out-Null
try {
  foreach ($f in 'tts-server.exe', 'ggml.dll', 'ggml-base.dll', 'ggml-cpu.dll') {
    Copy-Item -LiteralPath (Join-Path $Build $f) -Destination $stage
  }
  foreach ($f in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
    Copy-Item -LiteralPath (Join-Path $crt $f) -Destination $stage
  }
  Copy-Item -LiteralPath (Join-Path $omp 'vcomp140.dll') -Destination $stage
  Copy-Item -LiteralPath (Join-Path $Source 'LICENSE') -Destination (Join-Path $stage 'LICENSE-qwentts.cpp.txt')
  if (Test-Path $Out) { Remove-Item -LiteralPath $Out }
  Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $Out
} finally {
  Remove-Item -Recurse -Force -LiteralPath $stage
}
$item = Get-Item -LiteralPath $Out
$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $Out).Hash.ToLower()
"{0}`nsize   {1}`nsha256 {2}" -f $item.FullName, $item.Length, $hash
