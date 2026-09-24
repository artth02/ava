<#
Refreshes the lore corpus end to end: stage 1 fetches source data from
api.star-citizen.wiki, stage 2 embeds it and writes
<app-support>/universe/universe.sqlite. See docs/lore-corpus-sources.md for
what each stage does and needs (stage 2 needs the on-device embedding model
already installed — Voice settings, in a running build of the app).

Run this before cutting a release: tool/release.sh windows bundles whatever
sits at <app-support>/universe/universe.sqlite into the Release folder (a
warning, not a failure, if this was never run — the shipped app then reports
"no corpus installed", same as today).

    powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1
#>
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..\..')

Write-Host '==> stage 1: fetching source data (api.star-citizen.wiki)...' -ForegroundColor Cyan
dart run tool/lore/fetch_sources.dart
if ($LASTEXITCODE -ne 0) { throw "fetch_sources.dart failed (exit $LASTEXITCODE)" }

Write-Host '==> stage 2: embedding chunks and writing universe.sqlite...' -ForegroundColor Cyan
flutter run -d windows --release -t tool/lore/build_universe_db.dart
if ($LASTEXITCODE -ne 0) { throw "build_universe_db.dart failed (exit $LASTEXITCODE)" }

Write-Host '==> corpus refreshed.' -ForegroundColor Green
