# Lore corpus: where the data comes from, and how to refresh it

This is the maintenance doc for `universe.sqlite` (the lore RAG corpus,
`docs/lore-rag-plan.md`). It exists because the corpus goes stale every time
CIG patches the game — read this before re-running the builder, not the
design doc (which describes the target architecture, not the day-to-day
"how do I pull fresh data" workflow).

## Source: `api.star-citizen.wiki`, build-time only

`lib/game/data/lore/ingest/star_citizen_wiki_source.dart` calls
`api.star-citizen.wiki` (`StarCitizenWiki/API` on GitHub — the same org that
runs `scunpacked-data` and `starcitizen.tools`). **This is a corpus-builder
dependency, not a runtime one.** Only `tool/lore/fetch_sources.dart` ever
calls it; the shipped app only opens the placed `universe.sqlite` file
(`lib/game/data/db/universe_db_locator.dart`), exactly like the whisper/
sherpa/embedding models. Re-running the builder is how the corpus catches up
to a new game patch — there is no live refresh path, by design (see
`docs/lore-rag-plan.md`'s "Corpus is a placed dependency" decision).

**Terms**: non-commercial use only; credit "api.star-citizen.wiki" wherever a
lore answer cites its source (`kScWikiAttribution` in `corpus_manifest.dart`).
`docs/lore-rag-plan.md`'s original data-sources decision named
`scunpacked-data` + scraping `starcitizen.tools` directly; that was replaced
during increment 2 once this API turned out to cover the same ground (plus
prose and real terminal prices) through a documented, paginated, rate-limited
API instead of HTML scraping — see that file's own increment-2 notes for the
full comparison.

### Endpoints used, and why each needs the shape it needs

| Endpoint | What it gives | Gotcha found the hard way |
|---|---|---|
| `GET /api/vehicles` (list) | Ship roster + slugs | **Missing the gun nested inside a gimbal mount** — everything else (missile racks, shields, coolers, power plants, quantum drives) comes through fine from the list; only the gun doesn't. Fixed by fetching each ship's own detail endpoint too (below). |
| `GET /api/vehicles/{slug}` (detail) | Full ship, `ports[]` complete including the gun | One call per ship (297 total). This is *why* the builder is slow now — see budget below. |
| `GET /api/items?filter[type]=X` | Items of one kind, paginated | `type`/`sub_type` don't distinguish weapon *lines* (a Klaus & Werner laser repeater and someone else's ballistic cannon both report `sub_type: "Gun"`). Use `vehicle_weapon.type` ("Laser Repeater") for the family grouping instead — see `kItemKindApiTypes` in `corpus_manifest.dart` for the kind→API-type map. |
| `GET /api/commodities` (list) | Commodity roster | **`uex_prices` is always `null` on the list response**, even with `?include=locations`. Real terminal buy/sell data only appears on the single-resource endpoint. |
| `GET /api/commodities/{slug}?include=locations` (detail) | `uex_prices.purchase[]` — real per-terminal prices, dated | One call per commodity (206 total). The API reports `0` for the direction a terminal doesn't do (buy-only vs. sell-only) — converted to `null` on our side, never both null. |
| `GET /api/starsystems` | Official, multilingual system prose | Used directly from the list — no per-system detail call needed. |
| `GET /api/galactapedia` | CIG's in-universe encyclopedia, multilingual, `translations` inline in the list | Filter out `"Pending review by the Ark research team..."` stub articles and anything under 30 characters — not every article has been written yet. |

**Not sourced from anywhere yet** (schema has the tables; nothing writes to
them): FPS armor/weapon items (`Char_Armor_*`, `WeaponPersonal` — ship-focused
Q&A was the priority; the filter values exist in `kItemKindApiTypes` if this
gets picked up later), `scunpacked-data` as a cross-check (deliberately
deferred, not required for the corpus to work).

## Source: `SeekND/Strata`, build-time only

`lib/game/data/lore/ingest/strata_mining_source.dart` fetches
[`mining_data.json`](https://github.com/SeekND/Strata) — a community mining
reference for Star Citizen — directly from `raw.githubusercontent.com`, same
build-time-only posture as `api.star-citizen.wiki`. It fills `MineableSites`
(the one table listed above as never sourced) and adds mining-relevant facts
(`scanner_signal`, `mining_instability`, `mining_resistance`) to whichever
`Commodities` rows the wiki already ingested — merged into the existing
`specsJson`, never overwriting it.

**Caveat: the Strata repo has no LICENSE file** (checked live via the GitHub
API). Its numbers — ore instability/resistance, the scanner signal a
prospector reads off a rock — are game-mechanic facts, the same category as
every stat already pulled from `api.star-citizen.wiki`, not SeekND's own
creative expression, so this is treated the same way as that source: fetched
fresh at build time (never vendored into this repo as a static copy), and
always credited (`kStrataAttribution` in `corpus_manifest.dart`, stored as
`CorpusMeta['attributionMining']`). Revisit this posture if SeekND ever adds
explicit terms.

**Name matching, not shared ids.** Strata uses its own uppercase ore/location
keys (`IRON`, `AARON_HALO`), unrelated to the wiki's slugs — every join is by
`normalizeName(display name)` (`lib/core/text/normalize.dart`). A commodity or
location with no match is skipped and counted in the build log, never
fuzzy-guessed. Locations Strata has that the wiki's `/api/starsystems` never
produces (asteroid belts, Lagrange points, clusters — the wiki only rows
systems, not sites inside them) get a new `Locations` row,
`strataNewLocations`, id-prefixed `strata_` to avoid colliding with a wiki id.

**Deliberately not ingested**: Strata's `equipment` (mining lasers/heads/
modules — no existing `Items`/`ItemKind` slot fits "mining laser", and it's a
different Q&A shape) and `refineries` (yield comparison is a planning/economy
feature, not a "what's the X of Y" lookup). Pick these up only if a real
question demonstrates a real gap, same discipline as everything else in this
file.

## Refreshing the corpus

```powershell
powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1
```

Runs both stages in order and stops on the first failure. Or run them
separately:

```bash
dart run tool/lore/fetch_sources.dart [--out tool/lore/out]
```

Pure Dart (no Flutter, so no `path_provider` — matches every other `tool/`
script). Writes `tool/lore/out/normalized.json` (gitignored). Then:

```bash
flutter run -d windows --release -t tool/lore/build_universe_db.dart
```

Stage 2 is a Flutter entrypoint (needs the ONNX platform channel), not `dart
run`. It embeds every chunk with the same on-device model the app uses for
intent classification (fails loud if `<app-support>/embedding/` is empty —
install it from Voice settings first), and writes the whole corpus —
structured tables and embeddings together — to
`<app-support>/universe/universe.sqlite`, replacing any file already there.

**Ships in the installer.** `tool/release.sh windows` copies whatever sits at
`<app-support>/universe/universe.sqlite` into the Release folder as a loose
`universe.sqlite` next to `ava.exe` before zipping/packaging (a warning, not a
failure, if nothing's there — run this refresh first). Every fresh install
seeds its own `<app-support>/universe/universe.sqlite` from that bundled copy
the first time lore looks for a corpus (`universeDbProvider`,
`universe_db_locator.dart`) — an existing install is never overwritten by a
newer bundled corpus on update, so re-run the refresh and reinstall (or wait
for an in-app updater, not built yet) to pick up a patch's changes.

**Request budget**, current corpus (2026-09-23, SC 4.10.0-LIVE): 297 vehicle
detail calls + 9 paginated item-type fetches (903 items) + 206 commodity
detail calls + a handful of starsystem/galactapedia pages (90 systems, 1480
galactapedia articles) ≈ 550 requests, a courtesy 150 ms pace between each →
a few minutes end to end. The vehicle and commodity detail calls are the bulk
of it and the reason a refresh isn't instant; if `api.star-citizen.wiki` ever
exposes guns/prices on the list endpoints this collapses to a handful of
paginated calls.

**Last real run's numbers** (2026-09-23): 297 ships / 6170 loadout rows, 903
items, 206 commodities / 2576 terminal listings across 116 shops, 90 star
systems, 1479 usable galactapedia entries → **2975 chunks**. These will drift
every patch; don't treat them as current without re-running the builder.

## When something looks wrong after a refresh

- A ship's loadout looks empty or missing a gun → check `fetchVehicleDetail`
  is still being called per ship (not just the list endpoint) and that the
  API still nests the gun as a sibling `ports` field on the mount's own port
  entry, not inside `equipped_item` — that structural detail is exactly what
  broke the first version of this parser (`_collectLoadout` in
  `star_citizen_wiki_source.dart` has the full explanation inline).
- A commodity shows no prices → same shape of bug: confirm `uex_prices` came
  from the per-resource `fetchCommodityPrices` call, not the list.
- New item/ship kinds needed → extend `kItemKindApiTypes`
  (`corpus_manifest.dart`) with the new `filter[type]` value(s); the API's
  `GET /api/items/filters` endpoint lists every valid `type`/`sub_type` with
  live counts if the exact string is unclear.
