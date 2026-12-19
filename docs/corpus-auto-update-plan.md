# Plan: game data that updates itself

Status: **phases 1 to 4 are built and the schedule is on; 5 onwards are a proposal** (first written
2026-12-18, revised the same day after checking the sources). It replaces phases 3 and 4 of
`docs/corpus-refresh-plan.md` (the CI build and the in-app updater, built in
1.92.0/1.93.0 but never used) and keeps its phases 1 and 2 (one-command build,
quality gate). How the corpus is built today is in
`docs/lore-corpus-sources.md`. What is happening in the pilot's game right now
(ship, place, fuel) and how commands run is a separate plan:
`docs/sdk-telemetry-plan.md`.

Goal: **a pilot never has to think about game data.** When the source has a
new LIVE or PTU version, every A.V.A gets it within about a day. Neither the
maintainer nor the pilot presses anything. A bad build never replaces a good
one, and the app keeps answering throughout.

**The design in short**

- One scheduled GitHub job in **this repo** does the heavy work. Pilots' apps
  only download finished files from the product site.
- The data has **two parts**: *game data* (one file per channel) and *online
  data* (prices, mining spots, articles; one file shared by every channel).
- **LIVE and PTU behave the same.** Each has its own local copy, built,
  checked, updated and rolled back by the same code.
- Where game data comes from is **replaceable**: our download now, the
  pilot's own game files later, if CIG agrees.
- **Full downloads, no patches.** Patches are optional and come last.

Contents:
0. Why A.V.A says "I can't answer questions right now"
1. What exists today
2. What the sources offer
3. What is local, what is online
4. Principles kept, and the decisions this plan reverses
5. Target design
6. Detailed design
7. What to throw away
8. Phases, with files, tests and acceptance
9. Risks
10. Decisions
11. Unblock today

---

## 0. Why A.V.A says "I can't answer questions right now"

The message is `chatLoreUnavailable` (`app_en.arb`), posted as
`LoreUnavailableNote` whenever `askLoreProvider` is null
(`app_providers.dart`, `_askLoreAndReport`, `_continueLoreSession`,
`_runLoreDirect`): lore is off, or no corpus is `CorpusState.ready`. Lore
defaults to on, so here the cause is the corpus. Checked on this PC:

| Check | Result |
|---|---|
| `%APPDATA%\com.ava\ava\universe\universe.sqlite` | **missing**: the `universe` folder doesn't exist |
| Seed next to the Debug `ava.exe` | missing: `flutter run` never bundles one |
| `build/corpus/` (a local `refresh_corpus.ps1` build) | missing: never run on this PC |
| Published data, `https://artth02.github.io/ava/data/corpus.json` | **HTTP 404** |
| `corpus-*` releases (tags on `origin`) | **none** |

The chain breaks three times:

1. **This PC never got a corpus.** It's a fresh clone, and none of the three
   ways to get one happened (local build, installer seed, download).
2. **Nothing has ever been published.** `corpus.yml` only runs on its schedule
   once the repository variable `CORPUS_AUTO` is `true`, and no manual run has
   published anything. I couldn't see whether a run was tried and failed.
3. **The message hides which cause it is**, and offers no fix.

---

## 1. What exists today

```
api.star-citizen.wiki ─┐
Strata mining_data.json┴─> stage 1  fetch_sources.dart        (~1,860 requests, ~16 min)
                         ─> stage 2  build_universe_db.dart    (Windows: the ONNX embedder)
                              universe.sqlite (~60 MB) + corpus.json
                         ─> gate     check_corpus.dart
                         ─> CI       corpus.yml: GitHub Release corpus-<ver>-<date>
                         ─> site     pages.yml copies the latest release to site/data/
                         ─> app      CorpusUpdater, button only
installer seed ──────────> placeCorpus (universe_db_locator.dart)
```

| Piece | Keep? | Gap |
|---|---|---|
| Stage 1, `fetch_sources.dart`, `star_citizen_wiki_source.dart` | yes, extend | fetches whatever version is the API's default that minute; can't build PTU; prices come one entity at a time |
| Stage 2, `build_universe_db.dart` | yes, split | one file holds everything, so a price change means a whole new database and a Windows runner |
| Gate, `check_corpus.dart`, `corpus_gate.dart` | yes | per-part checks missing |
| Manifest, `CorpusBuildManifest` | yes, extend | no channel, part, source revision or price date |
| `corpus.yml` | rework | one channel; misses fixes to a version it already built; builds from `master`, whose schema may be ahead of every released app |
| `pages.yml` | yes, extend | stable file names: a cache can pair a new manifest with an old file |
| `corpus_update.dart`, `CorpusUpdateController` | replace | button only; swaps while something may be reading |
| Installer seed, `placeCorpus` | yes | knows one file |

Only `v1.0.0` is tagged, so **no released app reads today's `site/data/`
layout**. It can change freely, with no old format to keep alive.

---

## 2. What the sources offer

Checked 2026-12-18.

### 2.1 Versions and channels

- `GET /api/game-versions` lists every version with `code`, `channel`,
  `released_at` and `is_default`. `filter[channel]` takes `live`, `ptu` and
  `eptu`. LIVE's latest is `4.10.3-LIVE.13165946`. **PTU and EPTU are empty.**
- `?version=<code>` pins a request to one version. An unknown code is HTTP 422.
- The wiki team's public extract of the game files,
  `StarCitizenWiki/scunpacked-data`, has LIVE only too.
- **A version's data changes after it first appears.** The extract's 4.10.3
  got three more commits after its first one (Nov 13, then Nov 21, Dec 8 and
  Dec 10), fixes to armor names among them. Watching the version number alone
  would miss these.
- `GET /api/game-versions/{code}/changelog` gives added, removed and modified
  counts per entity type (4.10.2 to 4.10.3: 407 new items, 7 new ships, 16 new
  blueprints). Good for "what's new", not for fetching less: nearly every item
  counts as modified.

### 2.2 The pilot's own install

The launcher writes `<install>\<CHANNEL>\build_manifest.id` (JSON):

| Channel on this PC | Branch | Change number | Written |
|---|---|---|---|
| LIVE | `sc-alpha-4.10.0` | 13220821 | 2026-11-18 |
| PTU | `sc-alpha-5.0.0` | 13441759 | 2026-12-15 |

It's the same number as in the API's version code, so they compare directly.
Both installs are **newer than any published data**. Lagging the game is
normal, and A.V.A has to say so.

The game archive (`Data.p4k`, 166 GB LIVE, 169 GB PTU) holds what we'd need in
two files of about 33 MB together: `Data\Game2.dcb` (the game database, 341 MB
unpacked) and `global.ini` (English text). Reading the archive's file list
took under a second. Only the list was read; nothing was extracted.

### 2.3 What the game files contain

Checked against the public extract of 4.10.3, not this PC's own files.

| Data | In the extract |
|---|---|
| Ships, items, stats, ports, stock parts | yes (speeds, hull, insurance, power pools, emission, armor…) |
| DPS, power, cooling and signature totals | yes, but **calculated by the wiki's tool**, not stored by the game |
| Commodities | yes (206), with descriptions |
| Blueprints, quality curves, missions, drop chances | yes (contracts carry `Blueprints[{Chance, PoolContents}]`) |
| Places | yes: 2,120 entries, 2,044 named, with parents |
| Mining stats | yes: scanner signature, instability, resistance, tier |
| Where ores appear | partly: 47 ship-mining groups with relative odds, but vague names for some places ("Lagrange G", "Asteroid Cluster (Low Yield)") |
| Star system descriptions | only one-liners ("A class-G main sequence star.") |
| Prices, Galactapedia, photos | **no** |

### 2.4 Prices, straight from UEX

The wiki's prices come from UEX, one entity at a time (~570 requests for a
refresh). UEX's own API gives them in bulk:

| Feed (`api.uexcorp.space/2.0/…`) | Rows | Size | Updated in the last 7 days |
|---|---|---|---|
| `commodities_prices_all` | 2,596 | 1.0 MB | **86%** (23% in the last 24 h) |
| `items_prices_all` | 24,154 | 6.2 MB | 1% |
| `vehicles_purchases_prices_all` | 311 | 54 KB | 0 |
| `vehicles_rentals_prices_all` | 339 | 60 KB | 14% |
| `terminals` | 826 | 1.0 MB | 0.5% |

- **Five requests, about 8 MB**, and commodity prices are worth a **daily**
  refresh. "Updated" means re-reported, not necessarily changed.
- Matching UEX rows to ours: 87% of item rows carry the game's `item_uuid`;
  172 of 287 vehicles have one; commodities have none and match by name.
- UEX lists `live: 4.10.3` and `ptu: 5.0.0` as versions, but I saw no separate
  PTU prices.
- Its documentation states 120 requests a minute. I found no terms page.

### 2.5 The game's terms

CIG's EULA and terms of service both forbid reverse engineering the game. The
community does it openly, the wiki included, but reading the files inside
A.V.A would put **each pilot's account** at risk. So local reading waits for
CIG's answer (D8). The EULA also bans "automation software (bots)"; how that
applies to A.V.A's commands is covered in the SDK plan.

### 2.6 CIG's official SDK

Star Citizen 5.0 has an official local service for companion apps (read
2026-12-18). It reports the pilot's live state and triggers a list of actions.

- It has **no ship stats, items, blueprints or prices**, so it replaces nothing
  here.
- It names the current ship by class name, the kind of id our ships already
  use, and places by a "stable, non-localized record name". Storing the game's
  own names (6.1) lets live data find our facts.
- It doesn't say which channel or version is running, so `GameBuildProbe` (6.9)
  is still needed.
- Its terms don't cover reading `Data.p4k`. D8 stands.

---

## 3. What is local, what is online

This split is the backbone of the plan. *Game* is everything the game's own
files describe; *online* is everything they don't.

| Data | Part | Source now | Source later, if CIG agrees | Refresh |
|---|---|---|---|---|
| Ships, items, stats, ports, stock loadouts | **game** | wiki API, per version | the pilot's game files | new version or source fix |
| Commodities, blueprints, missions, drop chances | **game** | wiki API | the pilot's game files | same |
| Mining stats (signal, instability, resistance, rarity) | **game** | the wiki's extract (Strata today) | the pilot's game files | same |
| Places and what contains what | **game** | wiki API | the pilot's game files | same |
| In-game descriptions and their search text | **game** | wiki API | the pilot's game files | same |
| Commodity prices | **online** | UEX | UEX | daily |
| Item, ship and rental prices, terminals | **online** | UEX | UEX | fetched daily with the rest (same five requests); rarely change |
| Where to mine, and yields | **online** for now | Strata, plus the wiki's found-at places | the game files, once their place names match ours | when Strata changes |
| Galactapedia (1,480 articles) | **online** | wiki API | wiki API | monthly |
| Star system descriptions (90) | **online** | wiki API | wiki API | monthly |
| Ship photo links | **online** | wiki API | wiki API | with each game build; each photo is fetched once |

Rules that follow:

- The online part is **shared by LIVE and PTU**. Its prices and mining spots
  describe LIVE, so on PTU an answer using them says "LIVE price" or "on
  LIVE".
- With no internet, A.V.A answers everything from the last copies it has.
- Both parts are SQLite files on the pilot's PC. Nothing is looked up online
  while answering.

---

## 4. Principles kept, and the decisions this plan reverses

Kept:

- Every fact comes from the sources. The gate decides whether a build ships; a
  stop means fixing the parser, never loosening the check.
- The data is a **build artifact**: never migrated in place. Its schema
  version decides which app can open it.
- **No game memory or process access.** Reading `build_manifest.id` is file
  access, like `actionmaps.xml`.
- The lore pipeline (`EntityIndex`, `DriftLoreRepository`, `LoreSession`,
  templates) keeps its queries. Only where the rows live changes.
- The pilot's own data (`pilot.sqlite`) is never touched by any of this.

Reversed:

- **"Check for updates: button only"** (2026-10-25) becomes **automatic, on by
  default**, with an off switch. The app makes plain GET requests for static
  files: no account, no identifier, no telemetry.
- **One database file** becomes two parts.
- **Prices through the wiki** become prices straight from UEX, at build time.

---

## 5. Target design

```
 GitHub Actions (this private repo)
 ┌───────────────────────────────────────────────────────────────────────┐
 │ corpus-watch.yml   daily, ubuntu, ~1 min                              │
 │    new version, or a fix to one we built, per channel? ──┐            │
 │ corpus-game.yml    windows, only when needed             │            │
 │    LIVE and PTU alike: fetch pinned, build, gate  <──────┘            │
 │ corpus-online.yml  daily, ubuntu: prices, mining, changed links       │
 │                    monthly, windows: articles (new text to embed)     │
 │    └─> GitHub Releases: game-live-…, game-ptu-…, online-…             │
 │ pages.yml          copies the newest of each to the public site       │
 └───────────────────────────────────┬───────────────────────────────────┘
                                     │ artth02.github.io/ava/data/  (no login)
                                     v
 A.V.A: CorpusSync (at start, every 6 h, when the game updates)
        index.json → download what is newer → check SHA-256 → swap when quiet
        → opens? if not, back to the previous file

 %APPDATA%\com.ava\ava\universe\
     game-live.sqlite ─┐ the followed
     game-ptu.sqlite  ─┘ channel's        + online.sqlite, attached
```

**Why the same repo works:** the repo is private but its site is public, so
pilots download without a login. Builds are Releases, never commits, so the
repo doesn't grow.

---

## 6. Detailed design

### 6.1 Two files, one database to the app

`UniverseDatabase` keeps one set of table classes. The rows live in two files:

| File | Tables |
|---|---|
| `game-<channel>.sqlite` | manufacturers, items, ports, port types, ships, ship loadouts, commodities, blueprints, ingredients, missions, blueprint drops, entity attributes, locations, lore chunks (descriptions, stats), meta, **game ids** (new: kind, id, game uuid, game record name) |
| `online.sqlite` | shops, shop inventory, mineable sites, entity images, locations (places only the online sources name), lore chunks (articles, systems), meta |

How the app opens them (`openUniverse`, new, `lib/game/data/db/universe_open.dart`):

1. Open the game file read-only with `sqlite3`, `ATTACH` the online file as
   `online`, and hand the connection to Drift (`NativeDatabase.opened`).
2. SQLite looks a table name up in `temp`, then `main`, then attached files.
   So a table in only one file resolves by itself, joins across the two
   included (`shopInventory` with `shops`, for example).
3. Three tables are in both: `locations`, `lore_chunks` and the meta table.
   For the first two, `openUniverse` creates a temporary view of the same name
   (`SELECT … FROM main.x UNION ALL SELECT … FROM online.x`). Meta is read per
   file, by name.
4. Online chunk ids start at 1,000,000, so the two never collide.
5. No online file yet: attach an empty one with the same tables. A.V.A
   answers, and says it has no price data yet.

The schema declares no foreign keys, so nothing else assumes one file. To
prove in the first commit of phase 2: Drift works over the views, both files
stay unchanged on disk, and the whole question corpus gives the same answers
as with one file.

**Game ids** are how outside data finds our rows: UEX by uuid, the SDK by record
name. Ship and item ids are class names already. For places, stage 1 of the SDK
plan shows which name the game sends; whether the wiki's data has it isn't known
yet. If it doesn't, places match by display name and parent.

**Ids stay as they are.** `pilot.sqlite` keeps corpus ids for ships, items and
storage places. A rename of ids would orphan them, so the gate checks that ids
present in the last build still mean the same thing.

**Schema versions are per part**: `kGameSchemaVersion` (10, after today's 9)
and `kOnlineSchemaVersion` (1), each in its file's `user_version`. Changing the
online part never forces new game files.

### 6.2 Building the game part

`fetch_sources.dart --part game --channel live --game-version <code>`:

- **Pinned.** `version=<code>` goes on every versioned endpoint, and every
  record must report that version, or the build fails. This turns
  `gameVersionOf`'s majority vote into a check.
- **Cached by version *and* source revision.** Cache key:
  `<code>-<extract commit>`. The revision matters, because a version's data is
  corrected after it appears (2.1).
- **Mining stats** come from the extract's `resources/resources.json` and
  `resources/commodities.json` at that commit. Strata becomes the cross-check:
  a different value is a warning in the report.
- **No prices.** The "Sold at", "Rented at" and "Traded at" lines leave the
  chunk text (`chunk_builder.dart`, `_priceLine` and the commodity line).
  Price answers already come from `ShopInventory`.
- **Manifest** (`CorpusBuildManifest`) gains `part`, `channel`, `p4Change`,
  `sourceRevision`, `buildId` and `changelog`.

LIVE and PTU use this same command with a different `--channel`. Nothing in
the builder, the gate or the app branches on which one it is.

**Partly done in 1.102.1:** drop chances and quality curves come from the
extract, which took a build from 1,881 requests to about 620 with the same
result. Ships stay on the API: it works out totals (DPS, power, signatures) the
game files don't hold. Commodity pages (206) are the next ones to look at. The
extract states no license; ask about it with D2.

### 6.3 Building the online part

`fetch_sources.dart --part online` (plain Dart; `database.dart` imports no
Flutter, so this can run on Linux):

1. **Prices** from the five UEX feeds (`uex_source.dart`, new). Rows match our
   ids by uuid (`game ids`), then by normalized name, never by a fuzzy
   guess. Unmatched rows are counted and listed in the report. Matching runs
   against every published game part, so a PTU-only item can match too.
2. **Terminals' places** use the wiki's terminal-to-place mapping
   (`starmap_location` by `terminal_id`), saved when a game part is built. A
   terminal it doesn't know falls back to UEX's own city, station, outpost or
   moon name, with the same place-matching rules as today.
3. **Mining spots** as today: Strata, plus the wiki's found-at places.
4. **Articles and system texts**, monthly (photo links are saved when a game
   part is built, like the terminal places). New text needs
   embedding, so that run uses Windows. Daily runs carry the previous file's
   rows over unchanged and fail loud if any text would need embedding.

Nothing is published when nothing changed.

### 6.4 Quality gate, per part

| Part | Stops the build |
|---|---|
| game | today's gate: question corpus, shrink limits against the last build **of the same channel**, simulator check, integrity; plus ids that changed meaning |
| online | shrink limits; any price at or below zero; more than 5% of prices moving over 10x; fewer than 80% of item rows matched (87% carry a uuid today) |
| together | the question corpus, with each published game part + the new online part |

The first PTU build has no PTU baseline. It is compared with LIVE, and shrink
limits only warn.

### 6.5 CI

**`corpus-watch.yml`**: daily, ubuntu, ~1 minute. `tool/lore/plan_builds.dart`
(plain, testable Dart) decides what to build:

1. Reads `/api/game-versions` for every channel and the extract repo's latest
   commit.
2. Per channel, takes the newest version. Starts `corpus-game.yml` when that
   version has no build, **or** when the extract got a new commit for it that
   is over 12 hours old. The wait is for the API to catch up, and how long it
   takes still has to be observed.
3. Picks the code to build with: the newest released app tag, not `master`, so
   released apps can always read the result. Before the first release that
   knows this format, `master`.

An empty channel is simply skipped. **The day PTU data appears, it is built
with no change by anyone.**

**`corpus-game.yml`**: Windows. Inputs `channel`, `game_version`,
`source_revision`, `ref`, `accept_shrink`, `allow_older` (an older version
than the published one is refused without it), `fresh`. Fetch, build (reusing the last
build's embeddings), gate, publish as
`game-live-4.10.3-LIVE.13165946-<yyyymmdd-hhmm>`. A stop opens an issue with
the report, as today.

**`corpus-online.yml`**: daily on ubuntu (prices, mining), monthly on Windows
(articles). Publishes `online-<yyyymmdd-hhmm>`.

**`pages.yml`**: `assemble_site_data.dart` takes the newest release of each
part and channel, writes the compressed files and `index.json`.

**`release.yml`**: bundles the newest `game-live` and `online` next to
`ava.exe`.

`CORPUS_AUTO` stays as the single off switch for every schedule. Old builds
are deleted, keeping the last 10 per part and channel.

**Minutes a month** (estimates; a private repo's free plan includes 2,000 as
far as I know, and Windows counts double):

| Job | Runs | Minutes |
|---|---|---|
| watch | 30 | ~30 |
| game, LIVE | ~3 | ~240 |
| online, daily | 30 | ~180 |
| online, monthly articles | 1 | ~40 |
| pages | ~35 | ~35 |
| **total, LIVE** | | **~525** |
| game, PTU, once it exists | ~6 | +~480 |

### 6.6 What the site serves

`data/index.json`, plus files named by their own hash, so a cache can never
pair a new index with an old file:

```json
{
  "format": 2,
  "generatedAt": "2026-12-18T06:31:00Z",
  "game": [
    {
      "channel": "live",
      "schema": 10,
      "buildId": "game-live-4.10.3-LIVE.13165946-20261218-0623",
      "builtAt": "2026-12-18T06:23:00Z",
      "gameVersion": "4.10.3-LIVE.13165946",
      "p4Change": 13165946,
      "changelog": {"vehicle": {"added": 7, "removed": 6, "modified": 315}, "item": {…}},
      "file": {"path": "files/<sha>.sqlite.gz", "sha256": "…", "bytes": 14486982},
      "database": {"sha256": "…", "bytes": 57012224}
    }
  ],
  "online": [{
    "schema": 1,
    "buildId": "online-20261218-0552",
    "builtAt": "2026-12-18T05:52:00Z",
    "gameVersion": "4.10.3-LIVE.13165946",
    "pricesAt": "2026-12-18T05:40:00Z",
    "textsAt": "2026-12-01T05:52:00Z",
    "file": {"path": "files/<sha>.sqlite.gz", "sha256": "…", "bytes": 4069361},
    "database": {"sha256": "…", "bytes": 11341824}
  }]
}
```

When a schema changes, the last build of the old
one stays listed, so apps that haven't updated keep working.

**Bandwidth.** GitHub Pages has a soft limit of about 100 GB a month. If the
game file is ~18 MB compressed and the online file ~3 MB, a pilot who plays
every day downloads about 150 MB a month. That's room for roughly **650 daily
pilots**. If it gets tight, in this order:

1. Move the articles to their own monthly file, so the daily one is prices
   only. Do this from the start if the online file comes out above 3 MB.
2. Publish small patches (phase 7).
3. Host the files elsewhere. The address is one constant in the app.

### 6.7 The app: `CorpusSync`

New, in `lib/game/data/lore/sync/`, with no Flutter imports:

| File | What |
|---|---|
| `corpus_index.dart` | `index.json`, validated; anything malformed throws |
| `sync_plan.dart` | pure: index + installed + channel → what to download |
| `corpus_fetcher.dart` | download to `.part`, resume, size cap, SHA-256 |
| `corpus_store.dart` | current, previous and staged file per part; swap, roll back, rejected builds |
| `game_data_source.dart` | `GameDataSource`: `DownloadedGameData` now, `LocalGameFiles` later (6.8) |
| `corpus_sync.dart` | runs the steps below |

**When it checks:** 20 seconds after start, every 6 hours, at once when a file
is missing, when the game was patched (6.9), and on **Check now**. After a
failure: 1, 5 and 30 minutes, then 2 hours, then every 6.

**One check:**

1. Read `index.json` with its ETag. Unchanged: done, in a few hundred bytes.
2. For each part the pilot uses (the followed channel's game file, the online
   file), compare hashes. Only newer parts are downloaded, **and only the
   followed channel**.
3. Download, check the hash, unpack in an isolate, check the hash again, run
   SQLite's `quick_check`, check the schema version. Then it's *staged*.
4. **Swap when quiet:** no question in progress, none in the last 45 seconds,
   no Hangar or Loadout catalog loading. Close, rename, reopen. If Windows
   holds the file, it swaps at the next start.
5. **Warm up on the new file.** If that fails, go back to the previous one,
   remember the build as rejected and log it.

Each part swaps and rolls back on its own. A crash at any step leaves the
current file as it was, because it's never written in place.

**Disk:** current + previous per file, and a staged one during an update. A
channel the pilot hasn't followed for 30 days loses its previous copy.

**Settings:** `corpus.autoUpdate` (default on), `corpus.channel` (`auto`,
`live`, `ptu`; default `auto`), last check time, ETag.

**Installer seed:** `placeCorpus` places both seed files when nothing is
there, or when what is there has an older schema. Today's `universe.sqlite`
and its previous copy are removed once the new files open.

### 6.8 Later: reading the pilot's own game files

Only if CIG agrees (D8). Then `LocalGameFiles` replaces `DownloadedGameData`
**for every channel**, never for PTU alone, so LIVE and PTU keep behaving the
same. The online part doesn't change.

1. When `build_manifest.id` changes, read the two files from `Data.p4k`.
2. Parse them in a separate low-priority isolate, and calculate the totals the
   wiki calculates for us today (`simulateLoadout` already reproduces most).
3. Embed only changed text, with the model the app already has.
4. Run a small on-device check (row counts against the last build, a few known
   ships). Then the same staging, swap and rollback as a download.

The downloaded game part stays as the **fallback**: when a patch changes the
format and reading fails, A.V.A uses the download until an update fixes it.
Not measured yet: parse time, memory, and whether either file needs more than
unpacking.

### 6.9 Which game the pilot plays

`lib/game/data/game_build_probe.dart` reads `build_manifest.id` for every
install `ActionmapsLocator` finds. (The SDK can't tell us this.) The active channel is the one whose
`Game.log` changed last (its timestamp only, never its contents). No install
found: LIVE. `HOTFIX`, `TECH-PREVIEW` and any channel without data use LIVE.

- **Auto** follows the active channel. With no data for it:
  "You're on PTU 5.0. I only have LIVE 4.10.3 data."
- Game newer than the data: one chat note after the patch, and a line in the
  Lore card. Answers aren't hedged one by one.
- A patched game starts a check, then again every 3 hours for a day.

### 6.10 What the pilot sees

The unavailable note says what is wrong and offers the fix:

| State | Chat says | Button |
|---|---|---|
| Lore off | "Lore is off." | **Turn on** |
| Downloading | "Getting the game data (6 of 18 MB). I'll answer as soon as it's in." | progress |
| Missing (offline, or updates off) | "I don't have the game data yet." + why | **Download** / **Retry** |
| Needs a newer A.V.A | "The game data needs a newer A.V.A." | |
| Game data but no online data | answers normally; price questions: "I don't have prices yet." | |

- A question asked while the data downloads is answered when it lands (kept
  for 2 minutes).
- After a new game version, one silent chat note: "Game data updated to
  4.10.3: 7 new ships, 407 new items, 16 new blueprints." Price updates say
  nothing.
- **Lore card:** "4.10.3 LIVE · prices from today · checked 5 min ago"; the
  **Keep game data up to date** switch; **Data for** Auto / LIVE / PTU;
  **Check now**; **Restore previous** (which also stops that build from coming
  back).

### 6.11 Privacy, courtesy, credits

- The app requests static files from the product site only. Nothing about the
  pilot or their game is sent. This goes in the README and, with a yes, on the
  site.
- Load on others, from CI only: the wiki gets about 620 requests per build, at most
  two a second and one at a time, and its extract on GitHub one 17 MB fetch, plus
  one a day and a monthly article refresh (~10 requests); UEX
  gets five a day. A build run again on the same day reuses what was
  fetched. Every request names the project and links the product site.
- Credits stay as they are. UEX is already credited for prices.

---

## 7. What to throw away

| Thing | Fate | Why |
|---|---|---|
| `CorpusUpdater`, `CorpusUpdateController`, button-only rule | remove | `CorpusSync` replaces them |
| Single `universe.sqlite` | split | prices change daily, ships don't |
| `corpus.yml` | split into watch, game, online | different schedules and runners |
| Today's `site/data/` layout | replace at once | no released app reads it |
| Prices from the wiki, entity by entity | remove | five UEX requests instead |
| Prices inside search text | remove | a price change would mean re-embedding |
| Version detection from one vehicle | remove | `/api/game-versions` has the real list |
| Strata's mining *stats* | becomes a cross-check | the extract has them |
| Strata's mining *spots* | keep | the game's place names aren't usable yet |
| Patches, incremental and byte-stable builds | dropped from the main path | full files are small enough |
| Installer seed, `CORPUS_AUTO`, gate | keep | |

---

## 8. Phases

Each phase ships on its own, bumps the version, keeps `flutter analyze` clean
and the suite green, and updates CLAUDE.md and the docs it touches.

### Phase 1. Lore works, and the chat says what's wrong

- You: message the wiki maintainers (D2), then run the existing `corpus`
  workflow once with **force**. It is the first real run, so expect a fix or
  two. Its first publish makes today's **Check for updates** work.
- Code: the note with its cause and button (6.10), on today's updater.
  **Built in 1.97.0** (`game_data_providers.dart`, `NoteBubble`). The first
  corpus was published on 2026-12-18 (game 4.10.3), and the button was tried
  in the running app. Still open: the message to the wiki maintainers (D2),
  needed before phase 3 turns the schedule on.
- Tests: `chat_view_test` and `command_runner_test`, one case per state.
- **Done when:** a PC with no data shows the cause, and the button gets it.

### Phase 2. Two parts

**Built in 1.101.0.** What came out differently from the plan:

- It didn't wait for the SDK test: the game's uuid, slug and class name are all
  kept (`GameIds`), so whichever the SDK sends can be matched.
- **One file stays, for now.** The two halves are joined into the old
  `universe.sqlite` + `corpus.json` after every build, so CI, the site, the
  installer and "Check for updates" in released versions keep working until
  phases 3 and 4 replace them. The app opens the halves when they are
  installed, else the single file. Remove the join with `CorpusUpdater`.
- **The game half still reads two lists of place names** (star systems and
  Strata's) to keep today's place ids, which `pilot.sqlite` holds. The 33 places
  only miners name are in the online half.
- **`online-seed.json`** carries what the wiki's pages say that belongs online
  (terminal places, found-at, picture links). Phase 3 must publish it with each
  game build: the daily job needs it.
- The check that every ship is found by its game name found five that weren't
  (Eclipse, Guardian, Liberator, Nova, Shiv: a part or a knife has the name too).
  The ship now wins, unless the words name the part's type or fit it.
- The first PTU build's "compare with LIVE, only warn" isn't built (no PTU data
  exists yet): phase 5.

The plan as written:

- Runs after stage 1 of the SDK plan, which shows what place id to store.
- `openUniverse` (attach and views), per-part schemas, `game ids`, `--part`, pinned
  versions, `uex_source.dart`, mining stats from the extract, price-free
  search text, per-part manifest and gate. `refresh_corpus.ps1 -Part game|online|both`.
  The `AVA_LORE_DB` tools take the folder.
- Tests: the question corpus gives the same answers from two files as from
  one; files unchanged after use; an online file newer or older than the game
  file (unknown ids ignored); UEX matching by uuid, by name, unmatched; a mixed
  version fails; no online file; every listed ship found by its game name.
- **Done when:** both parts build locally, pass the gate, and the app answers
  from them.

### Phase 3. The job runs itself

**Built in 1.102.0, switched on 2026-12-19** (`CORPUS_AUTO`). Left to do: send
the messages in D2 and D9. What came out differently from the plan:

- **One schedule, not two.** `corpus-watch.yml` also decides the day's online
  build, so `CORPUS_AUTO` switches off one thing and prices never race a game
  build they must be matched to: a LIVE game build starts the online one itself.
- **The 12-hour wait is for new versions too**, not only for corrections.
- **A stopped build isn't retried** while its issue is open: it would cost
  another 620 requests to stop the same way.
- **Corrections are built a week apart** (1.102.1). 4.10.3 had three in five
  weeks, and each costs as much as a new version.
- **The wiki's answers are kept per version and commit**, not per day, so a
  failed build is repeated without asking again.
- **The site still serves the single `universe.sqlite` too**, joined from the
  halves, for today's "Check for updates" and the installer. It goes in phase 6.
- **`online` is a list** in `index.json`, like `game`: the online half has a
  format of its own, and its last older one must stay listed as well.
- **The articles stayed in the online file** until phase 4 split them off.

The plan as written:

- `corpus-watch.yml` with `plan_builds.dart`, `corpus-game.yml`,
  `corpus-online.yml`, `assemble_site_data.dart`, `pages.yml`, `release.yml`.
  Remove `corpus.yml`. Then set `CORPUS_AUTO=true`.
- Tests: `plan_builds_test`: new version, corrected version, empty PTU, first
  PTU version, nothing to do.
- **Done when:** a new version and a day's prices each reach the site with
  nobody involved.

### Phase 4. The app updates itself

**Built in 1.105.0.** What came out differently from the plan:

- **Nothing is renamed.** Files are named by their content and
  `installed.json` says which are in use, so switching is one small atomic
  write. A crash, or Windows holding a file open, can't leave half a switch.
- **The articles are a third file.** The site splits the online half
  (`splitOnlineHalf`); builds and releases keep two halves. A day's update is
  the prices alone: 1.2 MB instead of 4.1. With a new game file every few
  weeks, a daily pilot downloads about 80 MB a month instead of 165.
- **New data is tried before the switch**, not after: opened on an isolate as
  the app does and asked a few things. So there is no roll back to do: a bad
  file is never in use. What is in use and stops opening (a damaged disk) gives
  way to the one before.
- **The seed stays where the installer put it** and is read in place, not
  copied: 68 MB less on disk.
- **A question waiting for its first data skips the 45 quiet seconds.**
- No `GameDataSource` seam yet: it comes with a second source (6.8).
- Measured against the live site from an empty folder: first question to
  answer in 5.3 s, 18.6 MB.

The plan as written:

- `lib/game/data/lore/sync/*`, read-only open, quiet swap, rollback, seed,
  settings, Lore card, the delayed answer, the update note. Remove
  `CorpusUpdater`.
- Tests: index validation; every plan outcome; resume, truncated and oversized
  downloads; a crash between each step; the swap waits for a question; rollback
  after a failed warm-up; each part on its own.
- **Done when**, on a clean Windows profile:
  1. The first question downloads the data and gets its answer by itself.
  2. A new build arrives while A.V.A runs, with no failed answer.
  3. A broken build rolls back by itself.

### Phase 5. LIVE and PTU

- `GameBuildProbe`, Auto channel, the "LIVE price" wording on PTU, the "game
  is newer" note, the check after a patch.
- Tests: LIVE and PTU installed; none installed; a malformed manifest; PTU
  with and without data; switching channels and back. PTU is tested with a
  fixture until real data exists.
- **Done when:** on this PC, A.V.A says PTU data isn't available and answers
  from LIVE, and switches to a published PTU fixture with no code change.

### Phase 6. Clean up

- Rewrite CLAUDE.md's Lore network paragraph and Commands, and
  `docs/lore-corpus-sources.md`. Mark `docs/corpus-refresh-plan.md` phases 3
  and 4 as replaced. Offer a site update.

### Phase 7. Optional, each on its own trigger

- **Local game files** (6.8): only if CIG says yes.
- **Patches:** only if bandwidth or download size becomes a real problem.
  Measure page-level patches against bsdiff on two real builds first.
- **Mining spots from the game files:** once the place names can be matched.

**Order, with the SDK plan:** phase 1 → SDK stage 1 (a small read-only test) →
phases 2 to 4 → SDK stages 2 and 3 → the rest of both. Within this plan, 3 and 4
both need 2, and updates are hands-free after 4.

---

## 9. Risks

| Risk | What happens | Answer |
|---|---|---|
| PTU data never gets published | PTU pilots get LIVE data | clearly labelled; ask the maintainers (D2); 6.8 if CIG agrees |
| The wiki lags the game (normal) | answers describe the last patch | A.V.A says so once, not in every answer |
| The wiki API changes or goes away | no new game data | the gate stops bad builds; pilots keep the last good data; the extract repo is a second source |
| UEX changes, or objects | no new prices | the last prices stay, with their date; the wiki's prices as a fallback |
| UEX rows that match nothing | missing prices | counted in every report; the gate stops below 80% |
| Two parts from different days | an id in one is missing in the other | unknown ids are ignored; tested |
| Drift over attached files or views misbehaves | phase 2 stalls | proven first; the fallback is merging both parts into one file on the PC after download |
| A bad build passes the gate | wrong answers | automatic rollback if it won't load; **Restore previous**; the question joins the corpus |
| A swap during a question | a failed answer | swaps wait for quiet |
| Bandwidth on GitHub Pages | throttling | 6.6's three steps |
| Build minutes | jobs stop until next month | ~525 a month for LIVE; check after the first month and again when PTU starts |
| CIG says no to reading game files | no local source | nothing changes: downloads are the main path |
| CIG says no to sharing facts taken from them | could reach the wiki data we download too | ask first (D8) |

---

## 10. Decisions

**Agreed in the discussion (2026-12-18):**

- Everything stays in this repo; pilots download from its public site.
- LIVE and PTU behave the same, each with its own local copy.
- Game data and online data are separate parts, split as in section 3.

**Recommended, and assumed by this plan** (say so if you disagree):

- **D1.** Automatic updates on by default, with an off switch.
- **D2.** Message the wiki maintainers before turning on the schedule, and ask
  about PTU data in the same message. *Yours to do.*
- **D3.** Follow the channel the pilot plays; LIVE when it has no data.
- **D4.** Refresh prices **daily**. (Weekly was suggested earlier; UEX's bulk
  feeds and the 86% figure settled it.)
- **D5.** Take prices out of the search text. The gate must still pass.
- **D6.** Keep the repo private. Check your plan's minute limit.
- **D7.** Keep the starter data in the installer.

**Open:**

- **D8.** Ask CIG whether a fan app may read the game's data files on the
  pilot's PC, whether LIVE and PTU differ, and whether facts taken from them may
  be shared as a download. *Yours to do*, in one message with the SDK plan's
  three questions about commands. Phases 1 to 6 don't wait for it.
- **D9.** Ask UEX about their terms of use for a daily bulk download. *Yours to
  do*, before phase 3 turns the schedule on.

**Left out on purpose:** the pilot's own profile stays one for all channels.
PTU progress is usually separate from LIVE's, so that may deserve its own plan
later.

---

## 11. Unblock today

Until phase 1 is done, either:

1. From **your own** terminal (not one Claude started: the desktop app gives
   its programs a private AppData), in `D:\Projects\ava`:
   `powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1 -Install`
   (~20 to 30 minutes). Then restart A.V.A. It needs the search model
   (`embedding/`) in your app data.
2. Or on GitHub: Actions › corpus › Run workflow, with **force**. When it
   publishes, press **Check for updates** in the Lore card.
