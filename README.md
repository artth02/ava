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
  - Ollama intent parser with rigid JSON prompt **+** offline keyword fallback.
  - Serial FIFO execution queue, 100 ms key latch, humanised inter-command gap.
  - Win32 `SendInput` injector on Windows; console-logging fake elsewhere so the
    whole app runs and is testable on macOS/Linux.
- Dark "tactical" UI shell: profile sidebar, real-time console, `LIKE %text%`
  binding search, EN/PT toggle.

Not yet built (see **Roadmap**): microphone STT + push-to-talk hook, edge-TTS /
Kokoro-TTS voice replies, game-path auto-discovery, live `actionmaps.xml`
watching, full universe DB (Erkul import), lore RAG ingest, acoustic echo
cancellation.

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
