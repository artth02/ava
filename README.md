# A.V.A — Automated Flight Assistant

Open-source, zero-cost, local voice co-pilot for space-sim cockpits (primary
target: **Star Citizen**). Speak a command in English; A.V.A maps it to a game
action and presses the key for you.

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
  binding search.

- **Continuous voice trigger**: mic capture → energy VAD → whisper.cpp
  transcription → command pipeline. English-only (`.en` models — fast and
  accurate); offline; degrades to the dev field when Whisper isn't installed.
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

STT is English-only, with two engines — pick a model in **Voice ▸ Speech
model**:

**whisper.cpp** (subprocess). Build / download it so `whisper-server` +
`whisper-cli` are next to the app executable or on `PATH` (Homebrew's
`whisper-cpp` ships both), then drop an `.en` ggml model in the app-support
`models/` folder (git-ignored):

| Model | File | Size |
|---|---|---|
| `whisperFast` | `ggml-tiny.en.bin` | ~78 MB |
| `whisperStandard` (**default**) | `ggml-base.en.bin` | ~148 MB |
| `whisperAccurate` | `ggml-small.en.bin` | ~466 MB |

**sherpa-onnx** (in-process — the native lib ships with the app, no binary to
install). Extract a model folder to `<app-support>/sherpa/`:

| Model | Folder | Files | Notes |
|---|---|---|---|
| `sherpaMoonshine` | `<app-support>/sherpa/moonshine/` | `preprocess.onnx`, `encode.int8.onnx`, `uncached_decode.int8.onnx`, `cached_decode.int8.onnx`, `tokens.txt` | fastest raw path (~90 ms/command) |
| `sherpaTransducer` | `<app-support>/sherpa/transducer/` | `encoder.int8.onnx`, `decoder.int8.onnx`, `joiner.int8.onnx`, `tokens.txt`, **`bpe.vocab`** | offline Zipformer + **hotword biasing** — the decoder is nudged toward the command vocabulary + ship names, so a mis-heard command still lands |

Grab whisper models from `huggingface.co/ggerganov/whisper.cpp` and sherpa
models from the `k2-fsa/sherpa-onnx` releases (`asr-models` tag — e.g.
`sherpa-onnx-moonshine-tiny-en-int8`, `sherpa-onnx-zipformer-en-2023-04-01`).
Rename the encoder/decoder/joiner `.onnx` files to the plain names above.

The transducer's hotwords need **`bpe.vocab`**; if the model only ships
`bpe.model`, generate it once:

```bash
pip install sentencepiece
python -c "import sentencepiece as spm; sp=spm.SentencePieceProcessor(model_file='bpe.model'); open('bpe.vocab','w').writelines(f'{sp.id_to_piece(i)} {sp.get_score(i)}\n' for i in range(sp.vocab_size()))"
```

Check a model folder before wiring it up:
`dart run tool/sherpa_probe.dart <folder> some.wav [hotword ...]`.

On the Windows GPU rig, set the sherpa `provider` to `cuda`.

A.V.A spawns `whisper-server` on boot so each command is one HTTP round-trip
(no per-command model reload); `whisper-cli` covers the gap until it is up.
Segmentation is an energy VAD (no wake word) that adapts its trigger to the
room's background noise, ignores brief clicks/pops, and — together with
Whisper's own no-speech score and a hallucination filter — drops audio that
isn't you talking. The **End-of-speech delay** slider tunes how long it waits
after you stop talking. Without Whisper the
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
