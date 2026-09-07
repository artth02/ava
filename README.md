# A.V.A — Automated Flight Assistant

Open-source, zero-cost, local voice co-pilot for space-sim cockpits (primary
target: **Star Citizen**). Speak a command in English or Brazilian Portuguese;
A.V.A maps it to a game action and presses the key for you.

> **On anti-cheat:** A.V.A is input automation on par with
> [VoiceAttack](https://voiceattack.com/) (which CIG explicitly permits),
> AutoHotkey, and joystick remappers. It **never** reads or writes game memory,
> attaches to the game process, or inspects game state. It synthesises
> hardware-level (`KEYEVENTF_SCANCODE`) key events into the OS input stream —
> scancodes are used because CryEngine ignores some synthetic virtual-key
> events, not to evade detection.

## Status — core bootstrap

Implemented:

- Clean-architecture skeleton (`core` / `data` / `domain` / `presentation`).
- **Ship Entity Layer** (`ShipConfig` / `ShipComponent`) with validation + tests.
- One **live vertical slice**: `text → intent → keymap → FIFO queue → inject`.
  - Real `actionmaps.xml` parser (runs against a bundled sample).
  - Keyword-first intent parsing (instant); Ollama LLM only on a miss.
  - Serial FIFO execution queue, 100 ms key latch, humanised inter-command gap.
  - Win32 `SendInput` injector on Windows; console-logging fake elsewhere so the
    whole app runs and is testable on macOS/Linux.
- Dark "tactical" UI shell: profile sidebar, real-time console, `LIKE %text%`
  binding search, EN/PT toggle.

- **Continuous voice trigger**: mic capture → energy VAD → whisper.cpp
  transcription → command pipeline. Bilingual, offline; degrades to the dev
  field when Whisper isn't installed.
- EN/PT microphone + voice selection; UI language and assistant (spoken)
  language are independent, persisted settings.
- **Confirmation speech** via System (flutter_tts) / Edge / Kokoro sources, with
  a volume slider (Kokoro engine is stubbed pending the ONNX runtime).
- **Custom keybinds**: A.V.A auto-scans the SC install for your
  `actionmaps.xml` (or point at it in the Bindings tab) and merges your rebinds
  over the bundled CIG defaults; the file is watched for live changes.

Not yet built (see **Roadmap**): push-to-talk hotkey, Kokoro-TTS output,
full universe DB (Erkul import), lore RAG ingest.

## Run

```bash
flutter pub get
dart run build_runner build
flutter gen-l10n
flutter run -d macos     # or -d windows / -d linux
```

### Local LLM (optional)

Without Ollama, A.V.A uses offline keyword matching. For semantic intent
parsing:

```bash
# install Ollama (https://ollama.com), then:
ollama pull qwen2.5:1.5b
```

A.V.A reuses a running Ollama, or spawns `assets/bin/ollama[.exe]` if you drop
the binary there (git-ignored), or falls back to `ollama` on `PATH`. It kills
only a daemon it started, on window close (ADR-01).

### Voice trigger (speech-to-text)

The **Continuous listening** switch (Voice & Language tab) transcribes the mic
and runs every spoken phrase as a command. It stays off until an offline
Whisper engine is available:

1. Build / download **whisper.cpp** and place the binaries where A.V.A looks
   (next to the app executable, **or** on `PATH`): `whisper-server` (preferred,
   kept resident) and `whisper-cli` (per-command fallback). Homebrew's
   `whisper-cpp` ships both.
2. Put a ggml model in the app-support `models/` folder (git-ignored) and pick
   it in **Voice & Language ▸ Speech model**:

   | File | Size | Notes |
   |---|---|---|
   | `ggml-tiny.bin` | ~78 MB | default, fastest — weak on Portuguese |
   | `ggml-base.bin` | ~150 MB | more robust English |
   | `ggml-small.bin` | ~490 MB | **best value for Portuguese** |
   | `ggml-large-v3-turbo.bin` | ~1.6 GB (q5: ~550 MB) | most accurate, still fast |

   Non-English speech needs `small` or better — `tiny`/`base` mis-hear
   Portuguese badly.

A.V.A spawns `whisper-server` on boot so each command is one HTTP round-trip
(no per-command model reload); `whisper-cli` covers the gap until it is up.
Segmentation is a simple energy VAD (no wake word) — the **End-of-speech delay**
slider tunes how long it waits after you stop talking. Without Whisper the
switch shows a hint and the dev command field remains the way in.

## Test

```bash
flutter analyze
flutter test
```

## Architecture

5-layer unidirectional pipeline:

```
Audio/Input capture → Cognitive processing (LLM → JSON intent)
  → Tactical core (intent → keybind) → Execution engine (FIFO queue)
  → OS injection (Win32 scancodes) + TTS
```

See the ADRs in the project specification for rationale, and `CLAUDE.md` for
layer boundaries and codegen commands.

## License

MIT — see [LICENSE](LICENSE).
