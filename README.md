<p align="center">
  <img src="assets/branding/ava_wordmark.png" alt="A.V.A — Advanced Voice Assistant" width="427">
</p>

[![Coverage](https://img.shields.io/endpoint?url=https://gist.githubusercontent.com/artth02/6d6cd43a195b7f9a17d54235cb14a601/raw/ava-coverage.json)](https://github.com/artth02/ava/actions/workflows/ci.yml)

Open-source, zero-cost, **local** voice co-pilot for space-sim cockpits. Speak
a command in English: A.V.A transcribes it, classifies the intent, resolves it
against your keybinds, presses the key for you, and talks back.

Currently focused on **Star Citizen**, not limited to it. Everything
Star-Citizen-specific (keybinds, ship lexicon, intent catalog) lives in its
own `lib/game/` layer; the rest (speech, intent classification, TTS, key
injection) is a game-agnostic shell that could support another title later.

100% on-device by default: no cloud STT, no cloud LLM, no telemetry.

> **On anti-cheat (Star Citizen):** input automation on par with
> [VoiceAttack](https://voiceattack.com/) (which CIG explicitly permits),
> AutoHotkey, and joystick remappers. A.V.A never reads or writes game memory,
> and never attaches to the game process. It only synthesises OS-level key
> events.

## Pipeline

```mermaid
flowchart LR
    Mic["🎙️ Mic"] --> VAD["VAD\nnoise-adaptive gate\n+ hallucination filter"]
    VAD --> STT["STT\nwhisper.cpp / sherpa-onnx"]
    STT --> Intent["Intent Engine\nkeyword fast-path\nthen embedding classifier"]
    Intent --> Keymap["Keybind Resolver\nactionmaps.xml + defaults"]
    Keymap --> Inject["Win32 Key Injection\nSendInput scancodes"]
    Intent --> TTS["🔊 Spoken reply\nKokoro (offline)"]
```

The layers, runtime topology, the full command sequence and the state machines are
diagrammed in [docs/architecture.md](docs/architecture.md).

## Tech stack

| Layer | Tech |
|---|---|
| App | Flutter Desktop (Dart), Riverpod |
| STT | whisper.cpp (`whisper-server` subprocess) or sherpa-onnx (in-process ONNX Runtime FFI) |
| Noise handling | Energy-based VAD (adapts to room noise floor), Whisper no-speech scoring, caption-hallucination filter. Not classic AEC/denoising |
| Intent | Keyword/edit-distance/phonetic matcher first, then a 384-dim ONNX sentence-embedding classifier (`all-MiniLM-L6-v2`, in-process, no subprocess) |
| Input injection | Win32 `SendInput` (hardware scancodes) via `dart:ffi` |
| TTS | Kokoro-ONNX (offline, in-process) |
| Storage | Drift (SQLite) — universe DB, including lore RAG chunk embeddings stored as blobs, brute-force cosine search in Dart (no vector-DB dependency) |

## Status

- ✅ `text/voice → intent → keymap → FIFO queue → inject`, full vertical slice
- ✅ Continuous listening (VAD, whisper.cpp/sherpa-onnx, command)
- ✅ Push to talk: hold a key or a mouse side button, no "AVA" needed (Windows)
- ✅ Spoken confirmations and answers (Kokoro), voice speed, pitch and style presets
- ✅ Custom keybinds: auto-scans and watches your `actionmaps.xml`, merges over CIG defaults
- ✅ On-device embedding classifier as the default intent engine, no cloud, no local LLM daemon
- ✅ Linked voice commands: "request take off, turn on lights and turn on quantum", plus
  macros like "get ready to take off". Run in order with a short human-like pause between
  keys, a failed clause is skipped, and one combined spoken reply
- ✅ Chat with A.V.A: your messages (typed or spoken) and every reply as chat balloons:
  answers, follow-up questions, and command feedback (green when injected, yellow when
  withheld, an S·I·K·J·R pipeline timeline, a Details trace, the key(s) pressed shown
  as keycaps)
- ✅ Explore by asking for lists: "list me some blueprints", "what ships does Drake make?",
  "what can I mine in Pyro?", "blueprints that need Hadanite". A big list starts as an
  overview (how it breaks down, what to narrow by), then "more" pages on and naming a
  type, maker, mission giver or place narrows it; examples come strongest first
- ✅ Ask out loud without the call word: a spoken question about something in the game
  ("where can I mine iron?") is answered, and for two minutes after, so are replies and
  follow-ups ("I'm in Nyx", "where can I find it?"). Commands always need the call word
- ✅ A.V.A learns your progress: tell it "AVA, I bought a Gladius", "I mined 32 SCU of
  Quantainium" or "I put two Panther Repeaters on my Arrow" and it remembers (with Undo),
  then answers "what ships do I own?", "what's on my Gladius?" or "where can I sell my
  Quantainium?" with your own numbers. Kept across updates; the uninstaller asks first
- ✅ Hangar section: your ships with an Erkul-style loadout editor (every swappable port,
  mounts included, a picker of the parts that fit with stats and prices), cargo with what
  it sells for, items, blueprints with their mission drops, and a history with Undo.
  What you say aloud shows up there at once. Every item shows an icon of its type (a sniper
  rifle, a helmet, a cooler…; personal gear drawn for A.V.A, the rest by
  [game-icons.net](https://game-icons.net), CC BY 3.0, authors in `assets/game/glyphs/CREDITS.md`)
- ✅ Loadout simulation in the Hangar: power, cooling, EM and IR signature, pilot DPS,
  missiles, shields and quantum for your fit, in shields or quantum mode, with power
  pips. A stock ship adds up to the wiki's own published numbers (checked across all
  290 ships, see [docs/loadout-simulation.md](docs/loadout-simulation.md))
- ✅ Loadout tab: as many personal gear loadouts as you like, in the look of Star
  Citizen's character screen: the pilot in the middle, tinted by how well each part is
  armored, the armor as tiles in a ring beside it wired to the part each covers, the
  numbered weapons on the other side (optic, barrel, underbarrel, magazine under each)
  and the belt below, from any item in the game, yours listed first. Shows
  protection per body area, g-force tolerance, temperature
  and radiation, pockets, weight and each weapon's DPS, spread, recoil and zoom as its
  attachments change them (see [docs/personal-loadout.md](docs/personal-loadout.md))
- ✅ Logs section: per-command trace and the keys a recognised-but-disabled
  command *would* have pressed
- ✅ Game detection and a voice card in the sidebar, and a focus guard that still recognises
  Star Citizen when EAC hides its process details
- ✅ Per-game Configuration modal (keybinds) and a card-based Settings modal, both with a
  curved tab that joins the selected item to its panel
- ✅ Voice bars that grow from the middle to both sides with your voice, and a wordmark
  with the app icon and bundled fonts (Inter for the UI, AVA for the logo)
- ✅ In-app downloads for Kokoro, whisper.cpp, sherpa-onnx and the on-device embedding
  classifier, with progress, cancel and resume
- ✅ Windows installer (`Setup.exe`, per-user, no admin) alongside the portable zip
- ✅ Universe lore RAG: ask A.V.A about ships, weapons, components and "where do I buy or
  find X", answered from a local corpus (`api.star-citizen.wiki`-sourced, Drift/SQLite,
  chunk embeddings as blobs, brute-force cosine in Dart) instead of the keybind pipeline —
  a bare typed question or a call-worded voice question routes to lore, a command still
  routes to the injector, and a misheard question gets a second look at lore before it's
  counted as a failed command. English answers come from a template built on the
  retrieved facts, with no LLM; the local `llama-server` (Qwen3) is kept, switched off,
  for other reply languages. The game data keeps itself up to date: A.V.A looks for new
  game versions and prices on its product site every few hours (static files only, nothing
  about you or your game is sent, one switch turns it off), checks them before using them and
  keeps answering meanwhile. The installer bundles a first copy (how it is built:
  `docs/lore-corpus-sources.md`). Full design in
  `docs/lore-rag-plan.md`

## Roadmap

- PTU game data beside LIVE: A.V.A follows the version you play
  ([docs/corpus-auto-update-plan.md](docs/corpus-auto-update-plan.md))
- Live game state through Star Citizen's official SDK (5.0 and later, off until you turn it on):
  answers that know your ship and where you are, and, if CIG agrees, commands the game itself
  confirms ([docs/sdk-telemetry-plan.md](docs/sdk-telemetry-plan.md))
- Voice commands: lower speech-to-text latency, better transcription and intent accuracy
  (`tool/bench/pipeline_bench.dart`, `test/fixtures/intent_corpus.json`)
- Game questions: faster name resolution and turns, more questions understood
  (`tool/bench/lore_bench.dart`, `test/fixtures/lore_question_corpus.json`)
- Loadout simulator: personal gear stats checked against the game (protection, g-force,
  temperature, radiation, weapon stats)
- Ship loadout simulation: close the remaining misses (pilot DPS on 28 ships from turret
  control and beam weapons, Javelin and Idris parts) and spot-check against erkul.games
- App footprint: lower CPU and RAM of the app and its `whisper-server`/`llama-server`
  children (`tool/measure_footprint.ps1`), idle stays at 0 fps
- Improve design: a more polished, consistent look across the main page, chat, Hangar,
  Loadout and the Settings and Configuration modals

## Install (Windows)

Download `ava-<version>-windows-x64-setup.exe` from the
[Releases](https://github.com/artth02/ava/releases) page and run it.

- Installs for your user only (`%LOCALAPPDATA%\Programs\A.V.A`): no administrator prompt, and updates
  install over the old version and keep your models and settings.
- The installer is not code-signed yet, so Windows SmartScreen shows "Windows protected your PC":
  choose **More info**, then **Run anyway**. The file's SHA-256 is in `checksums.txt` on the release.
- Speech and voice models are not in the installer; A.V.A downloads them from the Voice settings.
- **Uninstalling removes everything A.V.A stored** in `%APPDATA%\com.ava\ava` (downloaded models,
  engines, settings), which can be a few gigabytes. Keep it with a silent uninstall:
  `unins000.exe /VERYSILENT /KEEPDATA`.
- Prefer no installer? `ava-<version>-windows-x64.zip` is the same app, unpack and run `ava.exe`.

Building it yourself: install [Inno Setup 6](https://jrsoftware.org/isinfo.php)
(`winget install JRSoftware.InnoSetup`), then `tool/release.sh windows`.

## Quick start

```bash
flutter pub get
dart run build_runner build
flutter gen-l10n
flutter run -d windows     # or -d macos / -d linux
```

```bash
flutter analyze && flutter test
```

### Semantic intent (optional)

Enables paraphrase matching, not just exact keywords. Without it, A.V.A still
resolves most commands via keyword/edit-distance/phonetic matching alone. For
the smarter fallback, drop the embedding model into `<app-support>/embedding/`:

| File | Source | Size |
|---|---|---|
| `model_quantized.onnx` | `huggingface.co/Xenova/all-MiniLM-L6-v2/resolve/main/onnx/model_quantized.onnx` | ~23 MB |
| `vocab.txt` | `huggingface.co/Xenova/all-MiniLM-L6-v2/resolve/main/vocab.txt` | ~230 KB |

### Speech-to-text (required for voice, not just the dev text field)

Pick one engine in **Voice ▸ Speech model**:

| Engine | Default model | Install |
|---|---|---|
| whisper.cpp | `ggml-base.en.bin` (~148 MB) | `whisper-server`/`whisper-cli` next to the exe or on `PATH`; model in app-support `models/` |
| sherpa-onnx | Zipformer transducer (offline, hotword-biased) | model folder in `<app-support>/sherpa/{moonshine,transducer}/`, native lib ships with the app, no binary needed |

Model sources: `huggingface.co/ggerganov/whisper.cpp`,
`k2-fsa/sherpa-onnx` releases (`asr-models` tag). Probe a sherpa folder before
wiring it up: `dart run tool/sherpa_probe.dart <folder> some.wav`.

## Architecture

Clean Architecture (`core → domain → data → presentation`). Everything
Star-Citizen-specific is isolated under `lib/game/` (same layering, nested),
so the voice/STT/TTS/intent shell stays game-agnostic and reusable for a
future title. See [CLAUDE.md](CLAUDE.md) for the full layer-boundary rules
and codegen commands.

## License

MIT, see [LICENSE](LICENSE).

Live data uses CIG's Star Citizen SDK, which is not under the MIT licence: the files in
[lib/game/data/telemetry/proto](lib/game/data/telemetry/proto/) and the code generated from them are
under the [Star Citizen Developer Terms and Licence](lib/game/data/telemetry/proto/LICENSE);
([notice](lib/game/data/telemetry/proto/NOTICE)). A.V.A is an independent project, neither endorsed
nor supported by Roberts Space Industries or Cloud Imperium Games.
