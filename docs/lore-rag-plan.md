# A.V.A: Universe lore RAG (ask A.V.A about ships, items, where to find things)

> **Built.** This began as the design, written before the work, and is kept
> for its reasoning. Parts have changed since: where it differs from the code
> or `CLAUDE.md` ("Lore"), those are right. English replies use no LLM, and
> the corpus workflow is in `docs/lore-corpus-sources.md`.

## Context

The roadmap's last big item: let the pilot ask A.V.A questions about the
universe ("how do I get the Panther repeater?", "where do I mine quantainium?",
"which Drake ship has two seats and cargo?") and get a short, grounded,
conversational answer, with A.V.A asking a clarifying question when the data
is ambiguous and teaching when the pilot doesn't know the answer to that
question. Priorities, in order: accuracy, speed, non-robotic phrasing,
configurable reply language. TTS for lore replies is deferred to the end.

State of the repo when this was written: `LoreChunk`/`LoreStore` (ObjectBox HNSW) and
`UniverseDatabase` (Drift, one 5-column table) are compile-only scaffolds with
zero callers; no ingest, no retrieval, no generation backend (`IntentEngine.llama`
is an enum value and a stale manifest entry); the README's "Erkul-derived data"
has no export or license. `all-MiniLM-L6-v2` (384-d, English) is loaded and
working for intent classification.

Decisions confirmed with the user:

| Question | Decision |
|---|---|
| Data sources | `StarCitizenWiki/scunpacked-data` JSON (same game files Erkul uses) + `starcitizen.tools` prose (CC BY-SA 4.0). Built at dev time. Offline at runtime. |
| Generation | `llama-server` (llama.cpp), lazy subprocess, spawned only when lore is on and needed, killed on exit. Same pattern as `WhisperServerManager`. |
| Model | `Qwen3-1.7B-Q4_K_M.gguf` (Apache-2.0, multilingual, ~1.1 GB), thinking off. |
| Storage | One Drift/SQLite DB: structured tables + chunk embeddings as blobs, brute-force cosine in Dart. ObjectBox removed entirely. |

Decisions taken in this plan (one line each):

- **Corpus is a placed dependency, not a git asset.** The builder writes
  `<app-support>/universe/universe.sqlite`; the app opens it from there, like
  whisper/sherpa/embedding models. No Git LFS, no 50 MB binary in the repo, no
  CC BY-SA text inside an MIT repo. A GitHub release asset comes with the
  auto-installer (deferred).
- **Retrieval stays English.** STT is English-only, so queries are English;
  `all-MiniLM-L6-v2` stays. Reply language is an LLM output instruction only.
- **The data decides, the LLM phrases.** Ask/answer/teach is a deterministic
  state machine over typed retrieval results; the LLM never decides what is
  true. Template fallback keeps the feature working with no LLM installed.
- **`IntentEngine.llama` is removed.** `IntentEngine {keyword, embedding}`;
  llama.cpp becomes a lore-only dependency. No dead branches.
- **Clarification triggers on families, not names.** In SC most components have
  a unique name per size (K&W: Bulldog S1, Badger S2, Panther S3, Rhino S4), so
  "Panther repeater" is one candidate and is answered directly; "K&W repeater"
  or "laser repeater" is a family and triggers "which size?".
- **Corpus builder runs as an alternate Flutter entrypoint**
  (`flutter run -t tool/lore/build_universe_db.dart`) because the embedder is a
  Flutter plugin. Network and normalize stage is pure Dart and unit-testable.
- **Router precedence**: pending session, then question-shaped (lore on), then
  command, then entity-hit fallback, then ignored. Questions never become
  keystrokes, imperatives never become chat.
- **`lore.enabled` defaults on.** No injection, no network, lazy resource load.

> **Data sources superseded**: the `scunpacked-data` + `starcitizen.tools`-scraping
> row above was replaced during increment 2 by `api.star-citizen.wiki` (structured
> specs, prose and real terminal prices, one documented API). See
> `docs/lore-corpus-sources.md` for what's actually pulled, the gotchas found
> building it, and how to refresh the corpus after a game patch — that file is the
> maintenance doc; this one stays the historical design record.

Verified externally: llama.cpp latest release `b10809` (assets
`llama-b10809-bin-win-{cpu,vulkan,cuda-12.4}-x64.zip`; macOS is now `.tar.gz`,
the current manifest wrongly assumes `.zip`); `unsloth/Qwen3-1.7B-GGUF` file
`Qwen3-1.7B-Q4_K_M.gguf` = 1,107,409,472 bytes, sha256
`b139949c5bd74937ad8ed8c8cf3d9ffb1e99c866c823204dc42c0d91fa181897`;
scunpacked-data master `f45ee0159780acc67578ac0b006a6d37aade6884`
(2026-09-09, 4.10.0-LIVE). **scunpacked has no shop inventory or price data**
(`trade_locations.json` is facility produce/consume tags); "where to buy" comes
from the wiki behind a probe, and stock loadouts always give a truthful
"ships stock on the Gladius" answer.

---

## 1. Storage reset (increment 1) — done

**ObjectBox removed**: `lib/game/data/lore/lore_chunk.dart`, `lore_store.dart`,
`lib/objectbox.g.dart`, `lib/objectbox-model.json` deleted; `objectbox`,
`objectbox_flutter_libs`, `objectbox_generator` dropped from `pubspec.yaml`;
the `CMAKE_SUPPRESS_DEVELOPER_WARNINGS` block in `windows/CMakeLists.txt`
removed (it existed only for objectbox); objectbox lines dropped from
`.gitignore` (along with the already-stale `assets/{bin,voices,models,database}`
entries left over from the asset-dir cleanup below); `flutter pub get`
regenerated the plugin registrants (committed). `CLAUDE.md` codegen line drops
"objectbox"; README tech-stack row and lore-RAG status bullet updated.
Removing ObjectBox also freed `drift`/`drift_dev`/`build_runner`/`freezed` to
upgrade to latest — they'd been capped by `objectbox_generator`'s
`analyzer <11` ceiling, incompatible with those packages' `analyzer >=13`
requirement.

Already done ahead of this increment, in a repo-wide dead-code pass:
`assets/game/data/sc_ship_matrix.json` and its test deleted (superseded by
scunpacked; `sc_ships.json` stays, it is the call-word lexicon); the empty
`assets/database/`, `assets/models/`, `assets/bin/`, `assets/voices/` dirs and
the first two's `pubspec.yaml` entries removed (models/whisper/sherpa/embedding
all load from `<app-support>/...` at runtime, never from bundled assets, so
these were leftover from an earlier design).

**Drift schema v2** shipped in `lib/game/data/db/database.dart` (replaced
`ShipItems`, zero consumers) exactly as specified below, with two deviations
increment 3 should know about:

- The `CorpusMeta` table is named `CorpusMetaTable` in code
  (`@DataClassName('CorpusMetaEntry')`), not `CorpusMeta` — Drift derives the
  database's generated table-accessor field from the class name, which
  collided with the `UniverseDatabase.corpusMeta()` method name below. The SQL
  table name and the method's public signature are unaffected.
- The old `universeDbProvider` (dead scaffold, zero watchers, `Provider<UniverseDatabase>`
  opened via `drift_flutter`'s `driftDatabase()`) was deleted from
  `app_providers.dart` rather than migrated — `UniverseDatabase` now takes no
  default executor (below), so there is nothing sensible for that provider to
  construct. The real one is still increment 3/8's job, exactly as already
  specified in §8: `lore_providers.dart`'s `universeDbProvider` as
  `FutureProvider<UniverseDatabase?>`, opening `NativeDatabase(File(universeDbPath(...)))`
  via the locator below (null when `isInstalled` is false).

`*Norm` columns use `normalizeName()`, extracted from `ShipLexicon`'s
normalizer into `lib/core/text/normalize.dart` (both reuse it now). Round-trip
test: `test/game/data/db/universe_database_test.dart`.

> **Superseded (schema v4):** stats moved out of the `specsJson`/`dps`/`crew*`/`cargoScu`
> columns below into one typed `EntityAttributes` table, shops now resolve to real
> `Locations`, and every reference is checked at build time. The current model is in
> `docs/lore-corpus-sources.md` ("Data model"); the block below is the original v1 design.

```dart
Manufacturers(id PK, name)
Items(id PK /*className*/, name, nameNorm, family /*'KLWE:WeaponGun:LaserRepeater'*/,
      kind /*ItemKind.name*/, type, subType?, size?, grade?, manufacturerId?,
      dps?, description, specsJson)                     idx: nameNorm, family
Ships(id PK, name, nameNorm, manufacturerId?, role, career?, sizeClass?,
      crewMin?, crewMax?, cargoScu?, description, hardpointSummary, specsJson)   idx: nameNorm
ShipLoadouts(shipId, itemId, port)  PK(shipId,itemId,port)   // stock loadout
Locations(id PK, name, nameNorm, kind /*system|planet|moon|station|city|outpost|lagrange*/, parentId?)  idx: nameNorm
Shops(id PK, name, locationId?)
ShopInventory(shopId, itemId, price?)  PK(shopId,itemId)   idx: itemId
Commodities(id PK, name, nameNorm, kind /*mineral|gas|harvestable|trade*/, specsJson)  idx: nameNorm
MineableSites(commodityId, locationId, note)  PK(commodityId,locationId)
LoreChunks(id autoinc, kind /*item|ship|location|commodity|prose*/, entityRef?,
           title, body, sourceRef, license /*game-data|CC-BY-SA-4.0*/, embedding BLOB /*384 f32 LE*/)  idx: entityRef
CorpusMeta(key PK, value)   // corpusVersion, gameVersion, scunpackedCommit, wikiSnapshotDate, builtAt, embeddingModel, byteOrder, licenseNotice, shopsSource
```

`ItemKind` enum: `weaponGun, missile, missileRack, shield, powerPlant, cooler,
quantumDrive, fpsWeapon, armor, utility, other`.

`UniverseDatabase(QueryExecutor executor)` (no default executor; app, tool and
tests each pick one). Typed API, no raw SQL leaking out:

```dart
Future<Map<String,String>> corpusMeta();
Future<List<EntityName>> allEntityNames();          // (id,name,nameNorm,kind,family) for items+ships+commodities+locations
Future<List<Item>> itemsByIds(Iterable<String>);   Future<List<Item>> itemsInFamily(String);
Future<List<Ship>> shipsByIds(Iterable<String>);
Future<List<Location>> allLocations();              // chain walked in memory (~500 rows)
Future<List<ShopListingRow>> listingsForItems(Iterable<String>);   // shops join locations
Future<List<ShipLoadoutRow>> shipsCarrying(Iterable<String>);      Future<List<ShipLoadoutRow>> loadoutOf(String shipId);
Future<List<MineableSiteRow>> sitesFor(String commodityId);
Stream<ChunkVectorRow> streamChunkVectors();        // id, kind, entityRef, embedding
Future<List<LoreChunk>> chunksByIds(Iterable<int>);
```

`lib/game/data/db/universe_db_locator.dart`: `String universeDbPath(appSupport)`
equals `<app-support>/universe/universe.sqlite`; `bool isInstalled(appSupport)`.
Missing DB is not an error at boot; lore reports "corpus not installed".

---

## 2. Corpus builder (increment 2)

```
tool/lore/fetch_sources.dart       stage 1, pure Dart:  dart run tool/lore/fetch_sources.dart [--refresh]
tool/lore/build_universe_db.dart   stage 2, Flutter:    flutter run -d windows --release -t tool/lore/build_universe_db.dart
tool/lore/cache/, tool/lore/out/   gitignored
lib/game/data/lore/ingest/         pure Dart, shared by both stages and tests
  corpus_manifest.dart    kScunpackedCommit, kGameVersion='4.10.0', kCorpusVersion=1
  scunpacked_source.dart  urls(commit); parseShip(Map), parseItem(Map), parseCommodity, parseMiningLocations, parseStarmap
  wiki_source.dart        WikiClient(userAgent, 1 req/s, diskCache): probeBackend(), extracts(titles), soldAt(itemName)
  chunk_builder.dart      buildChunks(rows) -> List<ChunkDraft{kind, entityRef, title, body, sourceRef, license}>
```

Stage 1: fetch `ships.json`, `manufacturers.json`, `starmap.json`,
`resources/commodities.json`, `resources/locations.json`, per-entity
`ships/<id>.json` and `items/<className>.json` (stream-parse the >10 MB
`ship-items.json`/`fps-items.json` arrays when the index is incomplete). Keep
only `ItemKind` we answer about; skip cosmetics/props. Wiki:
`action=query&meta=siteinfo` probe records SMW/Cargo/TextExtracts;
`prop=extracts&exintro=1&explaintext=1&redirects=1` in batches of 20 for every
ship, item, location; sold-at via SMW/Cargo if the probe finds it, else zero
shop rows and `corpusMeta.shopsSource='none'`. User-Agent
`AVA-corpus-builder/1.0 (+https://github.com/artth02/ava)`; every response
cached by sha1(url). Output `tool/lore/out/normalized.jsonl` (`{table,row}` per
line plus chunk drafts).

Chunk text shape (one per entity, 80 to 160 words, fact card then prose):

```
CF-337 Panther Repeater. Ship weapon (laser repeater), size 3, grade 1, by Klaus & Werner.
DPS 545.6, 750 rpm. Stock on: Aegis Gladius (wing mounts). Sold at: (no vendor data).
<wiki intro paragraph if any>
```

Stage 2 (Flutter `main()`): one progress screen; load
`OnnxTextEmbedder.load(appSupport)` (fail loud if missing); write
`UniverseDatabase(NativeDatabase(File(universeDbPath)))` in one transaction,
`embedBatch` in slices of 64, store `Float32List.buffer.asUint8List()`; write
`CorpusMeta`; `VACUUM`; print stats; `exit(0)`. Guard: refuse if
`TextEmbedder.dimensions != 384`.

Tests (fixtures in `test/fixtures/lore/`): `parseShip` (trimmed
`aegs_gladius.json`), `parseItem` (`klwe_laserrepeater_s3.json`), `buildChunks`
golden for one item and one ship.

---

## 3. Retrieval (increment 3)

Domain, `lib/game/domain/lore/`:

```dart
enum EntityKind { item, ship, commodity, location }
enum Facet { size, grade, variant, ship }
enum QuestionKind { howToGet, describe, stats, loadout, identifyShip, whereToMine, unknown }

class EntityRef { EntityKind kind; String id; String name; }
class EntityHit { EntityRef ref; String? family; double score; String matchedText; }   // family-only hits have ref.id == family
class QuestionFrame { String rawText; QuestionKind kind; List<EntityHit> entityHits; Map<Facet,String> slots;
                      Set<Facet> unknownFacets; List<String> descriptors; String? addressedShipId; }
class LoreCandidate { EntityRef ref; Map<String,String> facts /*ordered*/; Map<Facet,String?> facetValues; }
class LorePassage { int chunkId; String title; String body; String sourceRef; String license; double score; }
class ShopListing { String shopName; List<String> locationChain; double? price; }
class MineSite { List<String> locationChain; String note; }
class LoreContext { QuestionFrame frame; List<LoreCandidate> candidates; List<Facet> missingFacets;
                    List<LorePassage> passages; List<ShopListing> listings; List<MineSite> mineSites;
                    List<String> stockOnShips; bool get isEmpty; }

abstract interface class LoreRepository {
  Future<void> warmUp();                                        // entity index + vector matrix, idempotent
  Future<Map<String,String>> corpusMeta();
  List<EntityHit> resolveEntities(String text, {int limit = 5}); // sync, in-memory
  Future<LoreContext> retrieve(QuestionFrame frame);
}
```

`QuestionParser` (domain, pure): `parse(text, {String? addressedCall})`.
`isQuestionShaped(text)`: after fillers, starts with
`what|what's|which|where|when|why|how|who|is there|are there|does|do|can i|tell me|describe|explain|show me|info on`
or ends with `?`. Slots: size `\b(size|s)\s*-?\s*([1-9]|one..nine)\b`, grade
`\bgrade\s*([a-d])\b`; unknown markers `don't know|not sure|no idea|whatever|any|doesn't matter`;
cancel `never mind|cancel|forget it|stop`. When the call word was a ship name
("Gladius, what's your cargo?"), `addressedShipId` seeds the subject.

Data, `lib/game/data/lore/`:

- `entity_index.dart`: exact substring over 1 to 4 word windows of the
  normalized utterance, then `levenshtein` (budget 1 for len<=6, else 2) and
  `phoneticKey` equality (the `ShipLexicon.isCall` recipe, reuse
  `lib/core/text/{edit_distance,phonetic}.dart`); stopwords stripped; longest
  match wins, ties item > ship > commodity > location; score 1.0/0.8/0.7.
  Family aliases (`laser repeater`, `klaus and werner repeater`, `k and w`)
  come from a generated alias table (manufacturer name/code plus subtype words).
- `chunk_vectors.dart`: `ChunkVectors.load(stream)` returns a `Float32List
  matrix` (n x 384), ids, entityRefs; `topK(query, {k=5, floor=0.35, boostRefs,
  boost=0.15})`.
- `drift_lore_repository.dart`: `retrieve()`: (1) candidates: top hit, item
  goes through `itemsInFamily`, ship through `shipsByIds`; apply `slots` as
  filters; compute `facetValues` and `missingFacets` (a facet is missing when
  candidates differ on it and it is not in `slots`; priority size, grade,
  variant, ship); (2) passages: embed `rawText`, `topK` boosted by candidate
  refs, `chunksByIds` (skipped when embedder is null); (3) joins by
  `QuestionKind`: `howToGet` uses listings and `shipsCarrying`; `loadout` uses
  `loadoutOf`; `whereToMine` uses `sitesFor`; `identifyShip` uses passages
  only, kind ship, descriptors joined as the query.

Budget: resolve under 5 ms, embed about 10 ms, topK about 10 ms (15k x 384),
SQL under 5 ms.

---

## 4. Dialogue state machine (increment 3)

`lib/game/domain/lore/lore_session.dart`:

```dart
sealed class LoreSessionState { Idle | AwaitingSlot(frame, context, facet, options, askedAt, attempts) | Answered(frame, context, at) }
sealed class LoreDecision { Answer(ctx) | Ask(facet, options, ctx) | Teach(facet, ctx) | NotFound(frame) }
sealed class SessionStep { SlotFilled(frame) | FacetUnknown(frame) | NewQuestion(text) | Cancelled | Unparsed(attempts) }

class LoreSession {
  LoreSession({DateTime Function() now = DateTime.now, timeout = 90 s, maxAsks = 2, historyLength = 6});
  LoreSessionState get state;  bool get isPending;  List<LoreTurn> get history;
  LoreDecision decide(QuestionFrame frame, LoreContext ctx);      // pure, table below
  SessionStep accept(String utterance, QuestionParser parser);    // only while isPending
  void commit(LoreDecision d, LoreReply r);  void cancel();  void reset();
}
```

`decide` table:

| Condition | Decision |
|---|---|
| `ctx.isEmpty` | `NotFound` |
| candidates <= 1 | `Answer` |
| candidates > 1, `missingFacets` empty | `Answer` (list variants briefly) |
| candidates > 1, first missing facet `f` in `frame.unknownFacets` | `Teach(f)` |
| candidates > 1, `f` missing, asks for this question < `maxAsks` | `Ask(f, distinct values)` |
| asks exhausted | `Answer` across variants |

`accept` while pending: cancel words go to `Cancelled`; unknown markers go to
`FacetUnknown`; a slot regex for the pending facet, or an entity hit matching
a candidate/ship, or a bare option ("three", "S3", "the Gladius") goes to
`SlotFilled`; `isQuestionShaped` goes to `NewQuestion`; otherwise
`Unparsed(n+1)`, and at 2 the caller answers across variants. The `Answered`
state lets a follow-up ("and where do I buy it?") reuse the subject. Expired
sessions (over 90 s) drop to Idle.

`kFacetExplainers` (English, domain const) for `Teach`: size ("weapon size
must match the hardpoint size; check the ship's loadout in the mobiGlas
Vehicle Loadout Manager"), grade, ship.

---

## 5. Router (increment 3)

`lib/game/domain/utterance_outcome.dart`:

```dart
sealed class UtteranceOutcome { CommandRan(CommandResult) | LoreReplied(LoreReply) | Ignored(IgnoreReason) }
enum IgnoreReason { noCallWord, noCommandsEnabled, duplicateLore, loreDisabled, empty }
```

Pure `routeUtterance({sessionPending, loreEnabled, questionShaped, commandsEnabled}) -> Route`
in `lib/game/domain/lore/utterance_router.dart`:

| sessionPending | loreEnabled | questionShaped | commandsEnabled | Route |
|---|---|---|---|---|
| yes | * | * | * | session |
| no | yes | yes | * | lore |
| no | * | no | yes | command; if outcome is `parseFailed`/`lowConfidence` and lore on and `resolveEntities` hits, then lore |
| no | yes | no | no | entity hit means lore, else `Ignored(noCommandsEnabled)` |
| no | no | * | no | `Ignored(noCommandsEnabled)` |

`CommandRunner` (`app_providers.dart`) becomes
`AsyncNotifier<UtteranceOutcome?>`. `run(String) -> Future<bool>` keeps its
"keystroke injected" contract (VoicePipeline depends on it). New
`runLore(String) -> Future<LoreReply?>` for the Lore tab (bypasses the
call-word gate; typed questions there are unambiguous). The
`enabledCommandsProvider.isEmpty` early return moves inside the command
branch. Command dedupe unchanged; lore dedupe is identical normalized text
within 1.5 s. `ExecuteVoiceCommand` untouched. Both `run` and `runLore` end in
`_routeLore(text)`, which appends user and A.V.A turns to
`loreTranscriptProvider` so voice questions show in the Lore tab.

`AskLore` use case (`lib/game/domain/usecases/ask_lore.dart`):
`ask(text, {languageTag, addressedCall})` parses, retrieves, decides,
synthesizes, then commits; `continueSession(text, {languageTag})` accepts and
either re-retrieves plus decides (`SlotFilled`), teaches (`FacetUnknown`),
asks again (`NewQuestion`), or ends (`Cancelled`, `Unparsed`).

---

## 6. Generation (increment 4)

> **Superseded (1.40.0):** the LLM no longer writes answers from a FACTS block.
> `TemplateLoreSynthesizer` builds a correct, concise draft and `LlmLorePolisher`
> only rewords it (plain text, guarded: numbers, names, length, no echoed
> question); `LlmLoreSynthesizer` and its JSON-schema/`usedFacts` groundedness
> check are gone (a JSON-schema grammar makes llama-server reject Qwen3 requests
> with thinking disabled). See the CLAUDE.md Lore section. The design below is
> the original increment-4 plan.

`lib/core/llm/` (generic, no game concepts):

```dart
// llama_paths.dart (mirrors whisper_model.dart)
Future<String?> resolveLlamaBinary();               // <app-support>/bin/llama/llama-server(.exe) -> next to exe -> PATH
Future<String?> resolveLlamaModel(String fileName); // <app-support>/models/<file>
int llamaThreads();                                 // (cores/2).clamp(2,12), leave room for whisper + game
const kLlamaLoreModel = 'Qwen3-1.7B-Q4_K_M.gguf';

// llama_server_manager.dart (mirrors whisper_server_manager.dart)
enum LlamaServerStatus { stopped, starting, ready, unavailable }
class LlamaServerManager {
  LlamaServerManager({required modelFileName, port = 8178, contextSize = 2048, gpuLayers = 99, threads?, log, startupTimeout = 45 s, ProcessStarter? starter, HealthProbe? probe});
  status; isReady; chatCompletionsUri; healthUri;
  Future<LlamaServerStatus> ensureRunning();   // idempotent, coalesces concurrent callers, never throws
  Future<void> dispose();                       // sigkill what we spawned; hooked into main.dart _killEngines (existing TODO)
}
// args: -m <model> --host 127.0.0.1 --port 8178 -c 2048 -t <n> -ngl 99 --jinja --reasoning-format none --reasoning-budget 0 -np 1 --no-webui
// health: GET /health == 200 (503 while loading). -ngl is harmless on the CPU build.

// chat_completion_client.dart
class ChatMessage { role; content; }
class JsonSchemaFormat { name; Map schema; }
class ChatCompletionRequest { messages; temperature=0.7; topP=0.9; maxTokens=120; stop; responseFormat?; cachePrompt=true; chatTemplateKwargs={'enable_thinking': false}; seed? }
sealed class ChatCompletionResult { Success(content, promptTokens, completionTokens, elapsed) | Failure(ChatCompletionError, detail) }
enum ChatCompletionError { notReady, transport, timeout, httpStatus, malformed }
abstract interface class Llm { Future<ChatCompletionResult> complete(ChatCompletionRequest); }
class ChatCompletionClient implements Llm { ({required Uri endpoint, http.Client? client, timeout = 25 s}) }
class FakeLlm implements Llm { ({queue}); requests; }
```

Request body is the OpenAI shape plus llama.cpp extras (`cache_prompt`,
`chat_template_kwargs`, `response_format: {type: json_schema, json_schema:
{name, strict: true, schema}}`). Parse `choices[0].message.content`, strip a
leading empty `<think></think>` defensively, log `usage` tokens plus elapsed.

`lib/game/data/lore/`:

```dart
class LoreReply { answer; followUpQuestion?; usedFacts; sources; languageTag; LoreReplyMode mode /*llm|template*/; LoreOutcome outcome /*answered|asked|taught|notFound|cancelled|expired*/; latency; }
abstract interface class LoreAnswerSynthesizer { Future<LoreReply> synthesize(LoreDecision d, {languageTag, turnSeed, history}); }
class TemplateLoreSynthesizer implements LoreAnswerSynthesizer { PhraseBank bank; SeededPicker never repeats the previous opener; English; instant }
class LlmLoreSynthesizer implements LoreAnswerSynthesizer { ({llm, fallback, prompt, log}); any Failure or schema violation falls back plus warning }
class LorePromptBuilder { List<ChatMessage> build(d, {languageTag, history}); static const kSystemPrompt; }
```

Output schema (strict): `{answer: string(1..420), followUpQuestion: string|null(<=160), usedFacts: string[](<=6)}`.

Prompt skeleton (stable system prefix first so `cache_prompt` hits; variable
user block last):

```
[system, constant per language]
You are A.V.A, the onboard assistant of a Star Citizen pilot. Answer from the FACTS block only.
Direct, warm, one to three short sentences, like a crewmate on comms. Vary your wording between
turns; never open two replies the same way. Never invent names, numbers, prices or places; if the
facts lack something, say so plainly. Sizes are written "size 3". Reply in {languageName}
({languageTag}); keep item and ship names in English. Output JSON only, matching the schema.
Style samples (do not copy): "Panther's a size-3 laser repeater from Klaus & Werner, about 545 dps."
"Which size are we talking, 1 through 3?" "No vendor data on that one here, but it ships stock on the Gladius."

[user, variable]
MODE: ANSWER | ASK size | TEACH size | NOT_FOUND
QUESTION: <raw text>
RECENT: <last 2 turns>
FACTS:
- item CF-337 Panther Repeater | laser repeater | size 3 | grade 1 | Klaus & Werner | dps 545.6 | stock on: Aegis Gladius (wing) | sold at: none in data
- <up to 5 candidate lines, then up to 3 passage snippets tagged [wiki:Title] or [game-data]>
OPTIONS: 1, 2, 3            (ASK/TEACH only)
TASK: <one line per MODE>
```

Sampling: temperature 0.7, top_p 0.9, max_tokens 120, seed equals turnSeed.
`loreSynthesizerProvider` is `LlmLoreSynthesizer(fallback: template)` when
binary and model resolve, else the template synthesizer directly;
`llmStatusProvider` exposes `notInstalled | starting | ready | failed`. A
question asked while the server is still warming gets a template reply
(logged), not a blocking wait.

Manifest (`artifact_manifest.dart`): `kLlamaCppTag = 'b10809'`; Windows
`llama-$tag-bin-win-cpu-x64.zip` (comment lists vulkan/cuda zips as manual
alternatives); drop macOS from `platforms` (current `.zip` URL is wrong, and
llama is Windows-first); `llamaModel` points at `unsloth/Qwen3-1.7B-GGUF`,
`Qwen3-1.7B-Q4_K_M.gguf`, sizeBytes 1107409472, sha256 pinned, title "Lore
model". Manual placement documented in README: `llama-server.exe` plus DLLs in
`<app-support>/bin/llama/`, GGUF in `<app-support>/models/`.

`IntentEngine`: remove `llama` (`fromId('llama')` maps to `embedding` as a
legacy value), delete `kLlamaIntentModel`, drop the `llama` case in
`intentParserProvider`; update `intent_engine_test`, `settings_store_test`,
`DependencyId` docs.

---

## 7. Reply language (increment 5)

- `SettingsStore`: `reply.language` (BCP-47, default `en-US`),
  `setReplyLanguage` validated against `kReplyLanguages`.
- `lib/domain/reply_language.dart`: curated list `en-US, pt-BR, es-ES, de-DE,
  fr-FR, it-IT, pl-PL, ru-RU, zh-CN, ja-JP, ko-KR` (all covered by Qwen3).
- `replyLanguageProvider` (persisted Notifier, `voice_providers.dart` pattern).
- Voice settings: `_ReplyLanguageSection` dropdown; l10n
  `settingsReplyLanguage`, `settingsReplyLanguageHint` ("Lore answers only;
  command confirmations stay English; template mode answers in English").
- `LoreReply.languageTag` is the TTS seam: a future `LoreSpeaker` passes it as
  `languageTag` to `TtsSpeaker.speak`; `ConfirmationSpeaker` keeps
  `kSpeechLanguageTag`. Code comment plus a CLAUDE.md note, not implemented.

---

## 8. UI (increments 3 and 6)

- The shell no longer has a tabbed `TacticalPanel` (that tab bar — console/
  commands/settings — was removed in a later session: `TacticalPanel` is now
  Logs-only, `DevQueryField` unconditional, and Voice/Keybinds moved into a
  Discord-style `SettingsDialog` modal opened from the sidebar's Settings row,
  `lib/presentation/screens/settings/settings_dialog.dart`). Lore follows that
  content, not the old tabs: `SettingsDialog`'s `_Section` enum (currently
  `voice, keybinds`) gains `lore`, with its own row in the modal's left
  section list (icon + "Lore" label) and its content pane showing
  `lib/game/presentation/screens/lore_view.dart` in place of `VoiceSettingsView`/
  `CommandsView`. `TacticalPanel` itself is untouched by this increment.
- `lib/game/presentation/screens/lore_view.dart`: status row (`corpus v{n} ·
  SC {gameVersion}`; `LLM: ready | starting | not installed (template mode)`;
  lore on/off switch), transcript list of `LoreTurn` bubbles, a
  pending-clarification chip under the last A.V.A bubble ("waiting for: size
  (1, 2, 3)" with cancel), a per-answer attribution line from `reply.sources`
  ("game data 4.10.0; starcitizen.tools, CC BY-SA 4.0"), a "template" tag and
  latency in ms, input field calling `runLore`.
- `lib/presentation/providers/lore_providers.dart`: `loreEnabledProvider`
  (persisted `lore.enabled`), `universeDbProvider` as
  `FutureProvider<UniverseDatabase?>` (null when not installed),
  `loreRepositoryProvider` (warmUp on first use, pre-warm when the toggle is
  on), `loreSessionProvider`, `loreSessionStateProvider`,
  `llamaServerManagerProvider`, `llmStatusProvider`, `loreSynthesizerProvider`,
  `askLoreProvider`, `loreTranscriptProvider` (capped 200), `corpusMetaProvider`.

---

## 9. Tests

| File | Covers |
|---|---|
| `test/core/text/normalize_test.dart` | accents/punctuation |
| `test/core/llm/chat_completion_client_test.dart` | `MockClient`: body shape (schema, kwargs, cache_prompt), parse, `<think>` strip, 503, timeout, malformed |
| `test/core/llm/llama_server_manager_test.dart` | fake starter plus probe: ready, timeout to unavailable, coalesced calls, dispose no-op |
| `test/game/domain/question_parser_test.dart` | question-shaped table, slots, unknown/cancel markers, kind detection, addressed ship |
| `test/game/domain/lore_session_test.dart` | decide table, accept steps, timeout via injected clock, cancel, follow-up reuses subject |
| `test/game/domain/utterance_router_test.dart` | full decision table |
| `test/game/data/entity_index_test.dart` | exact / fuzzy ("panther repeeter") / phonetic ("gladios") / family aliases / stopwords |
| `test/game/data/drift_lore_repository_test.dart` | in-memory DB seeded with K&W repeater family (S1-S4), Gladius plus loadout, a shop, a mineable; `FakeTextEmbedder` overrides; asserts candidates, missingFacets, listings, stockOnShips, mineSites |
| `test/game/data/template_lore_synthesizer_test.dart` | 6 consecutive ASK replies yield at least 4 distinct openers, never repeats the previous one |
| `test/game/data/lore_prompt_builder_test.dart` | system prompt byte-identical across builds, language line present, every fact line present, MODE/TASK per decision |
| `test/game/data/llm_lore_synthesizer_test.dart` | `FakeLlm` success goes to llm mode; failure or schema violation falls back to template plus warning |
| `test/game/data/lore_ingest_test.dart` | parseShip / parseItem / buildChunks on fixtures |
| `test/data/command_runner_test.dart` (extend) | `CommandRan`; question with lore on routes to lore plus transcript; lore off keeps old behaviour; no commands plus question routes to lore; pending session captures "size three"; `runLore` bypasses call word |
| `test/core/artifact_manifest_test.dart` (extend) | llama model has sha256 plus size; tag matches `^b\d{4,5}$` |

---

## 10. Phasing (each increment green on `flutter analyze` and `flutter test`, own commit(s))

1. **Storage reset — done**: ObjectBox removal, Drift v2 plus locator,
   `normalizeName` extraction, asset/dir cleanup, docs touch-ups.
2. **Corpus builder**: `ingest/` plus tests, `fetch_sources.dart`,
   `build_universe_db.dart`, first corpus built locally into app-support,
   README "Building the lore corpus" section.
3. **Lore without an LLM**: EntityIndex, ChunkVectors, DriftLoreRepository,
   QuestionParser, LoreSession, UtteranceRouter, AskLore,
   TemplateLoreSynthesizer, UtteranceOutcome, CommandRunner rewrite, lore
   providers, minimal LoreView, l10n keys. Usable end to end in template mode.
4. **LLM path**: `lib/core/llm/*`, LlmLoreSynthesizer plus LorePromptBuilder,
   lazy `llamaServerManagerProvider` plus `_killEngines` hook, manifest pin,
   `IntentEngine.llama` removal, latency log line.
5. **Reply language**: setting, provider, dropdown, prompt wiring, TTS seam comment.
6. **Polish**: status row, attribution, pending chip plus cancel,
   template/latency tags, README/CLAUDE.md "Lore" sections, Windows smoke run
   with measured numbers.

Deferred explicitly: auto-installer for llama/GGUF/corpus, UEX vendor prices
(online, terms-of-service check), TTS wiring for lore replies, wiki text
beyond ship/item/location intros, token streaming to the UI, GPU build
auto-selection, macOS llama entry, non-English retrieval.

---

## 11. Verification

- Unit: every table above; full suite green; `flutter analyze` clean.
- Build: `flutter build windows --debug` after increment 1 (ObjectBox gone,
  CMake block gone) and after increment 4.
- Corpus: run stage 1 then stage 2; `CorpusMeta` shows commit and game
  version; row counts logged (expect about 200 ships, 3 to 5k items, about
  500 locations, 10 to 15k chunks).
- Manual Windows smoke (documented): with no llama-server placed, ask
  "ava, how do I get a K and W repeater", expect template "which size?", then
  "size three", then an answer naming Panther, stock on Gladius; "ava, how do
  I get the panther repeater" gives a direct answer, no question. Place
  `llama-server.exe` plus GGUF, repeat: replies vary in wording, `LLM: ready`,
  log shows retrieval ms, prompt tokens, completion tokens, total ms. Switch
  reply language to pt-BR: answer in Portuguese, names stay in English.
  Confirm `tasklist | findstr llama` is empty until the first question and
  empty again after app exit. Confirm "ship, raise the landing gear" still
  injects with lore on.

## 12. Latency budget and risks

| Stage | Budget |
|---|---|
| resolve + slots | under 5 ms |
| embed + topK (15k x 384) | under 25 ms (matrix load about 150 ms once, pre-warmed) |
| SQL joins | under 5 ms |
| template answer | about 0 ms |
| llama-server spawn | 2 to 4 s, lazy, pre-warmed when lore is on |
| LLM answer, CPU | 2.5 to 3.5 s honest (350 variable prompt tokens plus 60 to 90 output at 25 to 35 tok/s); Vulkan/CUDA build under 1 s |

- No vendor data in scunpacked (verified): answers say so honestly; UEX deferred.
- starcitizen.tools returns 403 to generic clients: descriptive User-Agent plus throttle; backend resolved by probe.
- Prompt cache: nothing per-turn before the FACTS block; language lives in the system prompt.
- Qwen3 thinking leakage: `--reasoning-format none` plus `enable_thinking:false` plus a defensive strip.
- A question-shaped command ("what's the landing gear key?") routes to lore by design; documented in CLAUDE.md.
- Embedding blobs are little-endian only; `CorpusMeta.byteOrder='le'` asserted at open.
