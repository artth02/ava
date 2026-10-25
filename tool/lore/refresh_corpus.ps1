<#
Builds the game database end to end, with one command. Stage 1 fetches the
sources (api.star-citizen.wiki, Strata), stage 2 embeds the text and writes
the database. Everything lands in one folder, the build's own, never your app
data unless you ask (-Install):

    build/corpus/normalized.json            stage 1's output
    build/corpus/universe.sqlite            the database
    build/corpus/corpus.json                what it is: game version, row counts, SHA-256
    build/corpus/universe.previous.sqlite   the last build (reused, compared against)
    build/corpus/corpus.previous.json

A chunk whose text didn't change keeps its embedding from the last build, so
a refresh after a small patch embeds only what changed. Stage 2 builds in
profile mode, so it never overwrites your Release ava.exe. See
docs/lore-corpus-sources.md and docs/corpus-refresh-plan.md.

    powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1
    powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1 -Install
    powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1 -SkipFetch   # stage 2 only, on the last normalized.json

  -Out <dir>        where the build goes (default build/corpus)
  -ModelRoot <dir>  a folder holding embedding/ (default: the app's data
                    folder, where Voice settings installs the model)
  -Install          also copy the database into the app's data folder, so the
                    app on this PC uses it
  -SkipFetch        reuse <Out>/normalized.json instead of fetching again
  -Cache <dir>      stage 1 reuses saved responses (parser work only, never a
                    release)

tool/release.sh windows bundles <Out>/universe.sqlite when it's there.
#>
param(
  [string]$Out = 'build/corpus',
  [string]$ModelRoot = (Join-Path $env:APPDATA 'com.ava\ava'),
  [switch]$Install,
  [switch]$SkipFetch,
  [string]$Cache = ''
)
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..\..')
New-Item -ItemType Directory -Force $Out | Out-Null
$normalized = Join-Path $Out 'normalized.json'

if ($SkipFetch) {
  if (-not (Test-Path $normalized)) { throw "-SkipFetch, but there is no $normalized yet" }
  Write-Host "==> stage 1 skipped: using $normalized" -ForegroundColor Cyan
} else {
  Write-Host '==> stage 1: fetching source data...' -ForegroundColor Cyan
  $fetchArgs = @('run', 'tool/lore/fetch_sources.dart', '--out', $Out)
  if ($Cache -ne '') { $fetchArgs += @('--cache', $Cache) }
  & dart @fetchArgs
  if ($LASTEXITCODE -ne 0) { throw "fetch_sources.dart failed (exit $LASTEXITCODE)" }
}

if (-not (Test-Path (Join-Path $ModelRoot 'embedding'))) {
  throw "No embedding model under $ModelRoot\embedding: install it from Voice settings, or pass -ModelRoot"
}

Write-Host '==> stage 2: embedding and writing the database...' -ForegroundColor Cyan
$outAbs = (Resolve-Path $Out).Path
$inAbs = (Resolve-Path $normalized).Path
& flutter run -d windows --profile -t tool/lore/build_universe_db.dart `
  "--dart-define=AVA_LORE_IN=$inAbs" `
  "--dart-define=AVA_CORPUS_OUT=$outAbs" `
  "--dart-define=AVA_MODEL_ROOT=$ModelRoot"
if ($LASTEXITCODE -ne 0) { throw "build_universe_db.dart failed (exit $LASTEXITCODE)" }

$db = Join-Path $Out 'universe.sqlite'
$manifestPath = Join-Path $Out 'corpus.json'
if (-not (Test-Path $db) -or -not (Test-Path $manifestPath)) {
  throw "stage 2 finished but $db or $manifestPath is missing"
}
$manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json

if ($Install) {
  $target = Join-Path $env:APPDATA 'com.ava\ava\universe'
  New-Item -ItemType Directory -Force $target | Out-Null
  Copy-Item $db (Join-Path $target 'universe.sqlite') -Force
  Write-Host "==> installed into $target (restart A.V.A to use it)" -ForegroundColor Cyan
}

Write-Host ("==> corpus built: game {0}, {1:N0} bytes, {2} chunks embedded, {3} kept from the last build" -f `
  $manifest.gameVersion, $manifest.bytes, $manifest.chunksEmbedded, $manifest.chunksReused) -ForegroundColor Green
Write-Host "    $db"
