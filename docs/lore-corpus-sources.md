# Lore corpus: where the data comes from, and how to refresh it

This is the maintenance doc for the game database (the lore RAG corpus,
`docs/lore-rag-plan.md`). **It has two halves**, built and checked apart
(`docs/corpus-auto-update-plan.md`, phase 2):

| Half | File | From | Changes |
|---|---|---|---|
| game | `game-live.sqlite` | the wiki API pinned to one game version; mining stats from the extract of the game files | with a game version |
| online | `online.sqlite` | UEX (prices), Strata (mining spots), the Galactapedia and star systems | daily (prices) |

The app opens them as one database (`universe_open.dart`) and fetches newer
ones itself from the product site, where the online half is served as two
files, prices and articles (`splitOnlineHalf`). The site also serves both
halves joined into the single `universe.sqlite`, for A.V.A before 1.105.

One thing in the online half comes from this repo: the hand-written place
lines (`assets/game/data/sc_places.json`). Stage 1 checks the file and stores
it in the half's meta table as `placeGuide`, so an edit reaches installed apps
with the next daily build. It needs no schema bump: apps that don't know the
key ignore it, and an app given data without it uses its bundled copy.

This doc It exists because the corpus goes stale every time
CIG patches the game — read this before re-running the builder, not the
design doc (which describes the target architecture, not the day-to-day
"how do I pull fresh data" workflow).

## Source: `api.star-citizen.wiki`, build-time only

`lib/game/data/lore/ingest/star_citizen_wiki_source.dart` calls
`api.star-citizen.wiki` (`StarCitizenWiki/API` on GitHub — the same org that
runs `scunpacked-data` and `starcitizen.tools`). **This is a corpus-builder
dependency, not a runtime one.** Only `tool/lore/fetch_sources.dart` ever
calls it; the shipped app only opens the placed database
(`lib/game/data/db/universe_db_locator.dart`), exactly like the whisper/
sherpa/embedding models. Re-running the builder is how the corpus catches up
to a new game patch — there is no live refresh path, by design (see
`docs/lore-rag-plan.md`'s "Corpus is a placed dependency" decision).

**Terms** (checked 2026-09-27): the API states **no license** for the data it
serves. Its footer says "All content on this site not authored by its host or
users are property of their respective owners", and its GitHub README says
the code is MIT and the game content belongs to Cloud Imperium. So nothing
here is CC BY-SA (an earlier build labelled Galactapedia text that way; that
was wrong). The game data and every text we reuse (Galactapedia articles,
in-game descriptions) are Cloud Imperium's, used non-commercially as fan
content and credited wherever an answer cites them. `LoreChunks.license`
records which: `game-data` (A.V.A's own lines built from game data) or
`cig-text` (Cloud Imperium's own words). A reply's Sources name what it used
(`corpus_manifest.dart`): `kGameDataCredit`, `kGalactapediaCredit`,
`kGameTextCredit`, `kUexCredit` for terminal prices, `kStrataAttribution` for
mine sites.
`docs/lore-rag-plan.md`'s original data-sources decision named
`scunpacked-data` + scraping `starcitizen.tools` directly; that was replaced
during increment 2 once this API turned out to cover the same ground (plus
prose and real terminal prices) through a documented, paginated, rate-limited
API instead of HTML scraping — see that file's own increment-2 notes for the
full comparison.

**Pinned to one game version.** The game half's fetch asks
`/api/game-versions` for the channel's newest version (or takes
`--game-version`) and sends `version=<code>` with every request that takes one
(not star systems or the Galactapedia). Every vehicle, item, mission and place
record must say it is from that version (`expectGameVersion`), else the build
fails; commodity and blueprint rows don't say. The API's answers for a version
are corrected after it first appears, so the build also records the extract's
commit (`sourceRevision`).

**Its prices are not used any more** (they are UEX's, asked one entity at a
time), but its terminals' places are: see `online-seed.json` below.

### Endpoints used, and why each needs the shape it needs

| Endpoint | What it gives | Gotcha found the hard way |
|---|---|---|
| `GET /api/vehicles` (list) | Ship roster + slugs | **Missing the gun nested inside a gimbal mount** — everything else (missile racks, shields, coolers, power plants, quantum drives) comes through fine from the list; only the gun doesn't. Fixed by fetching each ship's own detail endpoint too (below). |
| `GET /api/vehicles/{slug}` (detail) | Full ship, `ports[]` complete including the gun; `uex_prices.purchase[]`/`rental[]` (where it's sold and rented, with prices); flight and ops stats (`speed.boost_forward`, `agility`, `fuel`, `quantum`, `armor`, `insurance`, `mass_total`) | One call per ship (297 total). This is *why* the builder is slow now — see budget below. A terminal can appear in both `purchase[]` and `rental[]`: one listing row, both prices. |
| `GET /api/items` | **Every item** (12,361 rows, ~100 `type`s on 2026-09-28), paginated, **with `uex_prices`** (where each item is sold) and each type's own blocks (`shield`, `power_plant`, `cooler`, `quantum_drive.standard_jump`, `missile`, `vehicle_weapon`, `personal_weapon`, `emission`, `resource_network`, `distortion`, `durability`, `temperature_resistance`, `ports`, `is_base_variant`) | `type`/`sub_type` don't distinguish weapon *lines* (a Klaus & Werner laser repeater and someone else's ballistic cannon both report `sub_type: "Gun"`). Use `vehicle_weapon.type` ("Laser Repeater", or `personal_weapon.type`: "Sniper Rifle") for the family grouping instead. `itemKindOf` (`corpus_manifest.dart`) maps each `type` to an `ItemKind`; a type it doesn't know is stored as `other` and named in the log. `Cargo` (commodity crates) is skipped. Unlike commodities, item prices *are* on the list rows — no per-item detail call. An item port names what it holds by uuid (`equipped_item_uuid`), not class name. **Ask with `sort=class_name`**: in the default order items sharing a name have no fixed place, so across pages some came twice and as many never came (68 on 2026-12-18). |
| `GET /api/commodities` (list) | Commodity roster | **`uex_prices` is always `null` on the list response**, even with `?include=locations`. Real terminal buy/sell data only appears on the single-resource endpoint. |
| `GET /api/commodities/{slug}?include=locations` (detail) | `uex_prices.purchase[]` — real per-terminal prices, dated; `kind` (harvestable / remains / mineable); `locations[]` — where it's got: each place's `name`, `type`, `parent_name`, `system`, and `resources[].group_name` (how) | One call per commodity (206 total). The API reports `0` for the direction a terminal doesn't do (buy-only vs. sell-only) — converted to `null` on our side, never both null. Each terminal also carries `starmap_location {name, slug, type_name, parent_name, star_system_name}` — its uuid is a starmap id no other source uses, so the shop is joined to `Locations` by name (`resolveShopLocations`, see "Data model" below). |
| `GET /api/locations` | The game's star map (2,034 places): `uuid`, `slug`, `name`, `parent`, `system` | Says which places the game itself knows: those go in the game half with the game's uuid (`place_split.dart`). Names repeat ("Stanton Gateway" in Nyx and in Pyro): matched by parent too, else no id. |
| `GET /api/game-versions`, `/{code}/changelog` | The versions per channel; what one added, removed and changed | The changelog goes in the manifest and the report. |
| `GET /api/starsystems` | Official, multilingual system prose | Used directly from the list — no per-system detail call needed. |
| `GET /api/galactapedia` | CIG's in-universe encyclopedia, multilingual, `translations` inline in the list | Filter out `"Pending review by the Ark research team..."` stub articles and anything under 30 characters — not every article has been written yet. |
| `GET /api/blueprints` | Every crafting blueprint (1,606): `output_name`, `output_class`, `output.type_label`/`grade`, `craft_time_seconds`, `is_available_by_default`, `ingredients[{name, kind resource\|item, quantity_scu\|quantity}]` | Three rows have no `output_name` (named by `key`); 14 output names are shared by two blueprints. The list row has the ingredients. |
| `GET /api/missions?filter[has_blueprints]=true` | The missions that can award a blueprint (794): `title`, `mission_giver`, `illegal` | The list names the blueprints but not the odds: those come from the extract (below). `star_systems` is empty, so missions have no location. |


**Every item, and what is left out.** Of the 12,361 rows (2026-09-28): 8,148
items, 946 unlisted ship parts, 1,586 stubs, 1,473 crates, 73 carryables.
- A row with no description is a debug/unreleased stub and is skipped, except
  a ship part that draws power or coolant (`resource_network`): a flight
  controller, a fuel tank, life support. That one is kept **unlisted**
  (`Items.listed` false) because a ship's stock port holds it and the loadout
  simulator needs what it draws. It has no name to ask about, no chunk, and
  is never a ranking's answer; one no port holds is dropped.
- A carryable (`other`, `consumable`) named exactly like a commodity
  ("Aphorite", "Blue Bilva", "SLAM") is dropped
  (`dropItemsNamedLikeCommodities`): the commodity is what a pilot finds and
  sells, and an item wins a tied name.
- A colour/edition variant of a cosmetic kind (`kCosmeticItemKindNames`:
  paint, flair, clothing, armor; the API's `is_base_variant` false) matches
  its exact name only, never a misheard one, and has no chunk; twenty jackets
  differing in colour would otherwise crowd every fuzzy and vector search.

## Source: UEX, build-time only

`uex_source.dart` takes every terminal price from UEX's own bulk feeds
(`api.uexcorp.space/2.0`): terminals, vehicles, and the prices of commodities,
items, ships for sale and for rent. Six requests for what took ~1,500 through
the wiki, and the same numbers (compared on 2026-12-18: all 2,596 commodity
listings, 20,924 of 20,941 item prices; the rest had simply moved since).

- **Matching** (`UexTargets`): an item or ship by the game's uuid (`GameIds`)
  when its name agrees, else by its exact normalized name (a ship's also with
  the maker left out), else by the uuid alone. The name wins a disagreement
  because UEX has the wrong uuid on some (20 on 2026-12-18: its J-5 Helmet
  carries the Exo-8's). Of several items sharing a name: the one the wiki has
  prices on (`pricedAs` in the seed), else the plain one the others are versions
  of, else none. A commodity goes by name. Never a fuzzy guess; what matches
  nothing is listed in `report.md` (25 names, 1% of the item rows).
- **Fewer rows than before, same prices**: the wiki put one price on every item
  of a name (a Bengal's own cannon "sold" like the plain one); UEX's uuid says
  which is sold.
- **Where a terminal is**: the place the wiki gave for it, saved by the game
  half's fetch. A terminal it doesn't know goes by the city, station, outpost
  or moon UEX names, in its own star system; a place only UEX names gets a
  `uex_` row under its planet or moon.
- A price of 0 means the terminal doesn't do that; a negative one stops the
  build.

## Source: the game files' extract, build-time only

`StarCitizenWiki/scunpacked-data` on GitHub, by the team behind the API, read
at one commit (the newest titled with the game version). It states no license,
like the API; the data is Cloud Imperium's. Three things come from it.

**Drop chances and quality curves** (`extract_crafting_source.dart`, since
1.102.1). The API only tells these one page at a time: 794 missions and 463
blueprints, two thirds of a build's requests.

- `blueprints.json`, one file: `Tiers[0].Requirements` (ingredient groups,
  nested) and each group's `Modifiers`, what material quality (0-1000) does to
  the part it makes. Read for blueprints whose output is a ship part
  (`kQualityPartTypes`) → `Measure.qualityModifiers`: per group and stat,
  (quality, factor) points. Stage 1 logs properties nothing simulates.
- `contracts/`, one file per mission: `Blueprints[{Chance, PoolUUID,
  PoolContents[]}]`. Git brings the whole folder in one go (about 17 MB), so
  **a game build needs `git`**. A pool shares one chance across its blueprints
  and the pick within it isn't stated, so answers say "can drop from" and show
  the pool's chance, never a per-blueprint odds.

Names, ingredients, titles and givers still come from the API's lists: the
extract leaves nine missions untitled and lists a material used twice as two.
A blueprint or mission the API lists and the extract lacks stops the build.
Compared on 4.10.3: all 8,495 drops and 458 curves are the same either way.

**Mining stats.**
`extract_mining_source.dart` reads mining instability, resistance, scanner
signature and rarity (two JSON files). An ore's stats sit on what it refines
into. Only rocks made for one ore count
(`MineableRock_AsteroidRare_…`), not the generic asteroid types. Rarity comes
from the rock's class name: the record's own `Tier` contradicts it for two
ores on 4.10.3. Strata's numbers are compared, and a difference is a line in
the report (none on 2026-12-18; the extract has 13 values Strata lacks).

## Source: `SeekND/Strata`, build-time only

`lib/game/data/lore/ingest/strata_mining_source.dart` fetches
[`mining_data.json`](https://github.com/SeekND/Strata) — a community mining
reference for Star Citizen — directly from `raw.githubusercontent.com`, same
build-time-only posture as `api.star-citizen.wiki`. It fills `MineableSites`.
Its mining measures (`strataCommodityAttributes`) are only the cross-check for
the extract's now. Only the tiers `common`/`uncommon`/`rare`/
`epic`/`legendary` are a rarity; `fps` and `vehicle` name a mining method.
An ore whose entries disagree on the tier gets no rarity, and the log says so.

**Caveat: the Strata repo has no LICENSE file** (checked live via the GitHub
API). Its numbers — ore instability/resistance, the scanner signal a
prospector reads off a rock — are game-mechanic facts, the same category as
every stat already pulled from `api.star-citizen.wiki`, not SeekND's own
creative expression, so this is treated the same way as that source: fetched
fresh at build time (never vendored into this repo as a static copy), and
always credited (`kStrataAttribution` in `corpus_manifest.dart`, stored as
`CorpusMeta['attributionMining']`). Revisit this posture if SeekND ever adds
explicit terms.

**Name matching, then the id.** Strata uses its own uppercase ore/location
keys (`IRON`, `AARON_HALO`) — joins are by `normalizeName(display name)`
(`lib/core/text/normalize.dart`), and for commodities also by the wiki's own
id (`commodityJoinKeys`): Strata spells some ores its own way ("Quantanium",
"Carinitepure"), but those are the game's class names, which the wiki ids
share (`Quantanium`, `CarinitePure`). Found by the audit: Quantainium had no
mine site and no mining stat at all. A commodity or location with no match is
skipped and named in the build log, never fuzzy-guessed. Locations Strata has that the wiki's `/api/starsystems` never
produces (asteroid belts, Lagrange points, clusters — the wiki only rows
systems, not sites inside them) get a new `Locations` row,
`strataNewLocations`, id-prefixed `strata_` to avoid colliding with a wiki id.

**The location tree.** "Closest spots" answers compare places by their
parents (`lib/game/domain/lore/proximity.dart`: same place, same planet, same
system, elsewhere — the sources carry no coordinates, so there are no
distances). `strataNewLocations` therefore also adds the planets in Strata's
`planets` table that host a site without being one (ArcCorp, Crusader, Pyro
V, Nyx I-III), and parents every new row on its Strata `parent` code: Magda →
Hurston, Adir → Pyro V, Yela Belt → Yela, HUR-L1 → Hurston. A code naming
nothing falls back to the system and is named in the log ("parent codes
unresolved"). Before this, every moon hung straight off its system and "near
Hurston" meant nothing.

**Deliberately not ingested**: Strata's `equipment` (mining lasers/heads/
modules — no existing `Items`/`ItemKind` slot fits "mining laser", and it's a
different Q&A shape) and `refineries` (yield comparison is a planning/economy
feature, not a "what's the X of Y" lookup). Pick these up only if a real
question demonstrates a real gap, same discipline as everything else in this
file.

## Data model (corpus v11; schema: single file v9, game half v10, online half v1)

`lib/game/data/db/database.dart`: one set of table classes, and
`UniverseDatabase.tablesOf` says which half holds each. Shops, ShopInventory,
MineableSites and EntityImages are the online half's; Locations, LoreChunks and
CorpusMeta are in both (the online half adds the places only its sources name,
and articles, whose chunk ids start at 1,000,000); the rest is the game half's.
A row naming an id the other half lacks (halves from different days) is
ignored.

Identity and facet columns stay on the
entity tables (they filter and disambiguate); **every stat lives in one typed
table**, `EntityAttributes`, one row per (entity, `Measure`) — so every source
writes the same shape, every answer reads it through one formatter
(`LoreAttribute.format`), and a ranking ("fastest light fighter") is an
indexed sort.

```
Manufacturers     id PK · name
Items             id PK · name · nameNorm · family · kind · type · subType · size · grade
                  · manufacturerId → Manufacturers · description · listed · baseVariant
Ships             id PK · name · nameNorm · manufacturerId → Manufacturers · role · career
                  · sizeClass · description · hardpointSummary
Commodities       id PK · name · nameNorm · kind (mineral|harvestable|remains|trade)
Locations         id PK · name · nameNorm · kind (free text) · parentId → Locations
EntityAttributes  (entityKind, entityId, measure) PK · numValue REAL? · textValue TEXT?
                  CHECK exactly one value · index (measure, entityKind, numValue)
ShipLoadouts      (shipId → Ships, itemId → Items, port) PK (answer-facing stock summary)
Ports             (ownerKind ship|item, ownerId → its owner, path) PK · parentPath? · name
                  · category? · minSize? · maxSize? · editable · stockItemId? → Items
PortTypes         (ownerKind, ownerId, path → Ports, type, subType ('' = any)) PK
Shops             id PK · name · locationId → Locations
ShopInventory     (shopId → Shops, itemId → Items|Commodities|Ships) PK
                  · priceBuy · priceSell · priceRent (ships)
MineableSites     (commodityId → Commodities, locationId → Locations, method) PK
                  · yieldPercent? (Strata's relative yield) · note
EntityImages      (entityKind, entityId → its entity) PK · url · thumbnailUrl? · width? · height?
                  · source (links only, see "Images")
Blueprints        id PK · name · nameNorm · outputItemId? → Items · outputType · grade?
                  · craftSeconds? · defaultAvailable
BlueprintIngredients (blueprintId → Blueprints, name) PK · kind · quantity? · quantityScu?
Missions          id PK · title · giver? · illegal
BlueprintDrops    (blueprintId → Blueprints, missionId → Missions, poolId) PK · dropChance
                  · poolSize
LoreChunks        id PK · kind · entityRef → its entity · title · body · sourceRef · license
                  · embedding (384 × float32 LE)
CorpusMeta        key PK · value
GameIds           (entityKind, entityId, idType uuid|className|slug) · value
                  (how outside data finds our rows: UEX by uuid)
```

`Measure` (`lib/game/domain/lore/measure.dart`) is the closed list of stats
with their units. A parser writes a measure only when the API reported a
number for it (`AttributeDraft.number`), never a placeholder zero. Adding a
stat = a new `Measure` value, the parser line that fills it, and the
`LoreAttribute` that prints it.

| Entity | Measures (unit) | Source field |
|---|---|---|
| any item | `mass` kg, `rarity` (text), `emissionIr`/`emissionEmIdle`/`emissionEmMax` | `mass`, `rarity`, `emission.ir/em_min/em_max` |
| gun | `dps`, `dpsSustained` (over a minute), `rateOfFire` rpm, `range` m, `alphaDamage`, `ammoCapacity` rounds (only when > 0; an energy gun has a capacitor) | `vehicle_weapon.*` (`damage.burst`, `damage.sustained_60s`, `damage.alpha_total`, else the first fire mode) |
| shield | `shieldHp` HP, `shieldRegen` HP/s | `shield.max_health`, `shield.regen_rate` |
| power plant / cooler | `powerOutput`, `coolingRate` (the game's segment counts, no unit) | `power_plant.power_segment_generation`, `cooler.coolant_segment_generation` |
| quantum drive | `quantumSpeed` m/s, `quantumSpool` s | `quantum_drive.standard_jump.drive_speed/spool_up_time` |
| missile | `missileDamage`, `lockTime` s, `lockRange` m, `missileSpeed` m/s, `range` m (flight), `missileTracking` (text: infrared / electromagnetic / cross-section) | `missile.*` |
| ship | `speedScm`/`speedMax`/`speedBoost` m/s, `shieldHp` HP, `shieldRegen` HP/s, `hullHp`/`armorHp` HP, `quantumSpeed` m/s, `quantumSpool` s, `quantumRange` m (printed in Gm), `quantumFuel`, `hydrogenFuel`, `emission*`, `crossSection*`, `cargoScu` SCU, `crewMin`/`crewMax`, `mass` kg (`mass_total`: as flown with its stock loadout), `length`/`width`/`height` m (`dimension`; a zero is none), `agilityPitch/Yaw/Roll` °/s, `insuranceClaim` min | vehicle detail |
| ship, stock totals | `dps` (pilot) with `dpsSustained`, `alphaDamage`, `powerSegments`, `powerUsedShields`/`Quantum`, `coolingSegments`, `coolingUsedShields`/`Quantum`, `emShields`/`emQuantum`, `irShields`/`irQuantum` | vehicle detail `weaponry`, `power`, `cooling`, `signature`: the API's own totals for the stock loadout, what the loadout simulator is checked against |
| personal weapon | `dps`, `rateOfFire`, `range`, `alphaDamage`, `ammoCapacity`; `spreadMin`/`spreadMax`/`spreadPerShot` °, `spreadRecovery` °/s (hip fire), `projectileSpeed` m/s, `falloffStart` m (only a shot that loses damage with distance) | `personal_weapon.*`, `.spread`, `.ammunition.speed`, `.ammunition.damage_drop_min_distance.total` (when `damage_drop_per_meter.total` > 0). The description's "Effective Range" is hand-written and often stale: not used |
| armor | `temperatureMin`/`temperatureMax` °C, `damageReduction`/`stunReduction` % (1 − the damage multiplier: physical, energy, thermal, distortion and biochemical are equal on all 2,393 armor rows checked 2026-09-28), `gforceResistance` % (the pieces add up: light, medium and heavy sets come to −25/−50/−100, a flight suit +90), `radiationCapacity` REM, `radiationScrub` REM/s, `carryCapacity` µSCU (armor and clothing) | `temperature_resistance`, `clothing.damage_resistance_map` (else `suit_armor.`), `gforce_resistance`, `radiation_resistance.*`, `inventory.scu` (the description's "Carrying Capacity" disagreed on 598 of 1,073 rows: hand-written, not used) |
| weapon attachment | `recoilMultiplier`, `spreadMinMultiplier`/`spreadMaxMultiplier`, `damageMultiplier`, `fireRateMultiplier`, `projectileSpeedMultiplier` (only when not 1), `zoom`/`zoomMax` x (optic), `ammoCapacity` (magazine) | `weapon_modifier.*`, `.aim.zoom_scale`/`second_zoom_scale`, `magazine.max_ammo_count` |
| ship part | `powerDraw`/`powerDrawMin`, `coolantDraw`/`coolantDrawMin` (segments), `powerGeneration`/`coolantGeneration`, `powerRanges` (text, "1:0.7 2:0.85 3:1": how it runs on fewer segments), `distortionMax`, `componentHealth` HP | `resource_network.usage`, `.generation`, first state's `power_ranges`, `distortion.max`, `durability.health` |
| power plant | `emPerSegment` | `emission.em_per_segment` |
| hull armor (a part, or the ship's own record) | `signalEm`, `signalIr`, `signalCrossSection` (multipliers) | `armor.signal_electromagnetic/infrared/cross_section` |
| ship, for the simulator | `weaponPool` (segments all guns share; -1 is none), `shieldsMax` (generators that can be on), `pilotTurrets` (text: the turret ports the pilot can slave) | vehicle detail `power_pools.WeaponGun/Shield.size`, `turrets[].is_pilot_slaveable` |
| mineral | `scannerSignal`, `miningInstability`, `miningResistance`, `rarity` (text) | the game files' extract |

**Units are never guessed.** The fuel capacities print bare because neither
the API nor the wiki's own ship pages state their unit (starcitizen.tools
shows the Hornet Mk II's "Hydrogen fuel 3.8", "Quantum fuel 0.9"); the
quantum range is meters, confirmed by the same page showing 98,749,177,090 as
"98.7 Gm".

**Found-at: hand, ROC, plants, remains.** A commodity detail's `locations[]`
says where it's got and how, by each resource's `group_name`
(`parseFoundAt`): `Harvestables` and `Plants` are harvested, `Remains` are
found (in caves and outposts), `FPS_Mineables` are mined by hand and
`GroundVehicle_Mineables` by ROC. `SpaceShip_Mineables` is left to Strata,
which has yields for it; a group the table doesn't know is named in the log
and skipped. `resolveFoundAt` places each one the way shop places are placed
(below: a known place by name, else a new one under its named parent or its
system; the API's "Pyro System" is the system Pyro) and adds a
`MineableSites` row, unless Strata already has that commodity at that place
by that method: Strata's row has a yield, and the wiki's
`relative_probability` is a spawn weight, never shown as one. On 2026-09-28:
268 entries (147 hand for Janalite, Aphorite, Hadanite and Dolivine; 54 ROC;
36 harvest; 31 remains), 139 new sites, 129 Strata already had. **Known gap:**
creature drops (Kopion Horn, Valakkar Fang) have no `locations[]` in any
source, so their answers say there's no location data.

**Shop locations.** A terminal's `starmap_location` reuses an already-ingested
location with the same normalized name (a system, a Strata site); otherwise it
becomes a new `starmap_<slug>` row (`kind: station` for man-made places) under
its named parent, else its star system. Price answers can then say where a
terminal is. The API names a Lagrange station's parent as its system
("HUR-L1 Green Glade Station" → Stanton); when the named parent is a system
and the name opens with a known L-point ("HUR-L1 "), that L-point is the
parent instead, so the station sits under Hurston like the rest of its
neighbourhood.

**Blueprints.** A blueprint names the item it makes by class name
(`output_class`); `joinBlueprintOutputs` points it at the ingested item with
that id (case-insensitive), so "Omnisky III Cannon" stays one entity (the
item) and its blueprint is reached through it (1,601 of 1,606 with every
item ingested). The rest stand alone: `UniverseDatabase.allEntityNames` gives
them a name of their own (`EntityKind.blueprint`, lowest priority). The
integrity check fails on a drop in an unknown mission, an ingredient of an
unknown blueprint, or a blueprint twice in one pool; a drop naming a blueprint
the blueprint list lacks is **dropped and counted**, like a stub loadout.
**Not ingested** (yet): dismantle returns, mission
locations (the API has none), which blueprints the pilot owns (Phase E).

**Images.** Every ship (vehicle detail), item (list page) and commodity (list
page) row carries `images: [{source, original_url, thumbnail_url, original_width,
original_height, …}]`; the first entry with an https `original_url` becomes one
`EntityImages` row (`ImageDraft` refuses anything but an absolute https link;
a row whose images had none is counted in the stage 1 log). **Only the links
are stored, never the pictures.** The Hangar shows them only when the pilot
keeps "Show pictures" on (the default since 1.60.0): each is fetched once, the
thumbnail when there is one, into `<app-support>/images/`
(`DiskImageCache`) and read from disk after that. The
pictures are hosted by starcitizen.tools and are Cloud Imperium game art:
credit `kImageAttribution` (`CorpusMeta` key `imageAttribution`) wherever one is
shown, and only as CIG's fan-content terms allow. Coverage sampled on
2026-09-26: ships 43/50, items 52/100, commodities 24/50; the audit prints the
real figures.

**Integrity check** (`corpus_integrity.dart`, run by stage 1 before writing;
the online half is checked together with the game half it was matched to):
every `→` above is verified. Policy: a stock-loadout row naming an item that
was never ingested (an unreleased/debug stub the item parser filters, such as
`QDRV_WETK_S04_Idris_TEMP`, or an unlisted part) is dropped and counted in the
log. **Ports**: every named port of a ship (vehicle detail, recursive) and of a
ship part that holds others (`kItemKindsWithPorts`: a gun mount's gun, a
rack's missiles) and of personal gear (`kPersonalKindsWithPorts`: what an
undersuit, core, legs or backpack carries, a weapon's optic, barrel,
underbarrel and magazine; about 15,000 more, corpus v10) is walked; one that is fixed, empty and has nothing kept
under it (lights, door panels: about 24,000) is dropped; a stock item that
was never ingested empties the port and is counted; a path the API lists
twice (the Javelin's dashboard displays) keeps its first row. **Any other**
dangling reference, the same measure twice for one entity, the same terminal
listing one entity twice, a listing whose id names no table (or more than
one), or a loop in the location tree throws and the build fails. A broken
corpus never ships.

**Versions.** Each file's schema version (`kSchemaVersion`,
`kGameSchemaVersion`, `kOnlineSchemaVersion`) is written into SQLite's
`user_version`; the app reads it from the file header before opening
anything (`corpusSchemaVersion`, `universe_db_locator.dart`). A placed corpus
of another schema is reported as outdated in the Lore config card, never
opened, and never migrated in place (the `MigrationStrategy` throws as a
guard). An online half in another format is left out and the game half still
answers ("I don't have shop data for … yet"). `kCorpusVersion` (in
`normalized-*.json` and `CorpusMeta`) is the ingest shape: stage 2 refuses rows
from another version, so
stage 1 always runs again after an ingest change.

## Refreshing the corpus

```powershell
powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1               # both halves, into build/corpus
powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1 -Install      # and use them in the app on this PC
powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1 -Part online  # today's prices only, no model needed
powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1 -SkipFetch    # build again from the last fetch
```

Runs in order and stops on the first failure. Everything goes into
**`build/corpus/`** (gitignored), never the app's data folder unless you pass
`-Install`:

| File | What |
|---|---|
| `normalized-game.json`, `normalized-online.json` | what stage 1 fetched |
| `online-seed.json` | what the game half's pages said that the online half needs: where each terminal is, the wiki's found-at places, picture links. The daily build reads it instead of asking ~1,500 pages again |
| `game-live.sqlite`, `online.sqlite` | the two halves |
| `game-live.json`, `online.json` | what each is (`CorpusBuildManifest`, `corpus_build.dart`): `buildId`, game version, extract commit and changelog (game half), rows per table, size and SHA-256, the embedding model's hash, texts embedded and kept |
| `*.previous.*` | the build before this one |
| `universe.sqlite`, `corpus.json` | both halves in one file (`combine_corpus.dart`), for A.V.A before 1.105; LIVE only |

**Order matters once:** the online half is matched to a built game half, so a
game version needs `-Part both`. After that `-Part online` runs on its own.

**Only changed text is embedded again.** The builder (`corpus_writer.dart`)
reuses the embedding of every text whose title and body are unchanged
(`embeddingKey`, a SHA-256 of the text), from the half's last file or the
single file in the same folder, provided it was made with the same model (a
hash of the model files, stored as `embeddingModel`). No text names a price, so
a price build embeds nothing and runs as plain Dart (`build_online_db.dart`);
it exits 3 when a text is new, and the script then runs the build with the
model. The articles carry over between online builds unless `-Texts` (or `-Part
both`) fetches them again. The build with the model (`build_universe_db.dart`)
is a Flutter entrypoint in **profile** mode, so it never overwrites your Release
`ava.exe`. `-ModelRoot` points it at a folder holding `embedding/` (default: the
app's data folder).

**Every build goes through the quality gate** (`tool/lore/check_corpus.dart`,
rules in `corpus_gate.dart`; `-SkipChecks` skips it for parser work). It
compares the build with the last one that passed (`build/corpus/last-good/`)
and stops (exit 1, nothing installed) when a source looks broken:

| Check | Stops when |
|---|---|
| Integrity | stage 1 already refuses a dangling reference |
| Question corpus against both halves together | game half: any case fails (`questions.txt`). Online half alone: a case fails that passes with the last good online half (`questions-before.txt`); what fails with both is named, not stopped on, since the code's questions can run ahead of the published game data. A number in an answer may be any number on real data (the fixture holds the exact ones); each that moved is named in the report |
| Shrink limits (`kShrinkLimits`) | ships, items, commodities or places drop more than 5%; blueprints or missions 10%; shop prices 15%; any table empty |
| Unreadable values (`kMaxUnreadable`) | over 1% of a field's values, and at least 5, came in a type the importer can't read. Fewer are named in the report, nothing more |
| Fields gone (`kMaxFieldLoss`, game half) | a tenth fewer of a kind's rows have a field than in the last good build, both as a count and as a share: new rows of a sort that never has it take nothing away ("shield.size: 0 of 70 have it, was 67 of 67") |
| Loadout simulator (`sim_check.dart --json`, `sim.json`) | a stat matches a share of ships more than 2 points smaller |
| Ids (game half) | an id now has another game uuid *and* another name: the pilot's profile keeps these ids |
| Prices (online half) | one at or below zero; under 80% of UEX's item rows matched; more than 5% of prices moved over 10x |
| Audit (`audit.txt`) | never: coverage and names, for reading |

Growth never stops a build. When a patch really did remove that much, rerun
with `-AcceptShrink items` (comma-separated tables; `game_ids` for the id
check; a field by the name the report gives it, `shield.size`): the report
records it.

**One bad value never stops a build** (`field_log.dart`). The sources change
without notice: the wiki turns grades 1 to 4 into A to D, 5.0.0 brought one ship
armor of grade 5, and that bare number stopped every build for three days. So
every optional field is read through `RowFields`, which leaves out a value of
the wrong type, keeps the row, and counts and names it; the counts travel to the
gate in `normalized-*.json` (`fields`). Never read one with a cast (`as String?`)
or a silent `is` check: the first stops the build, the second loses data without
a word. Ids are the exception (`_id`): the pilot's saved hangar holds them, so a
row with a missing or wrong one stops the build. `field_log_test.dart` puts a
wrong type in every field of a real row of each kind.

**Blanks the game fills in later** ("[Location]", "[TargetName|Last]") are said in
words in a mission's title ("Guard a location From Rivals"; a title that is only a
blank is "Untitled contract"). One that stands for the giver ("~mission(Contractor|…)")
is no giver, and counted.

**A mineral's scanner number is the one most of its rocks show** (the lowest of a
tie), never an average: 5.0.0 adds a surface rock ("_v5") of half the signal to 14
minerals, and an average is a number no scanner shows. Each other number is in the
build's log.

**A list that comes back short is read again** (`_fetchAllPages`). The wiki
leaves rows of one name untied, so across two pages one can come twice while
another never comes, and it answers 200 to a `sort` it doesn't know (only
items' `class_name` is known to work). The rows are counted against the total
it states, and a short list is read again in pages of 170, then 130; each row
is kept once. What still never came is in the report ("list.locations: 1 of
2046 values unreadable (1 never came)") and stops the build past the same 1%.

`report.md` says passed or stopped and why, the game version against the
last good one, the rows per table with the change, and the simulator's
matches. A passing build becomes the last good one.

**In CI**, three workflows, none of which needs anyone
(`docs/corpus-auto-update-plan.md` §6.5):

| Workflow | When | What |
|---|---|---|
| `corpus-watch.yml` | daily, Linux | `plan_builds.dart`: compares the wiki's game versions and the extract's commits with what is published, says why in the run's summary, and starts the two below |
| `corpus-game.yml` | a new version, or a correction to a built one | one channel's game half, on Windows. Published as `game-<channel>-<version>-<date>` with its seed, ids and simulator results. After a LIVE one, `corpus-online.yml` follows |
| `corpus-online.yml` | daily on Linux; about monthly on Windows, with the articles | the online half, matched to the newest LIVE game half. Published as `online-<date>`, unless nothing changed |

- **The off switch**: the schedule only runs while the repository variable
  `CORPUS_AUTO` is `true`. Running any of them by hand always works.
- **A build the gate stops** opens an issue with the report. While that issue
  is open, the same version at the same commit isn't built again. Close it once
  the cause is fixed, or run `corpus-game.yml` by hand. Any other failure opens
  an issue too, and the next day tries again; what was fetched is reused.
- **An older game version than the published one is refused**
  (`refuseOlderGame`): the newest build is what everybody gets. A version typed
  in stops before the wiki is asked for anything; what was built is checked
  again before publishing. `allow_older` goes back on purpose; the next daily
  run builds the newest version again, so turn `CORPUS_AUTO` off as well.
- **A commit under 12 hours old waits**, so the API has time to catch up.
- **A correction waits until the published build is a week old**
  (`kCorrectionInterval`); a new version doesn't.
- **Builds use the newest released app's code**, so released apps can read the
  result; the default branch until 1.102.0 or later is released.
- The last ten releases of each part and channel are kept, plus the newest of
  the format before.
- `fetch_published.dart` gets what a build starts from, `publish_corpus.dart`
  publishes, `assemble_site_data.dart` writes the site's `data/`. All three use
  `gh`.

**Ships in the installer.** `tool/release.sh windows` copies
`build/corpus/game-live.sqlite` and `online.sqlite` next to `ava.exe` before
zipping/packaging; with no build there it only warns, and the app downloads
its data on the first start. The app reads the two where they are
(`locateUniverse`) until it has fetched newer ones, and again when an app
update changes the format before the site's matching build has arrived.

**Request budget** (counted 2026-12-18, SC 4.10.3-LIVE): the game half is
**about 620 requests, ~6 minutes** at the client's pace (1,881 before the drop
chances and quality curves moved to the extract): one at a time, at most
two a second (`StarCitizenWikiClient.pacing`). Ship details (311), item pages
(64) and commodity details (206: where each terminal is) are the bulk of it. A busy answer (429/503) is retried three times (2 s, 4 s, 8 s) before the
build fails; each one is logged. The online half is 8 requests, plus the
articles' pages when they are fetched. `-Cache <dir>` keeps the game half's
answers per game version and extract commit, so building the same version again
asks only for what is missing, and a corrected version is asked for again. CI
keeps that folder too.

**Last real run's numbers** (2026-09-25, corpus v3 / schema v5): 299 ships /
6189 loadout rows (44 stub rows dropped by the integrity check, naming 9
never-ingested items), 947 items, 206 commodities; **5798 terminal listings**
across 243 shops, every one placed (2590 for items, 632 for ships — sold or
rented — and 2576 for commodities); 281 locations (90 systems, 86 Strata
sites, 105 terminal places); 355 mine sites for 36 Strata ores; **11423
`EntityAttributes` rows**; 1479 usable galactapedia entries → **3021
chunks**. Audit: items with a listing 403/947, ships 173/299; every ore with
an "(Ore)"/"(Raw)" form has mining data. These will drift every patch; don't
treat them as current without re-running the builder.

## Auditing the corpus

```bash
dart run tool/lore/audit_corpus.dart [build folder]
```

The standing answer to "A.V.A said it doesn't know, is the data really
missing?". Pure Dart, reads the stage-1 output, builds the real
`EntityIndex`, never fails. Run it after every refresh and compare with the
last run. It prints five sections:

- **Coverage**: per stat and entity kind, how many entities an answer would
  have a value for, decided by `LoreAttribute.format` (the call answers make).
  A stat at `-` for a kind that should have it is a parser gap; a low count
  can be the source's truth (item `rarity` is on 26 size-0 components only —
  the API has no rarity for weapons, so "rarity of the Panther Repeater" is
  answered "I don't have" on purpose).
- **Resolution**: every entity's spoken forms (full name, code-free name like
  "hornet ghost mk ii", series word like "hornet") run through the index. A
  **miss** is a name a pilot can't ask about. **By design** are: a word that
  is another entity's real name ("gladius" is the base Gladius, not the
  series; "centurion" is an item and a ship, the item wins), a full-name tie
  (two ids, one name), and stat vocabulary ("hull" is never a name). The
  remaining real misses are names whose only distinguishing part is the code
  ("M3A Cannon" said as "cannon").
- **Aliases**: groups built (a name several entities of one kind answer to:
  "hornet" ×16, "gimbal mount" ×47 — asked about, they get a range across the
  group, or "which size?" for items), aliases dropped because entities of
  different kinds share them, full-name ties. A tie resolves to the variant
  the corpus knows most about (listings + ships carrying it + stats), then
  the shortest id: the real Cutlass Black, not its Best In Show edition that
  no terminal sells or rents (found by the real-corpus run).
- **Listings**: items, ships and commodities with a shop listing; ores with
  mining stats but no mine site, and ores with no mining data at all.
- **Location tree**: per location kind, how many hang directly under a star
  system (a moon or station there can only ever be "somewhere in Stanton" to
  a "closest spots" answer), the moons/stations/cities that should nest under
  a body but don't, and places with sites or terminals whose own name doesn't
  resolve to them (the pilot can't say "I'm at X"). Two stations sharing a
  name ("Stanton Gateway" in Nyx and in Pyro) are a tie by design.

What the first audit found (2026-09-25, all fixed): names over four words
never matched (the index tried windows of at most four); the trailing-pair
alias shared by several entities ("missile rack" ×102, "mk ii" ×7) resolved to
an arbitrary one; no ship series resolved ("hornet"); stat words fuzzy-matched
names ("range" → the Ranger); items had no shop listing at all; Quantainium
had no mine site (Strata's spelling).

## When something looks wrong after a refresh

- A ship's loadout looks empty or missing a gun → check `fetchVehicleDetail`
  is still being called per ship (not just the list endpoint) and that the
  API still nests the gun as a sibling `ports` field on the mount's own port
  entry, not inside `equipped_item` — that structural detail is exactly what
  broke the first version of this parser (`_collectLoadout` in
  `star_citizen_wiki_source.dart` has the full explanation inline).
- Something shows no price → `report.md` lists the UEX names that matched
  nothing; its uuid or its exact name must be one of ours (`GameIds`).
- An ore has no mine site, or a name can't be asked about → run the audit
  (above); its Listings and Resolution sections name each one. An ore Strata
  spells its own way joins through the wiki id (`commodityJoinKeys`); stage 1
  names every Strata ore/location it still couldn't join.
- A new API item type (named in the stage 1 log as "types with no kind") → add it to `kItemKindOfApiType`
  (`corpus_manifest.dart`) with the new `filter[type]` value(s); the API's
  `GET /api/items/filters` endpoint lists every valid `type`/`sub_type` with
  live counts if the exact string is unclear.
- Stage 1 fails with `Corpus integrity: N dangling or duplicate reference(s)`
  → the message lists each one (`table.column: from -> to`). A source changed
  shape or ids: fix the parser or the join, never loosen the check. Found on
  the first real run: Strata lists an ore once per mining method under the
  same display name (`CARINITE`, `CARINITE_vehicle`), which wrote the same
  measure twice — `strataCommodityAttributes` now keeps the first and logs
  any entry that disagrees.
- Stage 2 fails with `normalized.json is corpus vN` → it was written by an
  older stage 1; re-run `fetch_sources.dart` (an ingest-shape change bumps
  `kCorpusVersion`).
- The Lore card says the corpus "is from a different A.V.A version" → the
  installed game half has another schema than this build reads (checked
  from the file header, never opened). "Check now" fetches a matching one;
  after a local build, re-run the refresh.
