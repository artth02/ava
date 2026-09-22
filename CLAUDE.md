# CLAUDE.md — A.V.A

Local voice co-pilot for Star Citizen. Flutter Desktop (Windows primary, macOS
for dev). See `README.md` for scope and the spec for ADR rationale.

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

# Performance guard rails — run before/after any STT / parser / pipeline change
powershell -ExecutionPolicy Bypass -File tool/bench/make_tts_clips.ps1   # once: synthetic clips -> reports/bench_wavs
flutter test tool/bench/pipeline_bench.dart      # decode latency, WER, intent accuracy, UI stall (options: file header)
powershell -ExecutionPolicy Bypass -File tool/measure_footprint.ps1 -Seconds 60   # CPU/RAM of the running app
# accuracy corpus (runs in `flutter test`): test/fixtures/intent_corpus.json
flutter run -d windows --dart-define=AVA_FRAME_STATS=true   # prints frames/second; an idle window must read 0 fps

tool/release.sh [macos|windows|linux|all]   # → release/<platform>/ (host-only builds); windows = zip + Setup.exe (Inno Setup 6, installer/ava.iss)
powershell -ExecutionPolicy Bypass -File tool/smoke_installer.ps1 -Setup <setup.exe> -Version x.y.z -KeepData   # install/uninstall check; the real uninstaller deletes %APPDATA%\com.ava\ava
powershell -ExecutionPolicy Bypass -File tool/make_windows_icon.ps1   # app_icon.ico ← assets/branding/ava_logo.png
# cross-platform bundles: push a vX.Y.Z tag → .github/workflows/release.yml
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
  `FocusGuard`, `GlobalHotkeyHook`. Windows impls throw in their constructor off
  Windows; `app_providers.dart` selects Fake vs Windows via `Platform.isWindows`.
  Anything that must run in a test gets a Fake.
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
filler that is itself a call ("ava") still counts. No call word ⇒ ignored,
nothing runs. Each `IntentCatalog` action also has an on/off switch
(`enabledCommandsProvider`, persisted, **default off**, Commands tab);
`ExecuteVoiceCommand` rejects a disabled action with
`CommandOutcome.commandDisabled` before injecting.

## Intent flow

`IntentCatalog` (`lib/game/domain/intent_catalog.dart`) is the single source of truth:
semantic action id ↔ **CIG-canonical** binding id (`v_toggle_landing_system`) ↔
English `keywords` ↔ a terse English `reply`. Each spec's `[label, ...keywords]`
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
selected in Voice settings:

- **whisper.cpp** (`SttEngine.whisper`) — `whisperFast/Standard/Accurate`
  (`ggml-{tiny,base,small}.en`, default `Standard`). `WhisperServerManager`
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

**Mic capture is single-owner and serialized.** `RecordMicrophoneService`,
`VoiceListener` (`start`/`stop`/`pauseForPlayback`/restart), and
`VoicePipeline._apply` each run their transitions through a chained-future lock;
each opened stream carries a generation tag so an orphaned stream's `onDone`
can't trip the 3-strike restart counter. The settings meter's `MicLevelProbe`
(its own handle) only runs while continuous listening is **disabled**. Spoken
confirmations call `listener.pauseForPlayback()` / `resumeAfterPlayback()` —
capture is fully closed during TTS (the macOS output would drop it anyway, and
this kills the self-hearing path).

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
when `<app-support>/embedding/` has no model. `keyword` and (WIP) `llama` are
the other `IntentEngine` values — there is no settings UI to pick them yet, so
`embedding` is what actually runs. `FakeIntentParser`
matches each catalogue keyword by exact substring **then** edit-distance
similarity **then** phonetic key (`core/text/{edit_distance,phonetic}.dart`), so
a mis-transcription ("landing gears", "quantom drive") still resolves without
the LLM. `ShipLexicon.isCall` does the same for ship names.

## Reply voices (TTS)

Three engines behind `TtsSpeaker` (`lib/core/audio/`), chosen in Voice settings:
**Edge** (online neural, `en-US` + `en-GB` voices), **Kokoro** (offline) and the
**system** voices. The catalogue (`lib/domain/tts_voice_catalog.dart`) lists the
Edge and Kokoro voices; `sameLanguage` matches on the primary subtag, so both
English accents show wherever English is asked for, and speaking passes the voice's
own tag.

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
(`ttsSpeedProvider`, 0.5–2.0) is Kokoro-only; Edge and system ignore `speed`.

## Downloads (models and engines)

The Voice settings dropdowns — **voice source** (Kokoro), **reply voice** (Kokoro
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

## Windows installer

`installer/ava.iss` (Inno Setup 6) builds a per-user `Setup.exe` from the Flutter Release folder;
`tool/release.sh windows` first copies the three Visual C++ runtime DLLs next to `ava.exe`
(`tool/bundle_vc_runtime.ps1`, so no admin-only redistributable is needed) and then makes the zip
and the installer. `AppId` in the script is fixed for good: it is how an update finds the old
install. **The user-data folder is `%APPDATA%\com.ava\ava`, derived from `CompanyName` and
`ProductName` in `windows/runner/Runner.rc`**, and the uninstaller deletes it (models, engines,
settings; `/KEEPDATA` keeps it). Change either string and the installer's `DataDir` must change
too, or the app's data moves without the uninstaller noticing. Never run a production uninstaller
on a dev machine; `tool/smoke_installer.ps1` refuses to outside CI without `-DataDir`/`-KeepData`.
