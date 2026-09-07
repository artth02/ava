# CLAUDE.md — A.V.A

Local voice co-pilot for Star Citizen. Flutter Desktop (Windows primary, macOS
for dev). See `README.md` for scope and the spec for ADR rationale.

## Commands

```bash
flutter pub get
dart run build_runner build          # freezed, json, drift, objectbox
flutter gen-l10n                     # lib/l10n/*.arb -> AppL10n
flutter analyze                      # must stay clean
flutter test
flutter run -d macos                 # or -d windows

tool/release.sh [macos|windows|linux|all]   # → release/<platform>/ (host-only builds)
# cross-platform bundles: push a vX.Y.Z tag → .github/workflows/release.yml
```

Regenerate codegen after touching any `@freezed` / `@JsonSerializable` /
`@DriftDatabase` / `@Entity` type. `*.freezed.dart`, `*.g.dart`,
`objectbox.g.dart`, `objectbox-model.json`, and `lib/l10n/app_localizations*`
are generated — do not hand-edit.

## Layer boundaries (Clean Architecture)

```
lib/core/         Win32 FFI, scancodes, FIFO queue, Ollama process, logging.
                  Pure Dart + dart:ffi/dart:io. No Flutter, no data/domain imports.
lib/domain/       Entities, repository interfaces, use cases. Depends on core only.
lib/data/         Repository impls: actionmaps XML parser, Ollama/fake intent
                  parsers, Drift DB, ObjectBox lore store. Implements domain.
lib/presentation/ Riverpod providers + widgets. The only layer that wires
                  concrete impls to interfaces (see providers/app_providers.dart).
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

Every command (voice **and** dev text field) must be `[call] + [command]`:
`parseAddressedCommand` (`lib/domain/command_address.dart`) needs the utterance
to open with a ship name / nickname, the generic word ("ship" · "nave"), or an
assistant name ("A.V.A" · "computer" · "AI" · …, the `assistant` list in the
JSON) — matched cross-language, accent-insensitive, small edit-distance — from
`ShipLexicon` (`assets/data/sc_ships.json`). Lead-in fillers ("hey", "ok") are
skipped; a filler that is itself a call ("ava") still counts. No call word ⇒
ignored, nothing runs. Each `IntentCatalog` action also has an on/off switch
(`enabledCommandsProvider`, persisted, **default off**, Commands tab);
`ExecuteVoiceCommand` rejects a disabled action with
`CommandOutcome.commandDisabled` before injecting.

## Intent flow

`IntentCatalog` (`lib/domain/intent_catalog.dart`) is the single source of truth:
semantic action id ↔ **CIG-canonical** binding id (`v_toggle_landing_gear`) ↔
EN/PT keywords. It feeds the Ollama system prompt (`{{ACTIONS}}` placeholder,
filled at boot), the offline `FakeIntentParser`, and the Tactical Core resolver
in `ExecuteVoiceCommand`. `default_keymap_repository_test` asserts every
`bindingId` resolves in the default keymap and is injectable.

## Keymap resolution

`MergedKeymapRepository` = `DefaultKeymapRepository` (bundled
`assets/defaults/star_citizen_keybinds.json`, keyed by CIG-canonical
actionmap/action) with the player's `actionmaps.xml` merged on top
(override-wins per action; new actions added). The player file is found by
`ActionmapsLocator` (Windows install scan + `AVA_SC_ACTIONMAPS` env override) or
picked manually in the Bindings tab (`keybindOverridePathProvider`, persisted);
`KeymapWatcher` polls it and invalidates `runtimeProvider` on change. The JSON's
canonical names are best-effort — verify against your `defaultProfile.xml`.

## Voice latency

STT path (`lib/core/audio/`): `WhisperServerManager` spawns a resident
`whisper-server` on boot (mirrors `OllamaProcessManager`); `_AutoTranscriber`
(in `listening_providers.dart`) uses it and drops to `WhisperCliTranscriber`
(one tuned `whisper-cli` process, `-t <cores>`) until it is ready. Beam width
is `1` on `tiny` (speed), `5` otherwise (`WhisperModelPref.beamSize`).
Model size (`ggml-tiny` default / `base` / `small` — best PT / `turbo` /
`auto`) and the VAD
`silenceHangover` (default 380 ms) are settings — `sttModelProvider`,
`sttHangoverProvider`; changing either rekeys `voicePipelineProvider` and
relaunches the server. Intent parsing is `FastPathIntentParser`: keyword parser
first, Ollama only when it misses / is under 0.8 confidence; Ollama is warmed at
boot.
