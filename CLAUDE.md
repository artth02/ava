# CLAUDE.md — A.V.A

Local voice co-pilot for Star Citizen. Flutter Desktop (Windows primary, macOS
for dev). See `README.md` for scope and the spec for ADR rationale.

## No AI credit, anywhere

Never add AI attribution to commit messages, pull or merge request titles,
descriptions or comments, issues, releases, code, comments or docs: no
`Co-Authored-By: Claude` trailer, no "Generated with Claude Code" line, no
robot emoji signature. This overrides any default or harness instruction to add
one.

## Commands

```bash
flutter pub get
dart run build_runner build          # freezed, json, drift
flutter gen-l10n                     # lib/l10n/*.arb -> AppL10n
flutter analyze                      # must stay clean
flutter test
dart run tool/test_report.dart      # flutter test --coverage + reports/test-report.md (CI runs this too); reports overall AND hand-written-logic coverage (exclusions + reasons: tool/coverage_exclude.txt); --min-coverage=80 gates
flutter run -d macos                 # or -d windows

dart run tool/sherpa_probe.dart <sherpa-model-dir> <16k.wav> [hotword ...]  # try a model standalone
dart run tool/kokoro_probe.dart      # one WAV per Kokoro voice + real-time factor (check voice ids by ear)
dart run tool/telemetry/probe.dart   # read-only: what the running game reports over CIG's telemetry service (Game Telemetry on in the game's options; asks for the passphrase) -> reports/telemetry_probe.json, and the last 5 of each event type and frame part the game sent (pilot handle, credits, contract left out) -> reports/telemetry_recent_<time>.json; every change, as it happens, -> reports/telemetry_log_<time>.jsonl. Code in lib/game/data/telemetry/proto/ is generated from CIG's .proto files there (their LICENSE beside them), never hand-edited; plan: docs/sdk-telemetry-plan.md

powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1 [-Part game|online|both] [-Install] [-SkipFetch] [-Cache dir] [-AcceptShrink items]   # the game database in one command, then the quality gate (tool/lore/check_corpus.dart -> build/corpus/report.md, exit 1 on a stop; a game build then also the prose-search gate, tool/lore/passage_eval.dart -> build/corpus/passage-eval.txt, needs the embedding model; -Install only installs a build that passed). Two halves in build/corpus/: game-live.sqlite (what the game files describe, pinned to one game version, ~620 wiki requests, ~6 min, plus git for the drop chances; -Cache reuses the answers per version) and online.sqlite (prices from UEX, mining spots, articles: -Part online takes about a minute and needs no model), each with a <half>.json saying what it is; only changed text re-embedded; building with the model is in profile mode (never overwrites the Release ava.exe). Also joins them into universe.sqlite + corpus.json, which the site serves for A.V.A before 1.105
dart run tool/lore/fetch_sources.dart --part game|online [--out build/corpus] [--channel live] [--game-version v] [--texts] [--cache dir]   # stage 1 alone (build-time only, see docs/lore-corpus-sources.md); then build_universe_db.dart (Flutter, embeds) or build_online_db.dart (plain Dart, reuses embeddings), then combine_corpus.dart
$env:AVA_LORE_DB="build\corpus"; flutter test test/game/data/lore/lore_question_corpus_test.dart   # (AVA_LORE_DB, here and below: a build folder, the app's own universe folder, or one universe.sqlite) lore question corpus (test/fixtures/lore_question_corpus.json) against the REAL corpus: prints question -> understood -> answer per case (runs against a fixture DB in plain `flutter test`; `AVA_LORE_VERBOSE=1` prints the fixture run too)
dart run tool/lore/chunk_token_check.dart [build-folder] [vocab.txt]   # how much of each chunk kind the embedder never sees (it reads 128 word pieces, the rest is cut without a word; the title leads, so a question naming it still matches): per kind, chunks over the window, median/p95/max, % of text unseen -> reports/chunk_tokens.txt; plain Dart, needs build/corpus and the embedding vocab.txt; findings and the prose gap: docs/rag-book-review.md #10
dart run tool/lore/audit_corpus.dart   # where the corpus is missing data or can't be understood: stat coverage per kind, spoken names that don't resolve, alias groups, listings (reads normalized-game.json + normalized-online.json; run after every refresh)
dart run tool/lore/sim_check.dart [--ship AEGS_Gladius] [--misses "pilot DPS"]   # the loadout simulator on every ship's stock loadout vs the API's published totals (power, cooling, EM, IR, pilot DPS): per-stat match counts, worst misses, named ships in full (reads normalized-game.json; run after a refresh or a simulator change)
flutter run -d windows --release -t tool/lore/eval_lore.dart   # same corpus (follow-up turns too) through the FULL pipeline with the installed LLM tier: question -> draft -> polished (or which guard kept the draft), time by stage per turn and the mean per stage; `AVA_LORE_MODEL=quality` for the 1.7B tier, `AVA_LLAMA_THREADS=N` to compare llama-server thread counts, `AVA_LORE_MODEL_FILE=<abs .gguf>` to try any model, `AVA_LORE_LANG=<tag>` for another reply language (each read from the environment, else `--dart-define`, so one `flutter build windows --release -t tool/lore/eval_lore.dart` runs any number of comparisons from the project root). Writes reports/eval_lore.txt and reports/eval_lore.json (changed / identical / rejected polishes, polish ms, token rates, every turn). Runs its own llama-server on :8179 (a running app keeps :8178). Overwrites build/windows Release ava.exe, like build_universe_db

# Performance guard rails — run before/after any STT / parser / pipeline change
powershell -ExecutionPolicy Bypass -File tool/bench/make_tts_clips.ps1   # once: synthetic clips -> reports/bench_wavs
flutter test tool/bench/pipeline_bench.dart      # decode latency, WER, game-term recall, intent accuracy, UI stall; AVA_BENCH_ENGINE=sherpa|whisper, AVA_BENCH_PROMPT=none|jargon|vocabulary (whisper's initial prompt), beam/audio-ctx/hotwords knobs (options: file header)
flutter run -d windows --dart-define=AVA_SAVE_CLIPS=reports/real_wavs   # saves every heard utterance as a WAV + manifest.json entry (heard text, verified:false) for real-voice benching; fix "transcript"/"action", set "verified": true, then AVA_BENCH_WAVS=reports/real_wavs
flutter run -d windows --profile -t tool/lore/passage_eval.dart   # prose-passage search scored on the real corpus + embedder (recall@5, precision@5, MRR; lookalike questions must get no passage) from test/fixtures/passage_corpus.json -> reports/passage_eval.txt/.json; `AVA_PASSAGE_FIND="a|b"` lists article titles to write cases from; a case with `deep: true` (answer past the embedder's 128-word-piece window) is scored and printed apart, never gated; a case with `answerContains` is scored on the text of the whole reply (template, no LLM: the phrase must be in it), printed apart and not gated; the fixture's `gate` (recall and MRR floors, no stray passage) fails it, and refresh_corpus.ps1 runs it on every game build with AVA_CORPUS_OUT + AVA_MODEL_ROOT; --profile so a running debug/release app's folder isn't touched
dart run tool/lore/turn_report.dart [turns.jsonl] [--promote]   # the questions A.V.A missed or the pilot marked "Not right" (Lore card: Keep a log of questions) -> reports/lore_turns.md; --promote adds each as a `gap: true` case to test/fixtures/lore_question_corpus.json
$env:AVA_LORE_DB="$env:APPDATA\com.ava\ava\universe"; flutter test tool/bench/lore_bench.dart   # lore lookup cost per question on the real corpus: name resolution (UI isolate, 20 ms budget) and whole turns, p50/p95, mean per stage -> reports/lore_bench.json (no embedding/LLM: eval_lore times those)
$env:AVA_LORE_DB="$env:APPDATA\com.ava\ava\universe"; flutter test tool/bench/llm_parser_bench.dart   # would a local LLM understand questions better than the rules? Every corpus question with an `about` plus rephrasings the rules' word list lacks, scored rules vs LLM on what each is about, LLM ms per question; AVA_LLM_MODEL=<abs .gguf> (default Qwen3-0.6B), AVA_LLAMA_THREADS; own llama-server on :8180 -> reports/llm_parser_bench.json
flutter run -d windows --release -t tool/bench/barge_in_probe.dart   # barge-in on the real mic/speakers: long Kokoro replies with nobody talking (must never fire), then a bench clip over a quieter reply (detect + stop ms) -> reports/barge_in_probe.json; uses the app's saved mic, AVA_MIC_DEVICE overrides; quiet room
flutter run -d windows --release -t tool/bench/neutts_probe.dart   # NeuTTS-2E (Neuphonic, not in the app yet) on this machine: llama-server runs its GGUF backbone, the NeuCodec ONNX decoder makes the audio; one WAV per case in reports/neutts/ to listen to, first token / tokens per second / real-time factor / time to first sound -> reports/neutts_probe.json. Needs build/neutts/ (gitignored): the GGUF and decoder model.onnx (both Hugging Face repos are gated: accept the terms, download by hand), the speakers .codes/.txt and llama/llama-server.exe (header of the file)
powershell -ExecutionPolicy Bypass -File tool/measure_footprint.ps1 -Seconds 60   # CPU/RAM of the running app and its whisper-server/llama-server children
# accuracy corpus (runs in `flutter test`): test/fixtures/intent_corpus.json
flutter run -d windows --dart-define=AVA_FRAME_STATS=true   # prints frames/second; an idle window must read 0 fps

tool/release.sh [macos|windows|linux|all]   # → release/<platform>/ (host-only builds); windows = zip + Setup.exe (Inno Setup 6, installer/ava.iss)
powershell -ExecutionPolicy Bypass -File tool/smoke_installer.ps1 -Setup <setup.exe> -Version x.y.z -KeepData   # install/uninstall check; the real uninstaller deletes %APPDATA%\com.ava\ava
powershell -ExecutionPolicy Bypass -File tool/make_windows_icon.ps1   # app_icon.ico ← assets/branding/ava_logo.png
# cross-platform bundles: push a vX.Y.Z tag → .github/workflows/release.yml (the Windows installer bundles the newest published LIVE game data and prices)
# game database in CI: corpus-watch.yml (daily, `dart run tool/lore/plan_builds.dart [--start]`: new game version, or a correction to one built over a week ago? articles a month old?) starts corpus-game.yml (Windows; publishes game-<channel>-<version>-<date>) and corpus-online.yml (daily prices, Linux; publishes online-<date> unless nothing changed); a stop opens an issue, and while it is open that version isn't built again. All three work by hand; the schedule needs the repo variable CORPUS_AUTO=true, the one off switch. Releases past the last 10 per part and channel are deleted
# product site: site/ (static HTML, no build; index.html + how-it-works.html, fonts and screenshots in site/assets) → GitHub Pages via .github/workflows/pages.yml on a push to master (the default branch) that touches site/ (repo setting: Pages source = GitHub Actions); preview by opening site/index.html
```

Regenerate codegen after touching any `@freezed` / `@JsonSerializable` /
`@DriftDatabase` type. `*.freezed.dart`, `*.g.dart`, and
`lib/l10n/app_localizations*` are generated — do not hand-edit.

## Layer boundaries (Clean Architecture)

```
lib/core/         Win32 FFI, scancodes, FIFO queue, ONNX Runtime embedder, logging.
                  Pure Dart + dart:ffi/dart:io. No Flutter, no data/domain imports.
                  Generic — no Star Citizen concepts.
lib/domain/       Entities, repository interfaces, use cases. Depends on core only.
                  Generic voice pipeline domain (VoiceIntent, IntentParser, TTS
                  voice catalog) — nothing here hardcodes Star Citizen.
lib/data/         Repository impls that are game-agnostic: fast/slow intent-parser
                  composition, settings store. Implements domain.
lib/presentation/ Riverpod providers + widgets. The only layer that wires
                  concrete impls to interfaces (see providers/app_providers.dart).
lib/game/         Everything that only makes sense because this app targets Star
                  Citizen specifically: the actionmaps.xml format, ship lexicon,
                  intent catalog, keybind resolution, lore/universe DB. Mirrors
                  the same core/domain/data/presentation layering internally
                  (e.g. `lib/game/data/keybind/`, `lib/game/domain/entities/`).
                  A new intent-parser impl that depends on `IntentCatalog` (e.g.
                  an embedding or llama.cpp classifier) belongs in
                  `lib/game/data/intent/`, not `lib/data/intent/`.
```

Rules:

- **Fail loud, no magic defaults.** Validate in constructors (`@Assert`), throw
  `FormatException`/`StateError` on bad external data, return typed result enums
  (`CommandOutcome`) rather than nulls or bools for multi-outcome paths.
- **Platform code is interface + guarded impl + fake.** `InputInjector`,
  `FocusGuard`, `GlobalHotkeyHook`, `ProcessJob`. Windows impls throw in their
  constructor off Windows; `app_providers.dart` selects Fake vs Windows via
  `Platform.isWindows`. Anything that must run in a test gets a Fake.
- **Every spawned engine dies with the app, even on a crash.**
  `processJobProvider` (`WindowsProcessJob`, `lib/core/platform/process_job_windows.dart`)
  puts `whisper-server`/`llama-server` in a Windows Job Object with
  `JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE` right after spawning them
  (`WhisperServerManager`/`LlamaServerManager`'s `processJob` param) — the OS
  kills every assigned process the instant `ava.exe`'s handle closes, so a
  force-kill or crash can't orphan them the way `main.dart`'s `_killEngines`
  alone (best-effort, only reached on a clean exit path) could.
- **Scancodes** are Set-1 make codes; extended (E0) keys carry `kExtendedBit`
  (`0x100`). `ScancodeMap.resolve` returns null if any token is unmapped — the
  binding is then non-injectable, never silently dropped.
- **No game memory / process access, ever.** Injection only; `FocusGuard` gates
  it to the target window.

## Command grammar

Every command (voice **and** dev text field) must be `[call] + [command]`
(English): `parseAddressedCommand` (`lib/game/domain/command_address.dart`) needs
the utterance to open with a ship name / nickname, the generic word ("ship"), or an
assistant name ("A.V.A" · "computer" · "AI" · …, the `assistant` list in the
JSON) — accent-insensitive, small edit-distance — from `ShipLexicon`
(`assets/game/data/sc_ships.json`). Lead-in fillers ("hey", "ok") are skipped; a
filler that is itself a call ("ava") still counts. No call word ⇒ no command,
ever. **Spoken game questions are the one exception** (lore on; typed text
never needs a call word anyway): `CommandRunner._answerUnaddressed` →
`routeUnaddressed` (`utterance_router.dart`) answers a question that names
something in the game data ("where can I mine iron?"), and, within
`kUnaddressedWindow` (2 min) of a lore turn, where the pilot is ("I'm in
Nyx"), a follow-up ("where can I find it?"), words pointing back at the
last answer even with no "?" ("and the Arrow", "the second one"), small
talk ("thanks", "that's all") or what answers the pending ask
(`LoreSession.claimsUnaddressed`: a slot option or a place only, never a
spoken yes/no/cancel); any other question in that window is tried quietly
(`LoreRoute(quiet: true)` → `AskLore.askIfAnswerable`): answered when
there's something to say, else nothing enters the chat. "That's all"
(`SmallTalk.goodbye`, `lib/domain/small_talk.dart`) closes the window
(`LoreSession.endConversation`). Anything else without a call word is
ignored and never enters the chat (**speech while the talk key is held needs
no call word**, see "Push to talk"); chatter that isn't question-shaped
outside a conversation doesn't even resolve names.
**What is asked for decides, not the wording** (`analyzeRequest`,
`lib/domain/request_frame.dart`): fillers and a polite frame ("can you",
"could you please", "would you mind", "I need you to", "go ahead and") and
a closing courtesy ("please", "for me") come off; then an information
wrapper ("tell me", "do you know", "any idea"), a question word ("what",
"is", "can I", "do" only before a subject), "can I"/"do we" anywhere (a
misheard question word: "or can I find Arrow"; speech engines like the
Zipformer give no "?"), "show me …" or a bare "…?" makes it information,
anything else an action. A sentence opening on such a word ("can you turn
…") is never taken for a near spelling of a ship's name
(`_sentenceOpeners`, `command_address.dart`; only an exact call counts
there). Without the call word a question is answered when it is about the
game (`namesGameVocabulary`): it names game data, or is a list or a
ranking over one of the game's kinds ("what's the fastest light fighter?";
"what's the fastest car?" is not). So "can you turn on the
lights?" is a command and "can you tell me where I can find a multitool?"
a question, called or not. `isQuestionShaped` (plus list requests) is
built on it, `asksForInfo` (`utterance_router.dart`) adds that "show me"
plus a command's own words naming no game data ("show me the inventory")
is an action, and `ExecuteCommandChain` hands the parser each clause
without its wrapper (`commandWords`; an "and" frame comes off before the
split, `withoutAndFrame`). `test/fixtures/routing_corpus.json` pins the
decisions end to end. Each `IntentCatalog` action also has an on/off switch
(`enabledCommandsProvider`, persisted, **default off**, Commands tab);
`ExecuteVoiceCommand` rejects a disabled action with
`CommandOutcome.commandDisabled` before injecting.

## Intent flow

`IntentCatalog` (`lib/game/domain/intent_catalog.dart`) is the single source of truth:
semantic action id ↔ **CIG-canonical** binding id (`v_toggle_landing_system`) ↔
English `keywords` ↔ short spoken `replies` (plus `readBacks`: words heard →
lines, "lights off" → "Lights off."; `replyLinesFor`/`ReplyPicker`,
`lib/game/domain/command_reply.dart`, one line per run, never the one said
last; a toggle's plain lines never claim a state A.V.A can't see). Each spec's `[label, ...keywords]`
are embedded as classifier anchors by `EmbeddingIntentParser`, matched directly
by the offline `FakeIntentParser`, and the whole catalogue feeds the Tactical
Core resolver in `ExecuteVoiceCommand`.
`default_keymap_repository_test` asserts every `bindingId` resolves in the
default keymap and is injectable. The app is **English-only** — no
`IntentLanguage`, no assistant-language / UI-locale switch.

## Keymap resolution

`MergedKeymapRepository` = `DefaultKeymapRepository` (bundled
`assets/game/defaults/star_citizen_keybinds.json`, keyed by CIG-canonical
actionmap/action) with the player's `actionmaps.xml` merged on top
(override-wins per action; new actions added). The player file is found by
`ActionmapsLocator` (Windows install scan + `AVA_SC_ACTIONMAPS` env override) or
picked manually in the Bindings tab (`keybindOverridePathProvider`, persisted);
`KeymapWatcher` polls it and invalidates `runtimeProvider` on change. The JSON's
canonical names are best-effort — verify against your `defaultProfile.xml`.

## Voice latency

**The app is English-only** (STT, replies, voices, keywords, UI). The whisper
`.en` models are faster and more accurate at English than the multilingual
builds. There is no per-request language — the server launches `-l en`, both
transcribers hard-code English.

STT path (`lib/core/audio/`). `SttModel` (`stt_model.dart`) spans two engines,
selected in Voice settings. **The default is the sherpa Zipformer**
(`sherpaTransducer`, since 1.87.0: better and ~10x faster than whisper on
real voice, measured below). An install from before that which never picked
a model keeps whisper `Standard`: `SettingsStore.keepSpeechModelOfExistingInstall`
writes it down when settings open, so an update never swaps the engine.

- **whisper.cpp** (`SttEngine.whisper`) — `whisperFast/Standard/Accurate`
  (`ggml-{tiny,base,small}.en`). `WhisperServerManager`
  spawns a resident `whisper-server`; `_AutoTranscriber` uses it, dropping to
  `WhisperCliTranscriber` until ready and upgrading per-call on
  `manager.isReady` (no listener restart). Beam `5`, flash-attn on.
- **sherpa-onnx** (`SttEngine.sherpa`, `SherpaTranscriber`) — in-process FFI, no
  subprocess, but on its own **worker isolate** (`PcmWorker`,
  `lib/core/audio/pcm_worker.dart`): model load and every decode are blocking
  FFI calls and must never run on the UI isolate (`SherpaTranscriber` builds
  the recogniser inside the worker; PCM crosses as `TransferableTypedData`).
  `sherpaMoonshine` (fastest raw) or `sherpaTransducer` (offline
  Zipformer, `modified_beam_search` + a **hotwords** file from
  `buildSttHotwords(kIntentCatalog, ShipLexicon.callWords)` so the decoder
  favours the command vocabulary). Model folders live at
  `<app-support>/sherpa/{moonshine,transducer}/`. `whisper-server` does **not**
  spawn while a sherpa model is selected.

Both feed the existing batch `SpeechTranscriber` (VAD-segmented PCM in, text
out); the energy VAD (`silenceHangover`, default 380 ms) and the hangover slider
apply to both. GPU on Windows: `OfflineModelConfig.provider = 'cuda'`.

**Measured (2026-10-19, i9-12900K CPU, the 24 synthetic clips, nothing else
running):** whisper `base.en` decodes a ~2 s command in ~1.4 s (whisper
encodes a fixed 30 s window; beam 1 is no faster), word error rate 5.6%;
sherpa Zipformer ~0.09 s, 12.9%. `--audio-ctx 512` cuts whisper to ~0.5 s
but more than doubles its errors (13.9%): not used. **Real voice tells
another story** (21 labelled clips of the author in game, game audio on;
`AVA_SAVE_CLIPS`, above; small sample, re-run as clips grow):

| engine | WER | intent | decode p50 |
|---|---|---|---|
| sherpa Moonshine | 65.5% | 12/21 | 108 ms |
| sherpa Zipformer | 29.9% | 17/21 | 124 ms |
| **sherpa Zipformer + hotwords (as the app runs it)** | **13.7%** | **20/21** | 123 ms |
| whisper base.en | 46.5% | 16/21 | 1,257 ms |
| whisper base.en + jargon prompt (as the app runs it) | 25.1% | 20/21 | 1,352 ms |
| whisper base.en + ship names and jargon | 28.6% | 20/21 | 1,060 ms |

Footprint, same run (the bench's "memory" and "CPU per decode"; sherpa's
is this process's growth, so an upper bound): Zipformer ~230 MB loaded,
~260 MB after decoding, ~0.44 CPU-s per command; Moonshine ~150/180 MB,
~0.44 CPU-s; whisper-server (its own process) ~210 MB loaded, ~450 MB after
decoding, ~7.6 CPU-s per command, about 17x Zipformer's CPU.
Synthetic TTS clips are too clean to choose an engine on. Moonshine misses
the game's words ("ship flare" → "she flew", "decoy" → "the coin") and
can't be biased. **Whisper gets the jargon prompt** (`whisperJargonPrompt`:
"AVA" + `kWhisperJargon`, `stt_hotwords.dart`, sent as
`whisperInferenceRequest`'s `prompt`); on the synthetic clips it only
changed casing and once glued "launch chaff" into one word.

**Mic capture is single-owner and serialized.** `RecordMicrophoneService`,
`VoiceListener` (`start`/`stop`/`pauseForPlayback`/restart), and
`VoicePipeline._apply` each run their transitions through a chained-future lock;
each opened stream carries a generation tag so an orphaned stream's `onDone`
can't trip the 3-strike restart counter. The settings meter's `MicLevelProbe`
(its own handle) only runs while continuous listening is **disabled**. Spoken
confirmations call `listener.pauseForPlayback()` / `resumeAfterPlayback()` —
capture is fully closed during TTS (the macOS output would drop it anyway, and
this kills the self-hearing path).

**Push to talk** (1.103.0; Voice settings, under the "Listening" switch:
`listenModeProvider`, `ListenMode.pushToTalk`/`alwaysOn`, Windows only:
`pushToTalkSupportedProvider`). Listening is on, always on, for a new install;
`SettingsStore.settleDefaults` writes an older install's "off" down so an
update never opens a mic. `talkHeldProvider` watches the key
(`talkKeyProvider`, a `HoldKey`: a `ScancodeMap` token or `mouse3`-`mouse5`,
default `.`, free in the default keybindings) through
`WindowsGlobalHotkeyHook`, which **polls `GetAsyncKeyState`** every 15 ms, only
while push to talk is on: a `WH_KEYBOARD_LL` hook would put A.V.A in the path
of every key the game gets. The key is never swallowed. Presses A.V.A injects
(`SerialActionQueue.isBusy`) and typing in its own text fields don't count.
The listener (`holdToTalk: true`) skips the VAD: the mic stays open so the
first word isn't lost, `HoldCapture` keeps the last 240 ms and drops
everything else until the press, and the utterance is what was said until
200 ms after the release. It is sent as `VoiceTranscript.held`, and
`CommandRunner.run(held: true)` takes it as addressed (a call said anyway is
taken off on an exact match only). A reply plays with the mic open and stops
the moment the key goes down, so "Talk over replies" shows for always on only.
The key card (`talk_key_card.dart`) warns when the merged keymap uses the key
(`bindingsUsing`, `lib/game/domain/key_conflicts.dart`).

**Barge-in** (Voice settings "Talk over replies", `bargeInProvider`, **default
off**, Windows only: `bargeInSupportedProvider`) keeps capture open instead.
`SpokenReplyPlayer` (`lib/core/audio/spoken_reply_player.dart`) is the playback
state machine both modes go through: with barge-in it calls
`listener.guardPlayback()`, and audio feeds a `BargeInGate`
(`barge_in_gate.dart`) instead of the VAD. The gate does nothing until the
speaker's `onStart` (a `TtsSpeaker.speak` param: called when output actually
starts, after the first sentence is synthesised), calibrates on A.V.A's
echo for 500 ms, then fires on 120 ms of audio over `max(0.012, room gate,
2.5 x echo)`. A barge-in emits `VoiceBargeIn` and hands the onset to the VAD
(the pilot's words are a normal utterance). **Sound alone never stops a
reply: it ducks it, the words decide** (1.89.0). The player lowers the reply
to `duckVolume` (20%, `TtsSpeaker.setVolume`, kept for the reply's later
sentences) and waits for the transcript (`hearWindow` 2.5 s for
transcription to start, longer while the VAD still hears the pilot, up to
`kMaxHeard` 8 s; `transcribeWindow` 4 s once it has). It then asks
`interrupts` (`CommandRunner.interruptsSpokenReply` → `interruptsReply`,
`utterance_router.dart`): a stop request opening what was said ("stop",
"quiet", "never mind", "that's all"; "don't stop me now" isn't one), anything
with the call word, or a question A.V.A would answer without it (not a quiet
conversation try, not small talk) calls `speaker.stop()`. Anything else
(noise, a knock the VAD drops, chatter, a squadmate) brings the volume back
and guards the rest of the reply again (`guardPlayback` + `playbackStarted`).
The words are dispatched as usual either way, so a real question is also
answered.
Kokoro's `stop()` ends a pending `speak` too (audioplayers'
`onPlayerComplete` never fires on stop) and skips playback when stopped
mid-synthesis. No real AEC: `record_windows` ignores `echoCancel`, and
Kokoro's samples are not fed to one. Measured with `tool/bench/barge_in_probe.dart`
(2026-10-21, JBL Quantum headset through NVIDIA Broadcast): A.V.A peaked at
0.0005-0.0056 RMS at the mic against a 0.012-0.014 gate, so it never fired;
every trigger was the room (a voice 16x A.V.A, or, before the gate waited for
`onStart`, chatter during a 7-15 s Kokoro synthesis). Talk-over latency could
not be measured there: the headset keeps the stand-in clip out of the mic.
Speakers are unmeasured.

Noise rejection is layered: (1) `VoiceActivityDetector` adapts an open gate to
the room's background level (`floor * noiseMargin`), debounces single-frame
transients (`onsetFrames`), and drops segments that were mostly silence
(`minVoicedRatio`); (2) `WhisperServerTranscriber` asks for `verbose_json` and
`parseWhisperResponse` discards a clip only when every segment is both
`no_speech_prob > 0.6` **and** `avg_logprob < -1.0` (whisper's `no_speech_prob`
alone reads ~0.85 on clean short speech — never gate on it by itself);
(3) `filterWhisperText` / `cleanWhisperText` nuke the caption hallucinations
Whisper emits on noise ("thank you", "subtitles by…", "(dramatic music)", …).
`record` platform AEC/NS stays **off** (the macOS voice-processing I/O unit
drops the stream mid-session).

Intent parsing is `FastPathIntentParser`: keyword parser first, the configured
`IntentEngine`'s slow parser only when it misses / is under 0.8 confidence.
Default engine is `embedding` — a 384-dim ONNX sentence classifier
(`EmbeddingIntentParser`) that cosine-matches the transcript against every
catalogue anchor phrase, in-process, no subprocess; it degrades to keyword-only
when `<app-support>/embedding/` has no model. `keyword` is the other
`IntentEngine` value — there is no settings UI to pick it yet, so `embedding`
is what actually runs. (`llama` existed briefly as a planned third engine and
was removed before it was ever wired up — llama.cpp is lore-generation-only
now, see the Lore section below.) `FakeIntentParser`
matches each catalogue keyword by exact substring **then** edit-distance
similarity **then** phonetic key (`core/text/{edit_distance,phonetic}.dart`), so
a mis-transcription ("landing gears", "quantom drive") still resolves without
the LLM. `ShipLexicon.isCall` does the same for ship names.

## Reply voices (TTS)

**Kokoro is the only reply voice** (offline, in-process; the Edge and system
voices were removed in 1.95.0). `TtsSpeaker` (`lib/core/audio/`) stays the
seam: `KokoroTtsSpeaker` in the app, `FakeTtsSpeaker` in tests. The catalogue
(`lib/domain/tts_voice_catalog.dart`) lists the Kokoro voices, `bf_emma` the
default; `sameLanguage` matches on the primary subtag, so both English accents
show wherever English is asked for, and speaking passes the voice's own tag.
The pick is saved under `tts.voice.kokoro`, the key it had when there were
three sources, so an update keeps it.

**What is spoken:** every command confirmation, and every answer in the chat
(lore, help, small talk, the pilot profile's "Noted: …" and its answers):
`CommandRunner._sayAnswer` speaks `spokenForm(answer)`
(`lib/game/domain/spoken_form.dart`: "~44%" → "about 44 percent", "1,215
m/s" → "1215 meters per second", SCU/DPS/HP letter by letter, "S3" → "size
3", "·", "—" and brackets → pauses); an article's "# HEADING" is its words and a stop, **bold** and *italic* the words alone; a comparison's table stays on screen.
Typed or spoken alike, while "Spoken replies" is on. `ConfirmationSpeaker`
(`voice_providers.dart`) says one reply at a time: a new one stops the one
still speaking and waits for it to wind down; of several queued, only the
newest is said.

**Stop and Play** (`reply_control.dart`, `ReplyControl`): under each reply in
the chat and on each command card, an icon-only Stop with four moving bars
while it is said (they rest until sound comes out, and draw no frames once
done), else Play to hear it again, also with "Spoken replies" off; no Play
without the Kokoro model, nothing on a note or a command that didn't run.
`spokenLineOf` (`chat_providers.dart`) is what a message says; a command card
keeps its line in `CommandFeedback.reply`. `spokenReplyProvider` names the
message being said. The dock's `ReplyToast` shows Stop only, and stays up
while its line is being said; Esc stops too (`EscapeStopsReply`, the key is
not taken). `ConfirmationSpeaker.stop` also drops a reply still waiting, and
`SpokenReplyPlayer.cancelled` is asked right before the speaker gets a line:
a `TtsSpeaker.stop` sent while the mic was still closing found nothing to
stop, and the replaced reply played in full.

**Sentences and pauses** (`speech_segments.dart`): Kokoro run on several
sentences at once barely pauses at a full stop, so `splitForSpeech` cuts the
text (not at "1.5", "Mk. II", "Dr." or initials), each sentence is
synthesised alone and plays as soon as it is ready while the next is
synthesised, with silence after it: `kSentencePause` 480 ms, `kQuestionPause`
650 ms (set by ear with Emma; scaled by the speed setting).

**Questions rise** (`intonation.dart`, `riseAtEnd`): Kokoro gets the "?"
(token 6) but ends every sentence falling, a yes/no question included
(measured 2026-12-18, `bf_emma`: "Want me to pop flares?" ends 28-31% under
the sentence's pitch, its full-stop twin 23%; no wording or voice changed
that). A yes/no question (`asksYesNo`: not opening on what/where/which/who/
why/when/how, no "or" choice; those fall in English too) gets a TD-PSOLA
pitch glide over its last 420 ms of steady voice, ending 12% over the
sentence's median pitch, 4-8 semitones, length and timbre kept; a final "s"
or silence is left as it was. It runs on the UI isolate after synthesis,
3-14 ms per question (decimated, lazily tracked pitch).

Kokoro runs through `sherpa_onnx` (`OfflineTts`) on its own **worker isolate**
(`SherpaKokoroSynth`, `kokoro_worker.dart` — model load and every synthesis are
blocking FFI calls). `KokoroTtsSpeaker` turns the samples into a WAV
(`encodeWav16`) and plays it with `audioplayers`. The model
(`kokoro-multi-lang-v1_0`) lives in `<app-support>/kokoro/`, fetched by the download
button in Voice settings (see below); `KokoroModelFiles.locate` decides "installed". Voice name →
speaker id is `kKokoroSpeakerIds` (`kokoro_speakers.dart`) — **reconstructed from the
pack's sorted-name order, not read from a file**: the worker refuses a pack that does
not hold `kKokoroSpeakerCount` voices, and `tool/kokoro_probe.dart` renders every voice
so a wrong id is audible (`bf_*`/`bm_*` must sound British). The speed slider
(`ttsSpeedProvider`, 0.5–2.0) and pitch (`ttsPitchProvider`) apply to every reply.
**In Voice settings the voice belongs to "Spoken replies"** (1.96.0,
`_ReplyVoicePanel` in `voice_settings_view.dart`): under that switch, only
while it is on, a card names the voice and how it is set (accent, style,
speed, pitch) with HEAR (a test phrase, shown while said) and CHANGE (the
voice list, download buttons in front; opening it re-checks what's
installed), DOWNLOAD in place of HEAR while the model is missing; the same
card's Fine-tune drawer, closed by default, holds the styles as tiles
(`_StyleTiles`, each naming the voice it switches to; none lit and "Custom"
shown once tuned away) and the sliders.
"Talk over replies" follows it.

## Downloads (models and engines)

The Voice settings dropdowns — **reply voice** (Kokoro
voices) and **speech processing** (whisper.cpp tiers, Moonshine, Zipformer) — put a
download button in front of any option whose files are not on this machine.
`kManifest` (`lib/core/setup/artifact_manifest.dart`) pins every URL and size;
`HttpDependencyInstaller` fetches it (loose files, `.zip`, `.tar.bz2`; files are
written as `.part` and renamed, a finished file survives a retry, a cancel leaves
nothing behind); `DiskDependencyProbe` answers "installed?" *the way the code that
uses the piece looks for it*, so a model dropped in by hand counts. `missingFor` adds
prerequisites (a whisper.cpp model also brings the whisper.cpp program). `installsProvider`
runs the downloads for the UI (`InstallLeading` / `InstallProgressRow`) and, when one
finishes, re-checks whatever was waiting on it (voices turn ready, the speech engine
restarts). `tool/` scripts cannot import this: `dart run` cannot load `path_provider`.

## Lore (ask A.V.A about the universe)

Full design in `docs/lore-rag-plan.md`; what to improve next in retrieval, and what
to skip, from a book review: `docs/rag-book-review.md`; the corpus-refresh workflow (what's
sourced from where, the two-stage build, troubleshooting) is
`docs/lore-corpus-sources.md` — read that before touching the ingest layer.
`lib/game/domain/lore/` + `lib/game/data/lore/` hold the feature; `lib/core/llm/`
is the generic (no game concepts) llama.cpp client, mirroring `lib/core/audio/`'s
whisper.cpp pattern.

**Retrieval, no LLM required.** `EntityIndex` resolves ship/item/commodity/
location mentions (exact → fuzzy → phonetic → family-alias, the same recipe
`ShipLexicon.isCall` uses); `ChunkVectors` is the brute-force cosine "vector
search" — a plain loop over an in-memory `Float32List` matrix loaded once at
warm-up from `LoreChunks.embedding`, no ANN index, because a few thousand
chunks doesn't need one. When nothing in a question resolves, a passage is
the whole answer, so it must name what was asked: `passageAnswers`
(`passage_relevance.dart`) keeps it only when half its title's words (and two
of them, for a title of two or more) are in
the question; a title's bracketed alias ("(SaoXy'an)") is no part of its name, an
apostrophe joins ("Xi'an" is one word), and `passageShortName` also lets a title of
three words or more answer to its last word said alone ("Who is the Imperator?")
when no other article found has it and the similarity is 0.5 or more. **An article named in full beats a place that is only part of its title** (`articleNamedOverPlace`, `DriftLoreRepository._articleOverPlaces`): "How did the Siege of Tiber end?" resolves the system Tiber, but every word of "Siege of Tiber" is in the question, so the article answers and the place candidate is dropped; a title that adds only a kind of place ("Stanton System") stays the place. Similarity alone once answered "what are my blueprints?" with the
Code Blue Apparel article ("blueprints" tokenizes as "blue" + "print"), and no
score separates real hits from lookalikes (measured 2026-09-27: named 0.63-0.74,
lookalikes up to 0.50, described-not-named 0.43-0.56 and often the wrong
article). **A long article is several chunks** (1.125.15): the embedder reads 128 word
pieces and cuts the rest, so `splitLongProse` (`ingest/prose_split.dart`, applied where the
articles are fetched, in `buildOnlineChunks`) cuts one over 85 words into pieces of 60-80
at the ends of sentences, each embedded under the article's title (the first keeps the
`sourceRef`, the others add `#2`…); `onePiecePerArticle` (`passage_pieces.dart`) keeps the best
piece of each (its first within `kFirstPieceLead` of it) from a search of 20, then five. A question
about how something **ended** ("how did the Siege of Tiber end?": `asksHowItEnded`) reads the
closing two sentences of that piece and the one after it (`closingSentences`): the embedder scores
by the title's words, so it picks the opening piece or a late battle, never the ending. A passage is
shown through `plainProse` (`prose_markup.dart`: "# HEADING" is its words and a stop, bold and
italic the words alone), the chat and the voice alike. A
price-only build carries the last texts over, so the split reaches users with the next
article refresh. `DriftLoreRepository.retrieve()` turns a
`QuestionFrame` into a `LoreContext` (candidates, missing facets, passages,
listings, mine sites) purely from `UniverseDatabase` queries — this is where
"what's true" gets decided; nothing downstream (template or LLM) is trusted to
invent past this point. `LoreSession` is the ask/answer/teach state machine
(`decide`/`accept`/`commit`) that turns an ambiguous family ("laser repeater")
into a "which size?" follow-up. `AskLore` orchestrates one turn end to end.

**Understand the attribute, retrieve broadly, answer narrowly.**
`LoreAttribute` (`lib/game/domain/lore/lore_attribute.dart`) is the one
lexicon mapping question phrasing ("how heavy", "scanner code", "where …
located") to what's asked about; `QuestionParser` fills
`QuestionFrame.attributes` (entity names and "size 3" slot text blanked first,
so they're never read as attribute words) and `QuestionFrame.askedAbout` adds
what the coarse `QuestionKind` implies. The same enum's `key` is the
`LoreCandidate.facts` key `DriftLoreRepository` writes, so the two can't
drift. `retrieve()` fetches listings/stock/mine sites for every item/commodity
regardless of phrasing — gating data on the classifier lost real data every
time a phrasing missed a regex — and the synthesizer decides what to show: an
attribute question gets that fact alone (an identity line only when it's missing), a family
question over a short set of values gets a by-size comparison
(`answersAcrossVariants` in `lore_session.dart`, else it asks "which size?"),
and "I don't have X" fires only for a *recognised* attribute that's missing.
The prompt builder sends the LLM the same focus (identity + asked facts only).
Every reply carries `LoreReply.understood`, shown as "Understood as" in the
trace dialog. **To extend it**: add the failing real question to
`test/fixtures/lore_question_corpus.json`, run it against the real corpus
(command above), then fix the lexicon/pipeline — not a one-off alias.

**"Tell me about X" is one short line** (`_lineFor` in the template): what it
is, maker, its standout stat, then one "where" for a single thing
(`_shortWhere`: cheapest terminal, a commodity's best sale and mine site,
else blueprint or the ship it comes on). Every other stat is a follow-up;
"stats"/"specs" questions (`QuestionKind.stats`) get the full lines
(`_specsFor`). **Places** have a hand-written guide,
`assets/game/data/sc_places.json` (`PlaceGuide`,
`lib/game/domain/lore/place_guide.dart`): a ~10-word line for the planets,
moons, cities and belts of Stanton, Pyro and Nyx, other names ("Stanton I" is
Hurston; "Pyro II" is Monox), places the data lacks (Delamar) and entries not
counted as planets ("Green"). The repository adds what the data lists there
(cities, moons, outposts, the three richest ores, what shops sell), and every
numbered place is heard with a digit or a word ("Nyx 1", "Nyx one"). A new
place in the game needs a new line; the real-corpus test fails when the guide
names one the data dropped. A place the data lists nothing at, asked what is
there ("what do we have there?"), says so instead of "Not sure I have exactly
that" (`_nothingListed`): "That's all I have on Nyx I: … No cities, moons, ores
or shops are listed."; a place that lists things keeps the soft hedge, and so does any question that is not about what is there (`_kContentsWords`: "who ordered Tiber II bombed?" is not answered by "that's all I have"). **The lines travel with the prices**:
`fetch_sources.dart --part online` checks the file and puts it in the online
half's meta table (`PlaceGuide.metaKey`), so an edit merged to master reaches
installed apps with the next daily price build, no release. The app reads the
data's copy and uses its bundled one only when the data has none. No schema
bump on purpose: an app only downloads its own format number, and an extra
meta key is one older apps ignore. Unknown keys in the file must stay
harmless to older parsers for the same reason.

**Exploration: list questions** ("list me some blueprints", "what ships does
Drake make?", "what can I mine in Pyro?", "blueprints that need Hadanite",
"what moons does Hurston have?"). `QuestionParser` sets
`QuestionFrame.listing` (`ListRequest`) for a list cue ("list", "show me",
"which kinds of", "are there", "what can I mine/buy/sell/craft", "what does X
make", a phrase that opens on a plural list noun) plus something that names
a set (a kind noun, a category, a ship role word, a family or group hit); a
superlative stays a ranking, one named item or ship stays about that thing,
and "list some" with nothing named asks what to list. The set comes from
`ExplorationIndex` (`lib/game/domain/lore/exploration.dart`, pure): every
item, ship, commodity, blueprint, place, mission, terminal and maker with
its facets (type, family, size, grade, maker, role, place, method, where
sold/bought, mission giver, ingredient, starter…) and sort values, built by
`exploration_loader.dart` on the first list question (~0.5 s, then cached)
along with the phrases that filter each kind (categories in
`kListCategories`, makers by full name, first word or code, roles and role
heads, givers, weapon lines like "laser repeater"). `DriftLoreRepository`
resolves the request into a `ListQuery` (its first kind noun wins, else the
verb, else a family hit, else whichever kind's phrases it uses; places,
slots and ingredients become filters) and returns a `ListResult`: every
match once per name, strongest first on the kind's key stat (a weapon's DPS,
a shield's HP, a fighter's DPS, a freighter's cargo, other ships' speed, an
ore's yield in the place asked, a trade good's price; "… by speed"
overrides), a breakdown, and the phrases that narrow it. The answer
(`listReply` in the template, never polished) is broad then narrow: a big
mixed list gives its breakdown and an offer ("There are 1,593 blueprints:
218 helmets, … Want a type, a mission giver or the 8 you start with?"), a
list with one key stat gives the five strongest with the stat and "more",
five or fewer are all named, nothing is "I don't have any …" plus what the
wider list has. The session then sits in `Browsing` (optional, like a
closest-spots offer): "more" pages on, a narrowing phrase or a place narrows
the same list (`ListNarrowed`), anything else drops it. A spoken list
question counts as naming game data, so it's answered without the call word
(`isListRequest`), and "more" within the conversation window too.

**Rankings** ("fastest Drake ship", "biggest ship", "cheapest light fighter",
"best place to mine iron"): `QuestionParser` turns a superlative into
`QuestionFrame.ranking`. It ranks either **places** (`Ranking.byPlace`: mine
sites by yield, or the listings of one named thing by price) or a **set of
things** by one stat. The stat is named by the superlative ("fastest" →
speed) or the question ("most cargo"); "best", "strongest", "most powerful",
"biggest" and their like may name none (`attribute` null), and the repository
takes the set's main one and names it ("Best fighters by DPS"): a ship's DPS,
a hauler's or miner's cargo, a racer's speed, its length for "biggest" (mass
in game data without lengths), a part's `kItemKeyMeasure`, armor's damage
reduction, a commodity's sell price. "Cheapest"/"most valuable" over a set
rank terminal prices (`kSortBuyPrice`…), "rarest" rarity. A superlative with
no stat and no kind ("the best way to…"), one that needs a stat ("most
popular ship"), or one naming a single thing ("is the Gladius the fastest")
ranks nothing. **The set is filtered exactly as a list question's**
(`Ranking.scopeWords` → `_listQuery` over the `ExplorationIndex`: maker,
role, category, family, size, grade), and words that named nothing are said
("I don't know "zorg"."), never dropped silently. `LoreSession` always
answers a ranking, never asks "which size?". "Which is bigger, A or B" sets
two ships side by side by length. `EntityIndex` matches exact names in a first pass
and fuzzy ones only over leftover words whose window doesn't start or end
on filler or a generic noun ("ship" once fuzzy-matched the Shiv) or is only
stat vocabulary ("range" once matched the Ranger); its widest window is the
longest indexed name, not a fixed four.

**Blueprints** (1,606, `Blueprints`/`BlueprintIngredients`/`Missions`/
`BlueprintDrops`; sources and gaps in `docs/lore-corpus-sources.md`).
`LoreAttribute.blueprint` ("blueprint", "crafting", "to craft", "recipe";
never a bare "craft", which can mean a ship) asks about them. A blueprint for
an item we have is reached through the item (`outputItemId`); only the rest
are names of their own (`EntityKind.blueprint`). `retrieve()` fetches the
blueprints of every item or blueprint candidate into `LoreContext.blueprints`
(missions best chance first, ingredients), and a blueprint question naming
none gets `blueprintOverview`. The answer: "The Killshot Rifle blueprint can
drop from 3 missions: A Challenging Contract (Vaughn, illegal), … Crafting
takes 2 minutes 30 seconds and needs 0.06 SCU of Iron and …". A mission's
reward pool shares one drop chance across its blueprints, so answers say "can
drop from" and show the pool's chance, never a derived per-blueprint odds.
"What are my blueprints?" says A.V.A doesn't know which the pilot owns yet
(Phase E) and gives the counts.

**Spoken names and groups.** Full names are exact keys; aliases are kept
apart: an item's trailing word pair and code-free name, a ship's code-free
name (`spokenCore`: maker code and part code dropped, "F7C-S Hornet Ghost Mk
II" → "hornet ghost mk ii") and every prefix of it; a mark inside the name is
optional and what follows it names the ship too (`_withoutMark`:
"Constellation Mk IV Andromeda" is also "constellation andromeda" and
"andromeda", 4.10.2's rename). An alias one entity
answers to is a nickname; one several entities of one kind answer to is a
**group** hit (`isGroupId`, `EntityIndex.groupMembers`: "hornet" ×16,
"gimbal mount" ×47) — never an arbitrary pick. A head word several type
aliases share ("repeater": laser, ballistic, distortion) is a group of all of
them, and a type or group said in the plural ("laser cannons", "repeaters")
is that type or group. "Where can I buy …" over several variants names each
one a terminal trades, cheapest first, at its cheapest place
(`_variantsWhereToBuy`, from `ShopListing.itemId`), never every variant's
stats. A group question gets a
comparison when short, else the spread ("Across 16 Hornet variants, radar
signature runs …") and an invite to name one; "Tell me about the Hornet"
lists the variants. A real name always beats a group ("gladius" is the
Gladius). A name a ship and a part share ("Eclipse", "Guardian", "Nova") is the ship, unless the part's type follows it ("Eclipse power plant") or it goes "on my …" (`_shipOrPart`). A stat that is also an entity's name ("armor", "hydrogen fuel" are
commodities) is the stat when the question names something else
(`QuestionParser`). **Ordinary English is never a misspelt name**
(`everyday_words.dart`): the fuzzy pass skips a single everyday word, and a
longer window opening on a talk verb ("get rich"), since "make money" once
answered about Maze; a name said right still matches. A word that means a
whole sort of thing ("armor", "rifle", `_categoryWords`) means an item
literally named that only with its type after it ("the ARMOR shield").
`tool/lore/audit_corpus.dart` checks every entity's
spoken forms against the real index.

**Routing lives in `CommandRunner` (`app_providers.dart`), not a separate
pipeline.** `routeUtterance` (`lib/game/domain/lore/utterance_router.dart`)
decides, in order: a pending clarification always wins; a question-shaped
utterance with lore on goes to lore regardless of whether commands are
enabled; otherwise an enabled command is tried first, and only a
`parseFailed`/`lowConfidence` outcome with lore on and an entity hit gets a
second look as lore (`shouldFallbackToLore`) — a misheard question doesn't
silently die as a failed command, but a real failed command never becomes a
chat reply either. `commandRunnerProvider`'s state is `UtteranceOutcome`
(`CommandRan` / `LoreReplied` / `Ignored`), not a bare `CommandResult?`.
`runLore()` is lore's typed-input path — bypasses the call-word gate since a
typed question is unambiguous. `CommandRunner.ask()` is what the main page's
ask field actually calls: it tries the normal call-word-gated `_run()` first,
and only drops to `runLore()` when the text isn't addressed — so "AVA, ..."
still runs the full command/lore pipeline, a bare question goes straight to
lore when it's on, and dev command-grammar testing still works unprefixed
commands aside. Every lore turn logs via `ConsoleLog.loreReply` (its own
`LogKind`, not `commandRun`) and is an `AvaAnswer` balloon in the chat (see
"Main page" below). **DETAILS is one modal everywhere** (chat, command lane,
Logs: `details_dialog.dart`, `DetailsDialog`): kind and time, the title,
badges, then the flow. `showCommandDetails` shows a command's keys and its
trace as `TraceFlow` (Mic → … → Win32 Injection, Spoken reply branching off
Intent, each step's time and share of the total, then TOTAL);
`showLoreDetails` shows the question, the answer and `LoreDetails`
(`lore_details.dart`: outcome and mode badges, "Understood as" as chips, the
timed stages as a flow with TOTAL, the draft before a polish, the
`usedFacts` lines the groundedness check verified, and the sources), straight
off the `LoreReply` already returned.

**Retrieval is scored apart from the wording, and misses are kept** (1.125.0;
plan: `docs/rag-book-review.md`). A corpus case may carry `retrieves` (names the
lookup must find among `LoreContext.candidates`): `lore_question_corpus_test.dart`
parses, resolves and retrieves it and scores `RetrievalReport`
(`retrieval_metrics.dart`: recall@k, precision@k, MRR), failing on an incomplete
non-gap case, whatever the reply says. Prose passages need the ONNX embedder, which
plain `flutter test` has not got, so `tool/lore/passage_eval.dart` scores them
(baseline and known misses: `docs/rag-book-review.md`). **"Keep a log of
questions"** (Lore card, `loreTurnLogEnabledProvider`, **default off**) appends each
lore turn (question, answer, outcome, "Understood as", facts, sources, time; never the
profile) to `<app-support>/lore/turns.jsonl` (`FileLoreTurnLog`, newest 2,000, a
rating is its own line); with it on, each answer has a "Not right" link
(`ratedTurnsProvider`). `dart run tool/lore/turn_report.dart [--promote]` rolls up
the not-found and not-right turns, the ones asked twice, and writes `gap: true`
cases into the corpus. Nothing leaves the machine.

**Conversation context: answer broadly, then narrow.** A place answer with
more places than it names (mine sites > `kMaxPlacesNamed`, terminals >
`kMaxTerminalsNamed`) gives an overview ("Iron is mined by ship in Pyro,
Stanton and Nyx, on moons and planets…") and `Answer.offer` closes it with a
fixed follow-up ("Tell me where you are and I'll point you to the closest
spots"; `LoreReply.followUp`, never polished). The session then sits in
`AwaitingLocation(optional: true)`; "closest"/"nearest" with no known place
is `AskLocation` (`optional: false`). A named place answers it
(`LocationGiven`, answered from the context already retrieved: only the
reference place changes), and the answer is ordered by `nearness`
(`lib/game/domain/lore/proximity.dart`: here / nearby / same system /
elsewhere, from the location tree; there are no coordinates, so never a
distance, and nothing outside the pilot's system is ever called "closest"; when
the pilot's system has fewer places than an answer names, the best of the
other systems fill the rest, one sentence per system, each system named before
any gets a second place so a tie can't hide one: "In Stanton: Hurston (~44%).
In Nyx: Keeger Belt (~21%)").
`LoreSession.pilotLocation` remembers where the pilot said they are ("I'm at
Lorville" is `QuestionKind.statesLocation` → `Noted`) for the app session
until replaced, and every answer it reorders names it ("Closest to Lorville:
…"). Of several places named, the one the others contain is meant ("I am on
Stanton, close to Crusader" → Crusader: `mostSpecificPlaceFirst`, applied by
`AskLore` before the parser and session take "the first place"). A pilot who
names only a system gets "In Stanton: …", never "Nothing near Stanton".
**Routing rule:** `LoreSession.claims` decides whether a pending
clarification takes an utterance. A slot ask or required location ask takes
anything; an optional offer only takes a place, a yes/no or a cancel, and any
other utterance drops it and routes normally, so "landing gear down" after an
offer still runs the command.

**Follow-ups keep the subject.** `LoreSession.lastSubject` is the last
answer's subject (the entity it named, or a ranking's top entry), kept for
`kSubjectMemory` (10 min). A question that names nothing but reads as a
follow-up (`QuestionFrame.followsUp`: every word only frames the question,
and it points back, like "its" or "then", or asks something) is re-parsed
with that subject (`QuestionParser.parse(carriedSubject:)`, frame marked
`carried`; the trace shows "carried: Aluminum (from earlier)"). "What's the
best system then?" after an aluminium answer ranks aluminium by system; "what's
the fastest ship then?" doesn't carry anything ("ship" scopes it). A pronoun
standing in for the subject ("it", "its", "them") carries it whatever else is
said, as does a place pointing back ("what do we have *there*?", "what does *this
planet* have?"; `_placePointer`: not "is there", "are there", "out there"; it
carries the place the last answer was about or relative to, `LoreSession.lastPlace`,
never the subject, which is never a place), and a place named alongside becomes
the reference. **"Only in X?"**
(`QuestionFrame.onlyIn`) is a yes/no: "No, Tungsten is also mined by ship at
L-Point Field (Type F) in Stanton (~29%). In Pyro: …" or "Yes, … only … in
Pyro: …". **The conversation remembers what it named and asked**
(`LoreSession.mentioned`, `lastQuestion`, both `kSubjectMemory`), read by
`AskLore._inConversation` before anything else: "the second one", "the last
one" (`ordinalReference`) is that entry of the last ranking, comparison or
list page; "which one is slower?", "which has more shields?" compares what
was just named; "and the Arrow?", "no, I meant the Gladius", "what about in
Nyx?" (`QuestionFrame.elliptical`: a name and only glue words) is the last
question again about what it names, or relative to the place it names
(`carriedQuestion`, "question: carried from earlier" in the trace).
**Comparisons** (`QuestionFrame.comparison`, `Comparison`): two or more
named things of one kind with a comparative ("faster", "more shields"), a
compare word ("compare", "vs", "or", "than") or a superlative
("which is the fastest, the Gladius or the Arrow?"); the names keep the
order said. `DriftLoreRepository._compared` builds one candidate per name
(a group or family hit is no comparison) and the template says "The Arrow
is faster: 1,215 m/s, against 1,193 m/s for the Gladius.", "Yes, …"/"No, …"
for "is X faster than Y?", the kind's key stats side by side when nothing
names one ("Gladius vs MISC Hull C: speed 1,193 vs 890 m/s, …"), and a
value one side lacks as "I don't have mass data for the Arrow." A general
comparison also carries `LoreReply.table` (`LoreTable`: a column per thing,
a row per stat of the kind, `_tableRows`; the best value lit where more is
better), drawn under the spoken summary by `LoreTableView`
(`chat_bubbles.dart`). Plain adjectives compare inside a "which" question
("so, which one is slow then?" → slower), and comparison words never
fuzzy-match a name (`kComparisonWords` in `EntityIndex`'s `_notAName`:
"slow" once matched the commodity Glow). "What's it
good for?" is `LoreAttribute.role` (a ship's role, else an item's class).
Small talk (thanks, greetings, "how are you", "got it", "that's all") gets
a short line back (`SmallTalkRoute`, called or not in a conversation)
instead of a failed command. **System
rankings:** a superlative with "system(s)" is a place ranking at
`PlaceLevel.system`: mine sites (or, with a trading verb, terminals) grouped
by star system, each by its best site ("Best systems to mine Aluminum:
Stanton (up to ~44% at Hurston, 11 sites), Nyx (~21% at Keeger Belt) and
Pyro (~15% at Terminus Belt)").

**UI lives in two places, not one dedicated screen.** The Lore card is in the
per-game Configuration dialog
(`lib/game/presentation/screens/lore_config_view.dart`, it's
Star-Citizen-specific, not app-level): the on/off toggle, three questions to
try (plain text, not buttons; `loreExample*` strings, each a question the
corpus test asks) and one **game data box** that says what is installed or
what is new ("Prices from today · checked 5 min ago"), under the **"Keep game
data up to date"** switch (on by default), with one button: "Check now",
"Download" when the switch is off and there is something newer, a progress
bar while it downloads; "Restore previous version" is in its menu, shown only
when there is one. The version shows short (`shortGameVersion`: "4.10.3");
`corpusMetaProvider` reads the database, so it shows with lore off too. The
ask field and every reply live on the main page's chat (below).

**Pilot profile: A.V.A learns the pilot's progress.** "I bought a Gladius",
"I mined 32 SCU of Quantainium", "I put two Panther Repeaters on my Arrow",
"I got the Killshot Rifle blueprint" are read by `parseProfileStatement`
(`lib/game/domain/profile/profile_statement.dart`: first person, done or
held; a wish or plan, "I want…", "I'll…", is nothing; a group like
"Hornet" or a name A.V.A can't place is asked back, never stored) and
`LearnFromPilot` (`usecases/learn_from_pilot.dart`) records the change and
says back exactly what it noted ("Noted: 32 SCU of Quantainium, 64 SCU in
total."). A fit goes where a part of the same type is (`choosePorts`: never
the gimbal above a slot that takes it). **Spoken, a statement needs the call
word** (talk on comms must never change the profile); typed never does.
`CommandRunner._handleProfile` runs before routing, so a statement is never
a command or an answer to a pending ask. Every change is recorded
(`ProfileChanges`: each touched row before and after) and undone by "scratch
that" or the chat's Undo (`LearnedFact` balloon); an undo that would lose a
later change to the same row is refused. Questions about the pilot's own
things ("what ships do I own?", "what's on my Gladius?", "how much
Quantainium do I have?", a ship asked about itself) are
`ProfileQuestions`; "where can I sell my Quantainium?" is the lore answer
plus what their cargo would fetch. **Storage** is its own Drift database,
`<app-support>/pilot/pilot.sqlite` (`PilotDatabase`): unlike the corpus it
is migrated, never rebuilt; rows keep the corpus id and the name it had, and
carry uuids and timestamps for a later login sync (`PilotProfileRepository`
is the seam). Where the pilot is stays session memory (`LoreSession`).

**Hangar** (`lib/game/presentation/screens/hangar/`, `HangarView`): the
profile as a main page section (`HomeSection.hangar`, from the dock, see
"Main page" below), full height; the ask field and the conversation are on
the Assistant only (A.V.A's reply to a statement is in the chat, and shows
over the Hangar as a `ReplyToast`).
Sections: Ships (the loadout editor), Cargo (with what a terminal pays),
Items, Blueprints (search any, see drops and ingredients, add or remove),
History (every change, Undo on each). Every tab watches the profile, so a
statement said aloud shows at once, and a hand edit is a `ChangeSource.manual`
change, undoable like any other. **One loadout rule for everything:**
`resolveLoadout` (`lib/game/domain/loadout/loadout.dart`) gives a ship's
ports as the pilot has it: a fitted part replaces its port's whole stock
subtree, and a swapped mount brings its own ports (`itemPorts`, paths put
under the mount's) with what they ship with; the editor, `LearnFromPilot`'s
fits and "what's on my Gladius?" all read it. Fitting a new part drops the
pilot's parts under the old one (`FitParts`), `ClearFittings` is back to
stock. The Hangar's top bar (nav design 6) holds the sections as an icon strip on the right (`_SectionStrip`: the open one a filled pill with its name and what it holds, the others icons naming themselves on hover, History set apart) and on the left a picker that follows the section: on Ships the `ShipSwitcher` (the open ship's photo, name and "1 of 2"; a tap lists every ship and "Add a ship"), on Cargo and Items the `PlaceSwitcher` (`hangar_places.dart`, `hangarPlaceProvider`: All locations, each place with what is kept there, No location when something is kept nowhere said, "Add a location" from the corpus places with storage, `kStorageLocationKinds`: landing zones, stations, outposts; Remove for an empty place), on Blueprints and History just the title. Cargo and items are kept per place (pilot.sqlite schema 4: `StorageLocations`, and `InventoryItems` keyed by item and place, '' for none; `AddPlace`/`RemovePlace`, refused while the place holds anything); the two sections show the picked place and add to it, and "I lost my rifle" takes it from wherever it is kept. The Ships tab is full width (design C): the
editor (`ShipEditor`): a banner (the ship's photo on the right at its own pixel width at most, never scaled up (`shipPhotoProvider` reads its size from the file header), covering the height and fading in from the left; its maker and role from `HangarCatalog.shipInfo`, name, inline
nickname, spec chips (crew, cargo, SCM, quantum, hull, insurance) and Reset to stock / Remove) over its parts **grouped by type** (`groupSlots`/`PartGroup`:
weapons, turrets by the API's turret categories, missiles, shields, power,
coolers, quantum, radar, mining/salvage/tractor, countermeasures/EMP,
other; a top-level port's group holds the slots under it) in as many
columns as fit (`_GroupColumns`, shortest column first; a part holding others, a rack or a turret, is an accent-tinted header and the rows under it, or down a plain list, are striped every other row: `_rowLooks`), and on the right
the readout and the power pips (`ShipReadout`, `PowerPipsCard`); under
`kEditorSideBySide` (1040) wide they go above the parts and everything
scrolls as one. Only ports that take a part type pilots swap show
(`kSwappablePartTypes`: no screens, seats, fuses or paints; a paint port
takes all ~980 paints). The picker (`HangarCatalog.partsFor`) lists the
listed parts whose type, sub type and size fit (`PortSpec.accepts`: **a
ship gun takes its port's own size only**, a mount is built for one gun
size, so an S3 gimbal never holds an S2), with a headline stat and the
cheapest terminal price, and CRAFTABLE on a part a blueprint makes with a quality curve ("Craftable only" filters to them; a stock part with no blueprint, like the Shiv's guns, has no quality chip).

**Loadout simulation** (`simulateLoadout`,
`lib/game/domain/loadout/loadout_simulator.dart`; model, sources and known
misses in `docs/loadout-simulation.md`): the editor's stats panel (power,
cooling, EM, IR, pilot DPS, missiles, shields, quantum) for the ship as the
pilot has it, in shields or quantum mode, with power pips (session state,
`pipsProvider`). At full power the rules are ScDataDumper's, the code behind
the API's published stock totals (multi-plant power, the weapon pool cap,
shields up to the shield pool, the quantum drive counted as heat, a part's
draw as heat for radars and life support, EM per segment, IR by cooling
share), so a stock ship simulates to the wiki's numbers:
`tool/lore/sim_check.dart` checks all 290 (282-290 per power, cooling, EM and
IR stat; Javelin and the Idris hold parts the item list lacks). The one
deliberate difference: quantum-mode EM prices the power plant at the power
drawn in that mode. Pips scale a part's draw, EM and coolant linearly between (the weapons column is the ship's weapon pool in whole pips; a radar's aim assist grows with its pips, as erkul.games shows; EM and cooling still differ from Erkul, see `docs/loadout-simulation.md`)
its least and most, and its output by its `power_ranges` modifier. A miss is
documented, never tuned away. **The Hangar keeps pips within the plant**
(`power_budget.dart`, `simulateWithinPlant`, used by `loadoutStatsProvider`;
`simulateLoadout` itself and `sim_check` stay at the stock totals'
every-part-at-its-most): every draw gets its least, the rest of the plant's
output goes round one segment at a time; once the pilot sets a pip the whole
spread is kept as set (freeing a pip leaves it free), and a tap past the free
segments is cut there and says so. "Rebalance" forgets the hand-set pips. Under its least a part is off (`PowerUse.off`: no draw, heat, signature or output): a pip below it, or a tap on the column's icon, which switches it back on as it was. The
pips show as the game's power screen, in its order (weapons, thrusters: the flight controller's draw, shields, quantum, radar, life support, coolers, then a specialized ship's parts; `_pipRank`; "Rebalance" always shown): the plant's segments, then a vertical
column per draw (salvage heads, tractor beams and mining lasers included, any
part with a draw) with its part's icon under it, dimmed below its least,
dashed past what's free; hovering one names it in a `HoverToast` (`lib/presentation/widgets/`, the command lane's too). The readout ("As fitted") shows IR, EM and CS on one line (compact, "7.8k"), cooling and aim assist as bars (aim assist against the strongest radar in the game, `kAimAssistBarScale`), then
cooling in use (past 100% when the heat outruns it; with every cooler off, the heat against what they make with every pip on, `coolingCapacity`, marked "coolers off"; "∞%" only with no cooler at all), EM, IR, CS (the ship's largest of its three
`cross_section` values: `LoadoutStats.crossSection`), the radar's aim assist
(`Measure.aimAssistMin/Max`, from each radar's `radar.aim_assist`; the
strongest radar's), then shields and quantum side by side (`_ModeBox`: HP and regen, Mm/s and spool; the one the power mode runs is tinted, shields read Off in quantum travel); the Damage card (`DamageCard`, design B) every gun's DPS or one volley (Burst), split between the pilot's guns and the crew's turrets (`LoadoutStats.crewDps`/`crewGuns`; slaved turrets are the pilot's) on a share bar, then missiles and bombs fired at once (no bomb row without bombs; bomb damage isn't in the API's item data, so a bomb shows a dash); a value the corpus lacks is a
dash, "not in the data yet". **Crafted quality** (`part_quality.dart`): a
part a blueprint makes can be marked crafted at a quality 1-1000 (the chip on
its row, a quality bar and "Q 500", "Stock" when bought, `QualityChip`/`QualityDialog`, `hangar_quality.dart`; saved as
`SetPartQuality` in `pilot.sqlite`'s `PartQualities`, schema 3, kept with the
part it was set for: a new part in that port, back to stock or the ship
removed drops it). The curve is the game's own, from each ship-part
blueprint's detail (`tiers[0].requirements` groups, `Measure.qualityModifiers` on the
blueprint, fetched by stage 1 for `kQualityPartTypes`): per group,
piecewise-linear factors (most: x0.85 at 0, x1 at 500, x1.15 at 1000;
guns x0.9-1.1); groups on one stat multiply; `kQualityProperties` maps a
property (`weapon_damage`, `itemresource_coolantgeneration`,
`shield_maxhealth`, `radar_maxaimassistdistance`, …) to the measures it
scales, and the simulator scales that port's stats (`partFactors`).

**Loadout tab** (`lib/game/presentation/screens/loadout/`, `LoadoutView`):
a main page section (`HomeSection.loadout`, full height like the
Hangar), the pilot's personal gear loadouts, as many as they like, stored in
`pilot.sqlite` (schema 2: `PersonalLoadouts`, `GearFittings`; one can be
`wearing`). Every edit (`AddLoadout`, `RenameLoadout`, `RemoveLoadout`,
`SetWearing`, `FitGear`, `ClearGear`) is a `ProfileChange`, so the Hangar's
History undoes it. `resolveGear` (`lib/game/domain/loadout/personal_loadout.dart`)
gives the slots: six body slots (undersuit, helmet, core, arms, legs,
backpack), then the carry slots the worn pieces' ports offer, by port name
(the API names them alike on every piece: `wep_stocked_3`, `magazine_attach_1`),
an outer piece's winning a shared name (`kWearOrder`), then each weapon's
attachment slots under it (`resolvePorts`, the ship editor's rule). The
body slots follow the game's rules, read from the worn pieces' ports
(`_bodySlot`): the undersuit's `Armor_Helmet`/`Armor_Torso`/`Armor_Arms`/
`Armor_Legs` hold those pieces (a full suit's `AttachedPart` ports or a
flight suit's missing ones make the slot `SlotBlock.covered`, "Part of the
suit"; no undersuit leaves them open), and the backpack hangs on the core's
`backpack` port, whose size range is the rule (light core 1, medium 1-2,
heavy 1-3), else the suit's, else `SlotBlock.noHolder` ("Needs a core").
Fitting a piece takes off in the same edit (one Undo) what it leaves unable to
fit (`gearMisfits`: "Venture Pack taken off: no longer fits"). The
picker offers any item that fits, the pilot's inventory first (OWNED, "Owned
only"). `simulateGear` (`gear_stats.dart`; rules in `docs/personal-loadout.md`)
adds it up: protection per body area (undersuit × piece), g-force (the pieces
add up), temperature and radiation (what every worn armor piece covers, a
stated model: the game doesn't publish its rule), pockets, weight, and each
weapon with its attachments' multipliers. Height is in no source: not shown.
**It looks like Star Citizen's character screen** (`BodyLayout`,
`body_layout.dart`, "slot ring"; the look is drawn here, original frames,
never the game's art): square cut-corner tiles (`_SlotTile`) in a ring
round the pilot: helmet, core, arms and legs beside the body, each wired
(`_WirePainter`) to the part it covers (`_hotspot`), undersuit and backpack
outside them; the weapons on the other side, each a wide numbered tile with
its DPS, rpm and range and its attachment tiles under it; below, the
carried belt (utility, throwables, consumables, spare magazines) as small
tiles and a panel with protection gauges per area and the totals. The
figure is the drawn pilot (`BodyFigurePainter`,
`body_figure.dart`: the pilot drawing `assets/game/figure/pilot.png`, cut
out of `tool/figure/pilot_source.png` by `flutter test
tool/figure/cut_pilot.dart` (the author's own art, see the folder's
CREDITS.md), with hand-fitted head/torso/arms/legs outlines over it that
are both what's tinted and what a tap hits; the tint maps the suit's black
toward the accent and keeps its white linework; `bodyAreaOutline` lets the
glyph preview draw them over the picture to check the fit) tinted by damage
reduction. Type is Rajdhani with Share Tech Mono numbers (bundled, OFL),
this tab only. The canvas has fixed coordinates scaled down as a whole
(`FittedBox`). A tile or the figure's part opens the picker (`pickGear`,
shared with the list); hovering a tile lights its part and wire, hovering
the body lights the tile. It is the only view (the grouped list and its
stats panel were removed in 1.63.0): `GearEditor` puts the header over it
and scales it (`loadoutScale`) to fit the rest of the tab whole, but never
below `kMinLoadoutScale` (0.85) unless the width forces it: a short window
scrolls vertically instead of shrinking the tiles. It sits on a glow that
fades from the centre to the tab's edges. Each weapon tile carries its
handling (spread, zoom, recoil) under its DPS, rpm and range. Oxygen pens
are "Pen N" with the pen icon. The belt (CARRIED) is grouped like the
game's: Magazines (incl. the few `magAttach_N` pouches), Utility (utility
and gadget slots, "Gadget N"), Throwables, Medical, each with a filled/total
count; magazine and grenade tiles show just their number.

**Settings and Configuration** open with `showSectionedDialog`
(`sectioned_dialog.dart`): the app behind blurs (`kDialogBackdropSigma`) as the
dialog fades in. The close button floats over the section, whose top MediaQuery
padding is `kDialogHeaderHeight`, so a section pads its own content by it. A
section that scrolls wraps its list in `SoftScrollEdges`
(`soft_scroll_edges.dart`): a 28 px strip at each end, a growing blur under a
light tint of the panel's colour, shown only while there is more that way (the
chat and the command lane too; a reversed list works). **Every blur that grows
is a `GradientBlur`** (`gradient_blur.dart`: three overlapping blurs, each
masked by an eased gradient drawn `dstIn` inside its own backdrop layer), never
stacked bands of `BackdropFilter`: each band blurs alone, so its edge shows
(measured: 48 levels from one row to the next, against 6;
`gradient_blur_test`).

**Scrolling** (`smooth_scroll.dart`): Flutter jumps a whole mouse-wheel notch in
one frame, so every vertical list is wrapped in its own `SmoothScroll` (or uses
a `SmoothScrollController` when it needs a controller): the wheel glides
(`kWheelGlide`), quick notches add up, and a touchpad, the scrollbar, a fine
wheel and reduced motion stay direct. A list whose content reaches its right
edge leaves `kScrollbarGutter` there for the scrollbar.

**Only real buttons ripple** (`AvaTheme.build`: `NoSplash` and a transparent
`highlightColor` for everything, `InkRipple` in the button themes;
`press_effects_test`): an ink fill ignores the rounded shape drawn over it and
flashes as a square. Rows, cards, chips and menu items that open or pick
something keep their hover tint; a switch row doesn't (`hoverColor` transparent,
as in `SettingsToggleRow`: only its switch lights up). A
button that opens a menu is an `OutlinedButton` calling `showMenu`, never a
`PopupMenuButton` with a `child` (it wraps the child in its own square
`InkWell`).

**Sidebar** (`profile_sidebar.dart`, `voice_card.dart`): the collapse chevron,
the game list (each tile says "Running" / "Not running"; collapsed, a badge
does, and hovering the tile opens a **flyout** beside it, `GameFlyoutTarget`,
`game_flyout.dart`: the game's state, a row per configuration section with
where it stands ("12 on", "On", "Connected"; `liveDataDetail`) that opens the
configuration on that section (`showConfigurationDialog(section:)`,
`ConfigSection`), and "All configuration"; an `OverlayPortal`, never a
`Tooltip`, closing `kFlyoutCloseDelay` after the pointer leaves the tile and
the flyout; a new configuration section needs a row there too), the **voice
card** and Settings. The card shows what the mic is
doing (`micStateOf`) beside a round button that turns listening on and off,
and one health line ("All systems ready", or "Basic command matching" with Fix
when the intent model didn't load). What stops A.V.A hearing (mic blocked, no
mic, no speech model) replaces the card with the reason and its way out ("Try
again" / "Fix"). Under 150 px (the collapsed rail) it is the button alone. The
card always watches `voicePipelineProvider`: that keeps the pipeline alive.

**Main page: sections over a dock.** `TacticalPanel` is the open section
(`homeSectionProvider`, `HomeSection`) over `SectionDock` (`section_dock.dart`), a
HUD rail floating over the section: a carousel of circles on a thin glowing
line. The open section is always the big circle, in the middle, the others
smaller beside it, two on each side (`carouselSlot`: the order Hangar · Assistant · Live · Loadout ·
Logs wraps round, so a click brings that section to the big circle); a hovered
circle names itself under it, the open one never does (`_RailItem`). The
Assistant has no border: it is `AvaVoiceBars.ring` (the voice bars round a
circle, reacting to the voice on every section, still ticks at rest so an
idle window presents no frames) round a mic, lit from the bars outward when
open. The section runs on under the whole dock
and shows through it, blurred more toward the foot (`GradientBlur`, under a
light tint). The dock's height is the sections' bottom
MediaQuery padding, and every section's scroll view ends that far up (the
Loadout scales to the room above it), so nothing rests under it; the Assistant's ask field stays clear. The mic state
is the sidebar's alone (see "Sidebar"). The **Assistant** (`AssistantSection`) holds the wordmark
over `_AssistantBody`: the **command lane** (`CommandLane`, `command_lane.dart`)
on the left, its own scrolling list of `CommandStripCard`s, newest at the
bottom, on a thin timeline with a status-coloured dot per card; and the
conversation as a **timeline** (`ChatView(timeline: true, showCommands:
false)`: time and a dot in a left gutter, the pilot's balloons right, A.V.A's
left under its name in the AVA font, `InChatTimeline`) with `AskField` under
it, centred at most 920 wide. The ask field is a capsule (design B): a spark
mark, the field, and `AskSendButton` inside it on the right (a dim ring while
there's nothing to send, accent-filled once there is, a spinner while a turn
runs); the capsule's border lights in the accent on focus. It sits in its
own row under the lane and the chat, always centred on the panel (over the
dock's mic). Narrower, the chat moves beside the lane (the field stays centred);
narrower still there is no lane and commands are back in the chat as balloons.
A strip card: a status-coloured edge, what ran (a short title for what was asked: `commandTitle`, from `IntentSpec.asked` and `short`, "Request landing" or "Request take-off" for the one ATC binding) and the time, the keycaps on their own line, no status words (the edge and the track say how it went; the reason is in DETAILS),
the pipeline as a track of
segments (`StageTrack`: hovering one pops a toast, an `OverlayPortal`, never a
`Tooltip`, with the stage and what it did) and DETAILS (the DETAILS modal).
There is no compact view (removed in 1.68.0). The **Logs** (`ConsoleLogView`)
show the log as turns (`groupLogTurns`: a command or lore reply takes the
pipeline lines logged before it within `kLogTurnWindow`; anything else stands
alone) on a timeline (time and a status dot in a gutter, a kind badge, the
summary and its status, the time it took, DETAILS), filtered (all, commands,
questions, errors) and searched from the bar on top; a row opens its lines in
place; Verbose adds the operational chatter. The Hangar, the
Loadout and the Logs have no wordmark. Over those three, A.V.A's newest
reply shows for `kReplyToastTime` as one short line in a bubble pointing down at the dock's mic (`ReplyToast`, `shortReply`: an answer's first sentence, a command's spoken reply from its trace, else what ran or why not; only what arrives while it is
open, never the pilot's own words; a tap opens the Assistant), so a spoken
"Noted: …" and its Undo are seen in place. New chat balloons and command-lane cards arrive with motion (`Arrival`, `lib/presentation/widgets/arrival.dart`: a slide up and fade in, only for a message under `kArrivalWindow` old; A.V.A's own replies first show three pulsing dots for `kThinkingTime`, 650 ms, in the chat and the dock bubble alike, and a new command card lights its pipeline stages one after another (`StageTrack`'s `at`); all of it stops once arrived, so an idle window still draws no frames, and none of it runs with the system's reduced motion). The chat is `chatLogProvider`
(`lib/presentation/providers/chat_providers.dart`, session memory, newest
200): `PilotMessage` (typed text shows the moment it's sent; spoken text only
once its call word matched, so background speech never enters the chat),
`AvaAnswer` (every lore/help reply, asks and offers included; **a long one
folds** at `kReplyCapLines` (8) under a fade with a cyan SEE MORE / SEE LESS in
DETAILS' look, `CappedReply` in `chat_bubbles.dart`: only when it runs more than
`kReplyCapSlackLines` (2) lines past the cap, measured with `TextPainter` at the
balloon's width, so a reply a line or two over is shown whole; the table of a
comparison stays under its folded summary; Play still says all of it),
`CommandFeedback`
(one per command attempt: executed, withheld, failed or ignored, with keycaps,
the S·I·K·J·R timeline and DETAILS; it replaced the old last-command card) and
`AvaNote` (a silence explained: no call word with lore off, no corpus, a
pending ask still unanswered). A note about lore says the actual cause
(`gameDataAvailabilityProvider`, `game_data_providers.dart`: lore off, data
missing and why the last try failed, checking, downloading, needs a newer
A.V.A, ready) and offers the fix: "Turn on", or "Get the game data" / "Try
again" (`CorpusUpdateController.getGameData`: check and install in one
press). Only the newest such note is live; an older one keeps the cause it
was posted with. `CommandRunner` feeds it next to each console
call. The same words twice within `kUtteranceRepeatWindow` are one balloon,
the window the runner's dedupe uses. **No `Tooltip` inside a balloon** (or
any list item): on Windows a tooltip in a scrolling list makes the
accessibility bridge reject semantics updates ("Failed to update ui::AXTree …
will not be in the tree", flutter/flutter#182444; measured 420 in 12 s of
hovering), so hover detail is drawn in place (the S·I·K·J·R dots show their
stage beside them); `chat_view_test` guards it.

**Lore replies are English only for now** (decided 2026-09-26):
`replyLanguageProvider` is fixed to `en-US`, and the Voice settings cards
for the LLM tier and the reply language were removed, so no answer ever
starts `llama-server`. The engine below is kept, dormant and tested: to
bring languages back, restore those two cards (git history, 1.45.3) and let
`replyLanguageProvider` read `SettingsStore.replyLanguage` again.

**Generation is a tiered, optional download** (dormant while replies are
English only, see above), exactly the
`InstallLeading`/`InstallProgressRow` pattern already used for STT/TTS models:
`LoreModel.fast` (Qwen3-0.6B-Q4_K_M, default) or `.quality` (Qwen3-1.7B-Q4_K_M),
same family so the prompt builder never branches on tier, just context size.
Smaller models were measured and rejected (2026-09-26, `eval_lore`, 4
threads, 37 polish calls; Qwen3-0.6B-Q4_K_M: 2.33 CPU-s per polish, 9
rejected): Gemma 3 270M (Q8_0 empty, Q4_0 rambles to the token cap: 37/37
rejected, and its sliding-window attention defeats `cache_prompt`, so every
call re-reads ~330 prompt tokens), SmolLM2-360M (29/37 rejected, English
only), Qwen3-0.6B-Q4_0 (2.31 CPU-s: no faster). Below 0.6B the rewording
falls apart before the CPU drops.
`LlamaServerManager` (mirrors `WhisperServerManager`) spawns `llama-server`
lazily — only when a question actually needs it — and is hooked into
`main.dart`'s `_killEngines`. **The LLM only rewords, it never answers.** The
lore path is: hear → question → understand (`QuestionParser` + `EntityIndex`)
→ find data (`DriftLoreRepository`) → build the response
(`LoreSession.decide` + `TemplateLoreSynthesizer`, a correct, concise draft:
grouped loadouts, grouped thousands) → translate, for a non-English reply
language only (`LlmLorePolisher`) → reply. **An English reply is the draft,
with no LLM** (`LazyLlmSynthesizer`, `lib/game/data/lore/`): an English
question never starts `llama-server`. Rewording English was measured not to
pay for its CPU (2026-09-26, `eval_lore`: of 37 rewordings 9 rejected, 13
identical to the draft, 3 only spelled out units, ~2.3 CPU-seconds each).
`eval_lore` still drives the polisher directly, English included, to measure
it. The polisher sends only QUESTION + DRAFT (`LorePromptBuilder`, system prompt
byte-identical per language so `cache_prompt` hits) and asks for plain text —
**no JSON-schema grammar**: llama-server rejects a grammar-constrained request
to Qwen3 with thinking disabled (HTTP 400, "empty grammar stack after
accepting piece: <think>"). The polished text replaces the draft only if it
passes `polishRejection`: no number the draft lacks, every number of the
draft's first sentence kept *with its count* (a three-way tie stays a tie),
no capitalized name the draft/question never used, no echoed question, no
em dash, at most 1.5x the draft (1.8x for a non-English reply language).
Hedges, asks, teaches, not-founds and answers ordered around the pilot's
place ("Closest to … Elsewhere in …": the tiers are the meaning, and the
0.6B model flattened them into "iron is near Stanton") are never polished.
Any failure → the
draft is the reply (`LoreReplyMode.template`); a kept polish is
`LoreReplyMode.polished` with `LoreReply.draft` shown under it in the trace.
`LazyLlmSynthesizer` never blocks a question on a cold server start: a
non-English question while the server isn't ready gets the English draft for
that turn while the server warms up for the next one. `tool/lore/eval_lore.dart` runs the question corpus
through all of it with the installed model (see Commands).

**Every lore turn is timed by stage.** `LoreReply.stages` (`TraceStep`s from
`lib/core/trace/command_trace.dart`) records resolve names, understand,
candidates, embed question, vector search, places, decide, draft and polish
(with llama-server's own token timings, and a skipped or rejected polish
too); `latency` is the whole turn. The trace dialog shows it as "Time by
stage" and every turn logs a one-line summary. `CommandRunner` resolves an
utterance's names once (routing needs them) and hands the hits and that
timing to `AskLore`. Measured (i9-12900K, Qwen3-0.6B): everything but the
polish is under ~15 ms a turn; the polish is ~0.6 s of llama-server, which
is why `llamaThreads()` is capped at 4 (12 threads kept ~12 cores busy for
~5% less time).

**Game data updates itself** (1.105.0; `lib/game/data/lore/sync/`, plan:
`docs/corpus-auto-update-plan.md`). The app reads static files from the
product site's `data/` (`kCorpusUpdateBase`) and nothing else; the wiki, UEX
and the rest are corpus-*builder* dependencies (`tool/lore/fetch_sources.dart`)
the shipped app never touches. `index.json` (written by
`tool/lore/assemble_site_data.dart` in `pages.yml`) lists three files, each
named by its own hash and compressed: the game half, the prices and the
**articles** (`splitOnlineHalf`: the online half's texts in a file of their
own, the same bytes until an article changes, so a day's update is the prices
alone, ~1.2 MB). `planSync` picks what is newer and readable,
`CorpusFetcher` downloads it (resumes, size cap, both hashes),
`CorpusSync.verify` opens it the way the app does on an isolate and asks it
something, and `CorpusStore.use` switches by one atomic write of
`universe/installed.json`. **A file in use is never changed, moved or
renamed**: names carry the content's hash, so a crash anywhere leaves the old
set in use. One that doesn't open is `rejected`, never fetched again, and the
rest of the update goes in without it. `CorpusUpdateController`
(`corpus_update_providers.dart`) decides when: `start()` (from `main`, so
never in a test or tool) checks at once with no data, else after 20 s, then
every 6 h (`nextCheck` after failures); an update that came by itself waits for
45 s without a question (`QuestionActivity`), a pressed one only for the turn
that is running, and the old database stays open 30 s more
(`RetiredDatabases`) for a list still reading it. A question asked with no data
is kept for `kQuestionWaits` (2 min) and answered when it lands
(`CommandRunner.gameDataArrived`); a new game version is one silent chat line
(`GameDataUpdatedNote`), new prices none. The switch off means the site is
asked only when a button is pressed. "Restore previous version" goes back to
the game file before and rejects the one it left. `universeDbProvider`
failing to open what is installed (a damaged disk) drops it and fetches again.
Pictures come from links: `EntityImages` stores each ship's,
item's and commodity's image **link** (starcitizen.tools, credit
`kImageAttribution`), never the bytes (see "Images" in
`docs/lore-corpus-sources.md`). **Pictures are off for good** (decided
2026-10-17, 1.63.0): `showPicturesProvider` is fixed to false and the
Lore card's "Show pictures" toggle is gone, so nothing is fetched and every
entity shows its icon, **except ships** (1.71.0, the Hangar's redesign):
`shipPicturesProvider` is on, so a ship's photo is fetched once and shown in
the Hangar. The pieces stay so they can come back: with pictures
on, the Hangar and the Loadout fetch each picture once over https into
`<app-support>/images/` (`DiskImageCache`, `lib/core/net/`;
`SettingsStore.showPictures` still holds the old choice) and read the file
from then on. The icon (an item's type: `itemGlyphOf`, `lib/game/domain/lore/item_glyph.dart`, from its kind, type and weapon line, drawn from the bundled SVGs in `assets/game/glyphs/`: the personal-gear ones (armor, personal weapons, attachments, belt items) are our own silhouettes written by `tool/glyphs/draw_gear_glyphs.dart`, except helmet, core, arms, legs (from the Loadout figure's drawing; arms is the left arm and its mirror, a frontal pair), multi-tool and undersuit (from the author's own drawings in `tool/figure/`), PNGs that `tool/figure/cut_pilot.dart` cuts (`ItemGlyphIcon` tints either kind; `tool/figure/grid.dart` shows a source region with a pixel grid for reading cut outlines off) (preview: `flutter test tool/glyphs/preview_glyphs.dart` → `reports/glyph_preview.png`), the ship parts Star Citizen's own icons (the wiki's "Star Citizen icons" set, Cloud Imperium's, fan content: pips, part groups, the readout's EM/IR/CS in `assets/game/icons/sig_*.svg`), the rest game-icons.net, CC BY 3.0, authors in its CREDITS.md; any other entity its kind's), and no
layout ever waits on the network. **Credits:** the API states no
data license (nothing here is CC BY-SA); the game data and text are Cloud
Imperium's, used as non-commercial fan content. A reply's `sources` credit
what it used (`corpus_manifest.dart`: game data, Galactapedia, in-game text,
UEX prices, Strata), and `LoreChunks.license` says whether a chunk is our line
(`game-data`) or Cloud Imperium's words (`cig-text`). **The Windows installer bundles a seed copy**: `tool/release.sh
windows` copies the two halves in `build/corpus` (the published ones in CI)
into the Release folder next to `ava.exe`, where the app reads them **in
place** until it has downloaded newer ones. `locateUniverse` looks for each
file in that order: what `installed.json` names, a half put in
`<app-support>/universe/` by hand (`refresh_corpus.ps1 -Install`, which deletes
`installed.json` so its build is the one read), the one beside `ava.exe`. The schema version is read from the SQLite header
(`user_version`) before opening; a mismatch is `CorpusState.outdated`, shown
in the Lore card, never opened or migrated.

**Up to three files, one database** (`universe_open.dart`). The corpus is
`game-<channel>.sqlite` (what the game's files describe) and `online.sqlite`
(shops and prices, mining spots, picture links, articles), built, gated and
versioned apart (`UniverseDatabase.tablesOf`, `kGameSchemaVersion`,
`kOnlineSchemaVersion`); downloaded, the online half's texts are
`articles.sqlite` apart. `locateUniverse` picks them when installed, else an
earlier version's single `universe.sqlite` (schema 9; the site serves one until
phase 6, for A.V.A before 1.105);
`openUniverse` opens the game half **read-only**, attaches the others and
puts a temporary view over the two tables both hold (`locations`,
`lore_chunks`), so every query above it is unchanged: the question corpus
answers word for word the same from one, two or three files (tested). With no
online half its tables are empty and a gap in prices or places says "yet"
(`LoreContext.onlineData`). `GameIds` holds the game's own uuid and class name
per entity: how outside data finds our rows. **Our ids never change**
(`pilot.sqlite` keeps them; the gate stops on one that changes meaning), and no
chunk text names a price (a price would mean embedding it again daily).
Prices come from UEX's bulk feeds (`uex_source.dart`), matched by uuid, then
exact name, never fuzzy.

**A source's odd value costs that value, not the build** (1.125.8,
`ingest/field_log.dart`). Stage 1 reads every optional field through `RowFields`
(`text`, `number`, `flag`, `maps`, `at`…), never a cast: a wrong type is left out,
counted and named in `report.md`, and the gate stops only when a field broke
widely (`unreadableFindings`: over 1%) or far fewer rows of a kind have it than in
the last good build (`fillFindings`). Ids stay strict (`_id` throws). A list
shorter than the total the wiki states is read again in pages of another size
(`_fetchAllPages`): its pages can repeat one row and skip another. A price
build is stopped only by a corpus question it newly broke (`questionFindings`),
never by one the published game half can't answer yet.

**One stat table.** Every numeric/text stat is an `EntityAttributes` row
keyed by `Measure` (`lib/game/domain/lore/measure.dart`) — no JSON blobs;
`LoreAttribute.measures`/`format` turn them into the fact strings answers use,
and `rankMeasure` is the sort key for ranking questions. It covers weapons,
shields, power plants, coolers, quantum drives, missiles, ships (flight,
agility, fuel, quantum, armor, insurance, mass) and minerals; a phrase two
stats share ("damage": a gun's DPS, a missile's damage) is resolved by
`kAlternativeAttributes` to whichever the entity has. `ShopInventory` prices
items, commodities and ships (buy, sell, rent); `QuestionFrame.priceSide`
says which the question asked, and price answers name places ("Lorville in
Stanton"), cheapest first. Stage 1 (`fetch_sources.dart`) runs
`enforceCorpusIntegrity` before writing: stub loadout rows are dropped and
counted, any other dangling reference fails the build. Schema, every stat's
source field, and integrity policy: `docs/lore-corpus-sources.md` ("Data
model").

**Every wiki item, and ports** (schema 8). Stage 1 takes the whole `/items`
list (~12,300 rows; `itemKindOf` in `corpus_manifest.dart` maps each API type
to an `ItemKind`, an unknown one to `other` and the log). A ship part with no
description but a `resource_network` or an `armor` block (the hull armor's
signal multipliers) is kept **unlisted** (`Items.listed`): simulator data,
never a name, a chunk or a ranking's answer. A cosmetic
colour variant (`kCosmeticItemKindNames`, `is_base_variant` false) is
exact-match only (`EntityName.fuzzy`) with no chunk; a carryable named like a
commodity is dropped (the commodity wins "where do I find Aphorite"). `Ports`/
`PortTypes` hold every port of a ship and of a ship part that holds others
(what fits, what it ships with) for the loadout editor and simulator;
`ShipLoadouts` stays the answer-facing stock summary of the same walk. A
ship's stock totals as the API computes them (`dps` with `dpsSustained`,
power/cooling segments, EM/IR per mode) are measures too: "what's the Gladius
DPS?" and the simulator's reference, as are what the simulator reads (corpus
v9): a part's draw range, generation, `power_ranges` and a plant's EM per
segment; a gun's sustained DPS; the armor's signal multipliers; a ship's power
pools (`weaponPool`, `shieldsMax`) and the turrets its pilot can slave
(`pilotTurrets`). Personal gear too (corpus v10): armor's damage and stun
reduction, g-force resistance, radiation and pockets, a personal weapon's
spread, projectile speed and falloff start, an attachment's multipliers and
zoom, each from the structured field, never the hand-written description
(its "Carrying Capacity" and "Effective Range" are often stale); armor and
personal weapons keep their ports (`kPersonalKindsWithPorts`: carry slots,
attachment slots) for the Loadout tab, and "what's the damage reduction of
the Palatino Core?" is an attribute question like any other. With ~8,000 names, `EntityIndex`'s fuzzy
pass (`FuzzyNamePool`) computes each name's phonetic key once and only looks
at names within the edit budget's length; a family-type alias ("sniper
rifle") is built only for `kFamilyAliasApiTypes` (an armor `sub_type` like
"Light" would otherwise name a family and break "light fighter").

**Found-at** (schema 9). `MineableSites` is one row per (commodity, place,
method) with `method` and `yieldPercent` columns (no more reading them back
out of the note): Strata's ship/ROC/hand mining with yields, plus the wiki
commodity detail's hand, ROC, plant and remains places (`parseFoundAt`,
`resolveFoundAt`; Strata's row wins a duplicate). `_mineSites` lists a place
once, by its richest row, and keeps its other methods in `MineSite.alsoBy`,
so "mined by ship or ROC", "can be harvested at", "found … Heading out to
collect it?" all come from `MineSite.methods`. Creature drops have no place
in any source: an honest "I don't have location data".

## Live game data (CIG's telemetry service)

Configuration dialog → **Live data** (1.109.0): off by default; the pilot
pastes the game's passphrase, stored with Windows data protection
(`SecretProtector`, `lib/core/platform/`), never logged. `telemetryProvider`
(`telemetry_providers.dart`) connects to `127.0.0.1:2942` only while something
watches it (the **Live** section, `LiveView`, or the settings page), the switch
is on and the game runs. **The section is bars, all on screen** (1.115.0,
no boxes, nothing to open): a header (name, what the pilot is doing from
`liveFocus`, the contract, the arrival countdown, hidden under fire), a banner
of problems (the game's lamps, held `kWarningHold`, plus `LiveAlert`), then
Ship beside You and Surroundings, and the Suit below. A percentage is a bar
with a mark where it turns amber; the rest are labelled values. Readings keep
their place, amber and red mean trouble only, and the limits are ours, in
`lib/game/domain/telemetry/live_focus.dart`. Flares and noise become bars
under fire, against the most seen since boarding
(`countermeasureLoadProvider`: the game never says what a ship takes).
`keepConnected`
(`lib/game/domain/telemetry/telemetry_link.dart`) retries with 1-30 s backoff,
never after a refused passphrase. `GrpcGameTelemetry` calls `TelemetryStream`
only: nothing in the app can trigger a game action. Worn armor isn't in the
service: the **Suit** section reads it from `Game.log` (`WornGearReader`,
`watchWornGear`, `wearingProvider`; same switch), keeping only the matched
facts. Spoken or typed questions about right now (`liveTopicOf`/`answerLive`,
`live_questions.dart`: anchored on the pilot, their ship or "here", so data
questions stay with lore) are answered before the profile and lore; spoken ones
need the call word. **Spoken warnings** (Live data switch, off by default):
`WarningWatch` (`spoken_warnings.dart`, pure: what is newly wrong, once until
it has been gone a while) and `WarningAnnouncer` (urgent at once, the rest
when nobody is talking), fed by `liveLinkProvider` through
`spoken_warnings_provider.dart`; each is a `LiveWarningSaid` balloon. Lines
and priorities: plan 9.7. **Each warning has its own switch** (1.117.0, Live
data card, `SpokenWarningsSection`): `WarningKind` (`warning_kinds.dart`, 15
kinds in the Ship / Self / Surroundings groups, each holding the
`WarningKey`s said alike; every key must belong to one, tested) is on until
switched off, `spokenWarningKindsProvider` keeps only the names that are off
(`SettingsStore.spokenWarningsOff`, so a kind added later is on), and
`watchForWarnings` drops a due warning whose kind is off but still feeds the
watch, so switching it on later says only what has gone wrong since. One group
is open at a time; a group's switch has a middle position for some on. **About where the pilot is
heading** (1.119.0, the "Where you are headed" kind): `DestinationGuide`
(`destination_guide.dart`, `assets/game/data/sc_destinations.json`, written by
`tool/lore/build_destinations.dart`) turns the quantum destination's name into
at most three sentences (another system, gang holder or no law or wanted in a
policed place, bad air, storms, heat or cold), said once per destination while
aligning or travelling; a name the file lacks says nothing. **Quantum trips** (1.123.0, the "Quantum trip time and arrival" kind): a trip showing over 30 s says "ETA 2 minutes to Crusader." as it starts (spoken through `spokenForm`, "ETA" letter by letter); one over 60 s also says "Arriving in 10 seconds." at 10 s left (urgent; `_readTrip`, `kTripAnnounceSeconds`, `kTripArrivalCallSeconds`, `kArrivalCallAt`). Proximity,
contract time (plan 9.7, off by default) have no switch yet: the
watch doesn't raise them. Wording the patterns miss is matched by meaning
(`LiveTopicMatcher`, the intent embedding model; only questions naming the
pilot, their ship or "here" and no ship or place, "I mean"/"I think" not counting as the pilot; cut-offs and a held-out set:
`tool/bench/live_match_bench.dart`, 10 of 13 heard, 1 of 10 wrongly taken,
2026-12-20). The ship last been in (`lastShipProvider`, memory only)
answers for it from outside, with its age, and shows dimmed on Live; and `liveLinkProvider` (watched by the main panel) keeps
the connection open for them. A variant the database lacks is named and rated as its base piece and
marked "new variant". **CIG's terms require
their licence and notices with every copy** (`lib/game/data/telemetry/proto/`):
both files are app assets, shown from Live data settings (`SdkNotice`), and
`tool/release.sh windows` copies them to `licenses/star-citizen-sdk/`. Plan:
`docs/sdk-telemetry-plan.md`.

## Persona (a voice of character for A.V.A's own replies)

Configuration dialog → **Persona** (1.120.0; its name a call word, 1.121.0): **off by default** (`personaEnabledProvider`,
`persona.enabled`), so an install behaves exactly as before until the pilot turns it on;
Thursday is the first one (`assets/game/data/persona_thursday.json`, offered by
`kPersonaCatalog`; a new persona is a new pack file and a line there, nothing else). **Thursday's tone,
for any new line:** warm, quick, confident, a touch cheeky, calm under pressure,
understated when things go wrong, and short. A plain line holds no address term
and has the same tone as an addressed one; an urgent warning is clipped (one to
three words, an order or a plain fact, no joke); a lore answer's facts are never
reworded; the written and spoken line are the same.
`PersonaPack` (`lib/game/domain/persona/persona_pack.dart`) parses and validates a pack
strictly (**every slot needs 2+ plain lines**, an `@` line is *addressed* and must hold
`{address}`, a sharp warning never addresses; a bad file throws `FormatException`);
`Persona` (`persona.dart`) picks: never the line said last for a slot, the address ("boss",
the pilot can rename it or turn it off, `personaAddressProvider`: null = the pack's, empty =
never) about one in `kAddressOneIn` (4) and never twice in a row, and a line with a
placeholder it can't fill is null, so the standard line is said. **A persona only words
what A.V.A says for herself; facts are never touched.** Where it hooks in, each falling back
to the standard text on null: command confirmations (`ReplyPicker(persona:)`; a pack's
read-backs are keyed by the first phrase of the catalogue's read-back, `readBackKeyFor`),
small talk (`_answerSmallTalk`), the pilot profile's "Noted:" lead (`Persona.noted`), spoken
warnings (`WarningAnnouncer(themed:)`), and a short one-sentence lore answer
(`CommandRunner._inPersona` → `Persona.frameLore`: a lead-in sentence or a tag in place of
the final stop, about one in three, never twice in a row; never a hedge, ask, offer, table,
list, help or small talk). **A warning's tone follows what is going on**
(`WarningTone`, `WarningWatch._toneOf`): *sharp* for a missile, incoming fire or no air,
anything within `kThreatWindow` (20 s) of fire, and a critical level in flight; *concerned*
when busy (a ship flying) or serious; *calm* parked or on foot. `urgent` is delivery (cuts
in), not tone. `SpokenWarning` carries `level`, `tone` and `args` (the same facts as `line`).
The pack can tune the voice (`voice.speed` multiplier, `voice.pitch` semitones, applied in
`ConfirmationSpeaker` on top of the pilot's own sliders; the voice stays the pilot's pick;
Thursday's 1.06 / +0.4 are a first guess, to set by ear). **The persona's name is a call word while it is on** (callWords in the pack,
personaCallWordsProvider, ShipLexicon.withCallWords in shipLexiconProvider, so parseAddressedCommand,
the near-spelling match and the speech engine's hotwords all take it; off, or a pilot renaming
what it calls them, changes nothing). Not worded yet: the destination
guide's lines, "I don't have …" and undo.

## Windows installer

`installer/ava.iss` (Inno Setup 6) builds a per-user `Setup.exe` from the Flutter Release folder;
`tool/release.sh windows` first copies the three Visual C++ runtime DLLs next to `ava.exe`
(`tool/bundle_vc_runtime.ps1`, so no admin-only redistributable is needed) and then makes the zip
and the installer. `AppId` in the script is fixed for good: it is how an update finds the old
install. **The user-data folder is `%APPDATA%\com.ava\ava`, derived from `CompanyName` and
`ProductName` in `windows/runner/Runner.rc`**, and the uninstaller deletes it (models, engines,
settings; `/KEEPDATA` keeps it) **except the pilot profile** (`pilot\`): it asks "Also delete your
pilot profile?" (default No) and a silent uninstall keeps it, since it can't be downloaded
again. Change either string and the installer's `DataDir` must change
too, or the app's data moves without the uninstaller noticing. Never run a production uninstaller
on a dev machine; `tool/smoke_installer.ps1` refuses to outside CI without `-DataDir`/`-KeepData`.
