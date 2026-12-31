<#
Builds the game database end to end, with one command. It has two halves
(docs/corpus-auto-update-plan.md), each fetched, built and checked:

    build/corpus/game-live.sqlite     what the game's files describe: ships, items,
                                      blueprints, places, stats (a new game version)
    build/corpus/online.sqlite        prices, mining spots, articles, picture links
    build/corpus/<half>.json          what it is: build id, game version, row counts, SHA-256
    build/corpus/<half>.previous.*    the last build (embeddings reused)
    build/corpus/normalized-*.json    what was fetched; online-seed.json: what the game
                                      half's pages said that the online half needs
    build/corpus/universe.sqlite      both halves in one file, with corpus.json: what A.V.A
                                      before 1.105 downloads (goes in phase 6)

Text that didn't change keeps its embedding from the last build, so a refresh
after a small patch embeds only what changed, and a price refresh needs no
model at all. Building with the model uses profile mode, so it never overwrites
your Release ava.exe. See docs/lore-corpus-sources.md.

    powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1
    powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1 -Install
    powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1 -Part online   # today's prices, about a minute
    powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1 -SkipFetch     # build again from what was last fetched

  -Part <p>         game, online or both (default both)
  -Channel <c>      the game channel of the game half (default live)
  -GameVersion <v>  build this version, not the channel's newest
                    ("4.10.3-LIVE.13165946")
  -SourceRevision <c> build from this commit of the game files' extract, not
                    the newest for that version
  -Texts            with -Part online: fetch the articles again too (they
                    carry over otherwise; -Part both always fetches them)
  -Out <dir>        where the build goes (default build/corpus)
  -ModelRoot <dir>  a folder holding embedding/ (default: the app's data
                    folder, where Voice settings installs the model)
  -Install          also copy both halves into the app's data folder, so the
                    app on this PC uses them
  -SkipFetch        reuse <Out>/normalized-*.json instead of fetching again
  -Cache <dir>      save the wiki's responses for the game half there, per
                    game version, and reuse the ones it finds
  -AcceptShrink <t> tables a patch really did shrink past their limit
                    ("items,ships"), game_ids, or a field as the report names it
                    ("shield.size"): reported, not stopped on
  -SkipChecks       skip the quality gate (parser work only)

Every build then goes through the quality gate (tool/lore/check_corpus.dart):
the question corpus against both halves, shrink limits, the loadout simulator
and ids for the game half, price checks for the online one, compared with the
last build that passed. It writes <Out>/report.md and stops (exit 1) on
anything that means a source changed shape; only a build that passed is
combined or installed. A game build also runs the prose-search gate
(tool/lore/passage_eval.dart, through the embedding model): floors for recall
and MRR and no passage for a lookalike question, from
test/fixtures/passage_corpus.json -> <Out>/passage-eval.txt/.json.

tool/release.sh windows bundles the two halves when they're there.
#>
param(
  [ValidateSet('game', 'online', 'both')][string]$Part = 'both',
  [string]$Channel = 'live',
  [string]$GameVersion = '',
  [string]$SourceRevision = '',
  [switch]$Texts,
  [string]$Out = 'build/corpus',
  [string]$ModelRoot = '',
  [switch]$Install,
  [switch]$SkipFetch,
  [string]$Cache = '',
  [string]$AcceptShrink = '',
  [switch]$SkipChecks
)
$ErrorActionPreference = 'Stop'
# The price build runs on Linux too, where there is no app data folder.
if ($ModelRoot -eq '' -and $env:APPDATA) { $ModelRoot = Join-Path $env:APPDATA 'com.ava\ava' }
Set-Location (Join-Path $PSScriptRoot '../..')
New-Item -ItemType Directory -Force $Out | Out-Null
$outAbs = (Resolve-Path $Out).Path

# Fetches one half. $extra: the half's own arguments.
function Invoke-Fetch([string]$half, [string[]]$extra) {
  $normalized = Join-Path $Out "normalized-$half.json"
  if ($SkipFetch) {
    if (-not (Test-Path $normalized)) { throw "-SkipFetch, but there is no $normalized yet" }
    Write-Host "==> $half half: using $normalized, not fetched again" -ForegroundColor Cyan
    return
  }
  Write-Host "==> $half half: fetching..." -ForegroundColor Cyan
  $fetchArgs = @('run', 'tool/lore/fetch_sources.dart', '--part', $half, '--out', $Out, '--channel', $Channel) + $extra
  & dart @fetchArgs
  if ($LASTEXITCODE -ne 0) { throw "fetching the $half half failed (exit $LASTEXITCODE)" }
}

# Embeds and writes one half with the model, inside a Flutter engine.
function Invoke-ModelBuild([string]$half, [string]$database) {
  if ($ModelRoot -eq '' -or -not (Test-Path (Join-Path $ModelRoot 'embedding'))) {
    throw "No embedding model under $ModelRoot\embedding: install it from Voice settings, or pass -ModelRoot"
  }
  $started = Get-Date
  $inAbs = Join-Path $outAbs "normalized-$half.json"
  & flutter run -d windows --profile -t tool/lore/build_universe_db.dart `
    "--dart-define=AVA_LORE_IN=$inAbs" `
    "--dart-define=AVA_CORPUS_OUT=$outAbs" `
    "--dart-define=AVA_MODEL_ROOT=$ModelRoot"
  if ($LASTEXITCODE -ne 0) { throw "building the $half half failed (exit $LASTEXITCODE)" }
  # flutter run answers for the launch, not for what the builder did.
  if (-not (Test-Path $database) -or (Get-Item $database).LastWriteTime -lt $started) {
    throw "the builder finished, but didn't write $database"
  }
}

$gameDb = Join-Path $Out "game-$Channel.sqlite"
$onlineDb = Join-Path $Out 'online.sqlite'

if ($Part -ne 'online') {
  $extra = @()
  if ($GameVersion -ne '') { $extra += @('--game-version', $GameVersion) }
  if ($SourceRevision -ne '') { $extra += @('--source-revision', $SourceRevision) }
  if ($Cache -ne '') { $extra += @('--cache', $Cache) }
  Invoke-Fetch 'game' $extra
  Write-Host '==> game half: embedding and writing...' -ForegroundColor Cyan
  Invoke-ModelBuild 'game' $gameDb
}

if ($Part -ne 'game') {
  $extra = @()
  if ($Texts -or $Part -eq 'both') { $extra += '--texts' }
  Invoke-Fetch 'online' $extra
  Write-Host '==> online half: writing...' -ForegroundColor Cyan
  & dart run tool/lore/build_online_db.dart --dir $Out
  if ($LASTEXITCODE -eq 3) {
    Write-Host '==> online half: some text is new, embedding it...' -ForegroundColor Cyan
    Invoke-ModelBuild 'online' $onlineDb
  } elseif ($LASTEXITCODE -ne 0) {
    throw "building the online half failed (exit $LASTEXITCODE)"
  }
}

if ($SkipChecks) {
  Write-Host '==> quality gate skipped (-SkipChecks)' -ForegroundColor Yellow
} else {
  Write-Host '==> quality gate...' -ForegroundColor Cyan
  $checkArgs = @('run', 'tool/lore/check_corpus.dart', '--dir', $Out, '--part', $Part, '--channel', $Channel)
  if ($AcceptShrink -ne '') { $checkArgs += @('--accept-shrink', $AcceptShrink) }
  & dart @checkArgs
  if ($LASTEXITCODE -ne 0) {
    throw "the quality gate stopped this build: see $(Join-Path $Out 'report.md')"
  }
}

# The prose search, on this build and the real embedder: the quality gate's
# question corpus runs without one, so a bad embedding build or a search that
# lost articles is only seen here (tool/lore/passage_eval.dart; floors in
# test/fixtures/passage_corpus.json). `flutter run` answers for the launch, so
# the result is read from the file the tool writes.
if (-not $SkipChecks -and $Part -ne 'online') {
  if ($ModelRoot -eq '' -or -not (Test-Path (Join-Path $ModelRoot 'embedding'))) {
    throw "No embedding model under $ModelRoot\embedding: the passage gate needs it (or pass -SkipChecks)"
  }
  Write-Host '==> passage search gate...' -ForegroundColor Cyan
  $passageResult = Join-Path $outAbs 'passage-eval.json'
  Remove-Item $passageResult -ErrorAction SilentlyContinue
  & flutter run -d windows --profile -t tool/lore/passage_eval.dart `
    "--dart-define=AVA_CORPUS_OUT=$outAbs" `
    "--dart-define=AVA_MODEL_ROOT=$ModelRoot" `
    "--dart-define=AVA_CHANNEL=$Channel"
  if (-not (Test-Path $passageResult)) {
    throw "the passage gate wrote no result: see $(Join-Path $outAbs 'passage-eval.txt')"
  }
  $passage = Get-Content $passageResult -Raw | ConvertFrom-Json
  if (-not $passage.passed) {
    throw "the passage gate stopped this build ($($passage.failures -join '; ')): see $(Join-Path $outAbs 'passage-eval.txt')"
  }
  Write-Host ("    recall {0:N3}, MRR {1:N3}" -f $passage.summary.recall, $passage.summary.mrr) -ForegroundColor Green
}

# The single file is the LIVE one: what A.V.A before 1.105 downloads.
if ($Channel -eq 'live' -and (Test-Path $gameDb) -and (Test-Path $onlineDb)) {
  & dart run tool/lore/combine_corpus.dart --dir $Out
  if ($LASTEXITCODE -ne 0) { throw "combining the halves failed (exit $LASTEXITCODE)" }
}

if ($Install) {
  $target = Join-Path $env:APPDATA 'com.ava\ava\universe'
  New-Item -ItemType Directory -Force $target | Out-Null
  foreach ($file in @($gameDb, $onlineDb)) {
    if (Test-Path $file) { Copy-Item $file $target -Force }
  }
  # What the app downloaded comes before files put there by hand: forget it, or
  # this build would never be read. The app clears the files away itself.
  Remove-Item (Join-Path $target 'installed.json') -ErrorAction SilentlyContinue
  Write-Host "==> installed into $target (restart A.V.A to use it)" -ForegroundColor Cyan
}

foreach ($half in @("game-$Channel", 'online')) {
  if (($Part -eq 'game' -and $half -eq 'online') -or ($Part -eq 'online' -and $half -ne 'online')) { continue }
  $manifest = Get-Content (Join-Path $Out "$half.json") -Raw | ConvertFrom-Json
  Write-Host ("==> {0}: {1:N0} bytes, {2} texts embedded, {3} kept from the last build" -f `
    $manifest.buildId, $manifest.bytes, $manifest.chunksEmbedded, $manifest.chunksReused) -ForegroundColor Green
}
if (-not $SkipChecks) { Write-Host "    $(Join-Path $Out 'report.md')" }
