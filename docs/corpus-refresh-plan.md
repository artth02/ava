# Plan: keeping the game database up to date

Status: **reviewed, all questions decided** (2026-10-25). Nothing here is
built yet.
How the corpus is built today is in `docs/lore-corpus-sources.md`; this doc
is about making that routine.

## Where it hurts today

The game database (`universe.sqlite`: ships, items, prices, mining, blueprints,
lore text with embeddings) is rebuilt by hand, on one developer's PC, and
reaches pilots only inside a new installer.

| Step | Today | Problem |
|---|---|---|
| Fetch (stage 1) | `dart run tool/lore/fetch_sources.dart`, ~1,350 requests, about 16 min with blueprints | Runs only when someone remembers; downloads everything every time |
| Embed (stage 2) | `flutter run -d windows --release -t tool/lore/build_universe_db.dart` | Needs the embedding model installed in the dev's own app data; overwrites the dev's Release `ava.exe`; writes into the dev's `%APPDATA%` |
| Check | `audit_corpus.dart`, `sim_check.dart`, the question corpus against the real DB, run by hand | Results compared by eye; a source changing shape can slip through |
| Ship | `tool/release.sh windows` copies whatever DB is in the dev's `%APPDATA%` | Which game patch it holds isn't recorded anywhere |
| Reach pilots | `placeCorpus` copies the bundled DB only when the placed one has an older **schema** | A new game patch with the same schema never reaches an existing install without a reinstall; the in-app updater "not built yet" |

The data drifts with every game patch and every UEX price update, so the gap
grows quietly.

## Goal

One command (and later, no command) produces a checked, labelled database,
and pilots get it without a reinstall. Every fact in it still comes from the
sources, never from guessing, and a bad refresh can never replace a good one.

## The plan, in four phases

### Phase 1: one reproducible build, off the dev's machine

**Built (1.90.0)**: `refresh_corpus.ps1` writes `build/corpus/` with
`corpus.json`; the game version comes from the API; stage 2 runs in profile
mode and reuses unchanged embeddings. Not done: HTTP revalidation in stage 1
(every run downloads everything, about 1,860 requests, except a CI run
repeated on the same day: it reuses the earlier one's answers).

- **One entry point**: `tool/lore/refresh_corpus.ps1 -Out build/corpus/`. It
  writes to a build folder instead of `%APPDATA%`, and takes the embedding
  model path as an argument instead of reading the app's install.
- **A manifest next to the DB** (`corpus.json`): corpus and schema version,
  the game version the API reports, when each source was fetched, row counts
  per table, and the file's SHA-256. The release script and the app read
  this; nobody has to remember what's in a file.
- **Stage 2 without touching the dev's build**: build the stage-2 entry point
  into its own output folder so it never overwrites `build/windows/.../ava.exe`.
  **Decided (2026-10-25): keep the `flutter_onnxruntime` plugin.** Stage 2
  stays a small Flutter Windows app, run on a Windows CI runner. The app
  doesn't change, and the numbers the build stores are made by exactly the
  code that embeds a question at runtime. A plain-Dart FFI binding was
  considered: cleaner for CI, but it would change the app's embedder too.
- **Cheaper re-runs**: keep stage 1's HTTP cache between runs and revalidate
  instead of re-downloading, and reuse an embedding when a chunk's text hash
  hasn't changed. A patch that changes 5% of the text should embed about 5%
  of the chunks.

### Phase 2: an automatic quality gate

**Built (1.91.0)**: `tool/lore/check_corpus.dart`, run by
`refresh_corpus.ps1` after every build; rules in `corpus_gate.dart`. It
compares with `build/corpus/last-good/` (the last build that passed), writes
`report.md`, `questions.txt`, `audit.txt` and `sim.json`, and exits 1 on a
stop. `-AcceptShrink items` lets a real removal through; `-Install` only
installs a passing build. Tried on real data: a pass, and a forged
299 → 41 ships stopped with the baseline untouched.

Every build is checked before it can be used:

- The checks we already run by hand, run by the script: the integrity check
  (already fails loud), `audit_corpus.dart`, `sim_check.dart`, and the lore
  question corpus against the new DB.
- **A diff against the last good build**, from the two manifests: counts per
  table, ships and items added or removed, stats whose coverage dropped,
  `sim_check` matches gained or lost.
- **Hard stops**: integrity errors, any question-corpus failure, a table that
  shrinks too much (below), or a `sim_check` stat that loses matches. A hard
  stop means "a source changed shape": fix the parser, never loosen the check.
- **Shrink limits** (decided 2026-10-25). A table that loses more rows than
  this since the last good build stops the build; growth never does:

  | Data | Stop if it drops by more than |
  |---|---|
  | Ships, items, commodities, places | 5% |
  | Blueprints, missions | 10% |
  | Shop prices | 15% |
  | Any table | down to zero rows |

  Example: ships 299 → 296 is a patch removing a few, and the build goes
  ahead; 299 → 41 is the source's page layout changing under the parser, and
  nothing is published. When a patch really did remove a lot, the run is
  repeated with an override naming the table (`-AcceptShrink items`), and the
  report records it.
- **A short report** (`build/corpus/report.md`) a human can read in a minute:
  what changed, what's new, what got worse.

### Phase 3: refresh on a schedule, publish the result

**Replaced in 1.102.0** by `corpus-watch.yml`, `corpus-game.yml` and
`corpus-online.yml` (`docs/corpus-auto-update-plan.md`, phase 3). As first
built (1.92.0), `.github/workflows/corpus.yml`: a daily
`check` job asks the API for its game version (one request, the list
endpoint's first vehicle) and compares it with the latest `corpus-*`
release; a new version (or a manual run with "force") starts `build` on a
Windows runner: the app's own embedding model, the last published corpus as
the baseline, `refresh_corpus.ps1`, then a release (`--latest=false`, so app
releases stay "latest") or, when the gate stops it, an issue with the
report. `release.yml` bundles the latest corpus release into the Windows
installer. **The schedule only runs once the repository variable
`CORPUS_AUTO` is `true`**: set it after telling the wiki maintainers. A
manual run works any time, but GitHub only offers it once the workflow file
is on the default branch.

- **Decided (2026-10-25): refresh when the game version changes**, plus by
  hand. A small daily check (a few seconds on a cheap Linux runner) asks the
  API which game version it reports; only a new version starts the full
  build. No fixed weekly run.
- It runs phases 1 and 2 and publishes a passing build as a **GitHub Release
  asset** (`corpus-<game version>-<date>`: `universe.sqlite`, `corpus.json`,
  `report.md`). The DB is about 60 MB, well inside GitHub's limits.
- A failing build publishes nothing and opens an issue with the report.
- `tool/release.sh` bundles the **latest published corpus** instead of the
  dev's local copy, so every installer ships a known, checked database.

### Phase 4: pilots get updates without reinstalling

- The app checks the latest corpus manifest, downloads the DB through the
  existing download machinery (`HttpDependencyInstaller`: `.part` file,
  SHA-256 check, rename), and swaps it in only when it's the same schema and
  newer game data. It swaps between lore turns and keeps the previous file
  for one-click rollback.
- The Lore card shows what's installed ("game 4.10.1, data from 25 Oct") and
  a **Check for updates** button.
- **Decided (2026-10-25): button only.** The app never checks or downloads on
  its own. The pilot presses **Check for updates**; only then does it fetch the
  manifest and, if there's newer data, offer the download. This keeps the rule
  that nothing calls the network unasked (`CLAUDE.md`, Lore): like the model
  downloads, it's pilot-initiated. Automatic checks were considered (opt-in or
  on by default) and not chosen.

**Built (1.93.0), not yet run against the live site**:
`lib/game/data/lore/corpus_update.dart` (`CorpusUpdater`, `judgeUpdate`) and
`CorpusUpdateController` (`lore_providers.dart`), a row in the Lore card.
The repository is private, so the data is served from the product site
(GitHub Pages, public): `pages.yml` copies the latest `corpus-*` release's
`universe.sqlite` and `corpus.json` to `site/data/`, and `corpus.yml` starts
`pages.yml` after each publish. The app reads `data/corpus.json`; a build of
another schema is "update A.V.A first" (newer) or nothing (older); another
game version or a later build of the same one is offered with its size. The
download streams to `universe.download.part` with its own SHA-256 and size
check (not `HttpDependencyInstaller`: one known file, no archive, and the
check is against the manifest, not `kManifest`), the open database is closed,
the old file becomes `universe.previous.sqlite` and every lore provider
reloads. "Restore previous" swaps the two, so it can be undone too.

## Order, and what each phase buys

| Phase | Effort (rough) | Buys |
|---|---|---|
| 1. Reproducible build + manifest | 1–2 days | Anyone can refresh with one command; every DB says what's in it |
| 2. Quality gate + report | 1–2 days | A bad refresh is caught before anyone sees it |
| 3. CI build on each game version + published asset | 1–2 days, plus CI tuning | Fresh data after every patch without anyone remembering; installers ship a checked DB |
| 4. In-app update | 2–3 days | Pilots get new patch data without reinstalling |

Phases 1 and 2 are worth doing on their own. 3 depends on 1 and 2, and 4
depends on 3 (it needs somewhere to download from).

## Open questions for review

1. ~~Stage 2's embedder~~: decided, keep the Flutter plugin (see Phase 1).
2. ~~Runtime network for corpus updates~~: decided, a **Check for updates**
   button only (see Phase 4).
3. ~~Cadence~~: decided, when the game version changes (see Phase 3).
4. ~~Thresholds for the hard stops~~: decided, per data kind (see Phase 2).
5. ~~Courtesy to `api.star-citizen.wiki`~~: decided, tell the wiki
   maintainers before automating. A run per game patch (about 1,860 requests,
   at most two a second) is light.
