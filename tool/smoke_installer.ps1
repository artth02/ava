<#
  Installs the Setup.exe silently, checks what landed, uninstalls it and checks nothing is left.

  Usage (CI runs it as-is; it is an ephemeral machine, so the real data cleanup is safe there):
    powershell -ExecutionPolicy Bypass -File tool/smoke_installer.ps1 -Setup release\windows\ava-1.2.3-windows-x64-setup.exe -Version 1.2.3

  On a developer machine the production uninstaller DELETES %APPDATA%\com.ava\ava (downloaded
  models, settings). The script therefore refuses to run outside CI unless you say how the data is
  protected:
    -DataDir <folder>   the installer was built with /DDataDir=<folder> (a test build). A decoy file
                        is put there and must be gone after the uninstall.
    -KeepData           uninstall with /KEEPDATA, so the data is left alone.
  -Launch starts ava.exe for a few seconds and checks it stays up (proves the bundled runtime DLLs
  are enough); it needs a desktop session, so CI leaves it off.
#>
param(
  [Parameter(Mandatory = $true)][string]$Setup,
  [Parameter(Mandatory = $true)][string]$Version,
  [string]$InstallDir = (Join-Path ([IO.Path]::GetTempPath()) ('ava_smoke_' + [guid]::NewGuid().ToString('N').Substring(0, 8))),
  [string]$DataDir,
  [switch]$KeepData,
  [switch]$Launch
)

$ErrorActionPreference = 'Stop'

if (-not $env:CI -and -not $DataDir -and -not $KeepData) {
  throw ('Refusing to run: the uninstaller would delete %APPDATA%\com.ava\ava on this machine. ' +
         'Pass -DataDir <folder> (test build) or -KeepData.')
}
if (-not (Test-Path -LiteralPath $Setup)) { throw "Setup not found: $Setup" }

function Assert($ok, $message) { if (-not $ok) { throw "SMOKE FAILED: $message" } }
function Step($text) { Write-Host "> $text" -ForegroundColor Cyan }

$log = Join-Path ([IO.Path]::GetTempPath()) 'ava_setup.log'

Step "install to $InstallDir"
$p = Start-Process -FilePath $Setup -PassThru -Wait -ArgumentList @(
  '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/DIR=$InstallDir", "/LOG=$log")
Assert ($p.ExitCode -eq 0) "installer exit code $($p.ExitCode) (log: $log)"

Step 'files'
$must = @(
  'ava.exe', 'flutter_windows.dll', 'onnxruntime.dll', 'sherpa-onnx-c-api.dll',
  'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll', 'data\icudtl.dat', 'unins000.exe')
foreach ($f in $must) {
  Assert (Test-Path -LiteralPath (Join-Path $InstallDir $f)) "missing $f in the install folder"
}

Step 'version'
$v = (Get-Item -LiteralPath (Join-Path $InstallDir 'ava.exe')).VersionInfo.FileVersion
Assert ($v -and $v.StartsWith($Version)) "ava.exe reports version '$v', expected '$Version'"

if ($Launch) {
  Step 'launch'
  $app = Start-Process -FilePath (Join-Path $InstallDir 'ava.exe') -PassThru
  Start-Sleep -Seconds 8
  $alive = -not $app.HasExited
  if ($alive) { $app.CloseMainWindow() | Out-Null; Start-Sleep -Seconds 2 }
  if (-not $app.HasExited) { $app.Kill() }
  Assert $alive 'ava.exe exited within 8 seconds of starting'
}

# A file where the uninstaller looks for user data, to prove it is (or is not) cleaned up.
$data = if ($DataDir) { $DataDir } else { Join-Path $env:APPDATA 'com.ava\ava' }
$decoy = Join-Path $data 'smoke-decoy.txt'
New-Item -ItemType Directory -Force -Path $data | Out-Null
Set-Content -LiteralPath $decoy -Value 'decoy'
# The pilot profile is the pilot's own: a silent uninstall keeps it.
$pilotDecoy = Join-Path $data 'pilot\smoke-decoy.txt'
New-Item -ItemType Directory -Force -Path (Split-Path $pilotDecoy) | Out-Null
Set-Content -LiteralPath $pilotDecoy -Value 'decoy'

Step 'uninstall'
$un = @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART')
if ($KeepData) { $un += '/KEEPDATA' }
Start-Process -FilePath (Join-Path $InstallDir 'unins000.exe') -ArgumentList $un -Wait
# The uninstaller hands over to a temporary copy of itself and returns at once: wait for the end.
$deadline = (Get-Date).AddSeconds(90)
while ((Test-Path -LiteralPath (Join-Path $InstallDir 'ava.exe')) -and (Get-Date) -lt $deadline) {
  Start-Sleep -Milliseconds 500
}
Start-Sleep -Seconds 2

Assert (-not (Test-Path -LiteralPath (Join-Path $InstallDir 'ava.exe'))) 'ava.exe is still there after uninstalling'
if ($KeepData) {
  Assert (Test-Path -LiteralPath $decoy) '/KEEPDATA still deleted the user data'
  Remove-Item -LiteralPath $decoy -Force
} else {
  Assert (-not (Test-Path -LiteralPath $decoy)) 'the user data folder was not deleted'
}
Assert (Test-Path -LiteralPath $pilotDecoy) 'a silent uninstall deleted the pilot profile'
Remove-Item -LiteralPath (Split-Path $pilotDecoy) -Recurse -Force
if (Test-Path -LiteralPath $InstallDir) { Remove-Item -LiteralPath $InstallDir -Recurse -Force -ErrorAction SilentlyContinue }

Write-Host 'SMOKE OK' -ForegroundColor Green
