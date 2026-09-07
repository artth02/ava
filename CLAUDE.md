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

## Intent flow

`IntentCatalog` (`lib/domain/intent_catalog.dart`) is the single source of truth:
semantic action id ↔ Star Citizen binding string ↔ EN/PT keywords. It feeds the
Ollama system prompt, the offline `FakeIntentParser`, and the Tactical Core
resolver in `ExecuteVoiceCommand`.
