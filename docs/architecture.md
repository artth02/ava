# A.V.A architecture

Diagrams of how A.V.A is put together. They are written in Mermaid, so GitHub renders
them and they change in the same pull request as the code. Names in the diagrams are
the real class, provider and file names; when you rename one, update the diagram.

| # | Diagram | Answers |
|---|---|---|
| 1 | [Layers and components](#1-layers-and-components) | What depends on what, and where things live |
| 2 | [Runtime topology](#2-runtime-topology) | Which process, isolate or thread runs what, and where the files are |
| 3 | [Voice command sequence](#3-voice-command-sequence) | What happens to one utterance, and every place it can be dropped |
| 4 | [Provider cascade and state machines](#4-provider-cascade-and-state-machines) | How the speech settings ripple through Riverpod, and the states involved |

For the one-line happy path, see the pipeline diagram in the [README](../README.md#pipeline).

## 1. Layers and components

Clean Architecture with one twist: everything that only makes sense for Star Citizen sits
in its own `lib/game/` layer, so the rest is a game-agnostic shell. Arrows are compile-time
dependencies and only point down; a layer may use any layer below it, not only the next
one (everything uses `core`). Dashed arrows leave the process.

```mermaid
flowchart TB
    subgraph PRES["presentation · lib/presentation"]
        UI["Home shell and sidebar, tactical panel<br/>(last-command card, log, voice bars, mic meter),<br/>Voice settings, Commands, Configuration"]
        PROV["Riverpod providers: app, listening, voice, audio,<br/>dependency_install, ava_state<br/>The only place concrete implementations are wired"]
    end

    subgraph GAME["game · lib/game (Star Citizen only)"]
        CAT["IntentCatalog: action id, CIG binding id,<br/>keywords, reply<br/>ShipLexicon and command_address: the call word"]
        UC["ExecuteCommandChain,<br/>ExecuteVoiceCommand"]
        PARSE["Intent parsers: keyword, edit distance, phonetic;<br/>ONNX embedding classifier and anchor cache"]
        KEYS["Keymap: default JSON, then actionmaps.xml,<br/>then custom overrides<br/>(MergedKeymapRepository)"]
    end

    subgraph DATA["data · lib/data"]
        FAST["FastPathIntentParser<br/>keyword first, embedding when it misses<br/>or is under 0.8"]
        SET["SettingsStore<br/>shared_preferences"]
    end

    subgraph DOM["domain · lib/domain"]
        ENT["VoiceIntent, IntentParser, IntentEngine,<br/>TTS voice catalogue and presets"]
    end

    subgraph CORE["core · lib/core (pure Dart and FFI, no game concepts)"]
        AUDIO["audio: VoiceListener, VAD, microphone,<br/>transcribers (whisper, sherpa),<br/>TTS speakers (Edge, Kokoro, system), workers"]
        PLAT["platform: InputInjector, FocusGuard,<br/>game process detector<br/>interface, Windows impl, fake"]
        MISC["queue, scancodes, ONNX embedder,<br/>setup downloader, trace, logging"]
    end

    PRES --> GAME
    PRES --> DATA
    GAME --> DOM
    DATA --> DOM
    DOM --> CORE

    SC["Star Citizen<br/>keys via SendInput, never memory"]
    EDGE["Microsoft Edge TTS<br/>online, optional"]
    NET["Model and engine downloads<br/>GitHub releases, Hugging Face"]
    AMAP["Player's actionmaps.xml"]

    PLAT -.-> SC
    AUDIO -.-> EDGE
    MISC -.-> NET
    KEYS -.-> AMAP
```

Rules the diagram encodes (see `CLAUDE.md`):

- `core` never imports Flutter, `domain` or `data`, and knows nothing about Star Citizen.
- Anything platform-specific is an interface, a guarded Windows implementation and a fake,
  so it can run in a test. `presentation` chooses between them.
- A new intent parser that needs `IntentCatalog` belongs in `lib/game/data/intent/`.

## 2. Runtime topology

One desktop process plus one child process. Model loads and synthesis are blocking FFI
calls, so they live on their own isolates and never on the UI isolate.

```mermaid
flowchart LR
    MIC["Microphone<br/>record plugin, WASAPI"]
    SPK["Speakers<br/>audioplayers"]

    subgraph APP["ava.exe"]
        subgraph UIISO["UI isolate"]
            LST["VoiceListener and VAD<br/>energy gate, adapts to room noise"]
            PIPE["VoicePipeline, CommandRunner,<br/>ExecuteVoiceCommand"]
            EMB["Embedding classifier<br/>flutter_onnxruntime, MiniLM 384-d"]
            Q["SerialActionQueue<br/>then InputInjector"]
        end
        SHERPA["Sherpa PcmWorker isolate<br/>Zipformer or Moonshine<br/>1 to 2 threads"]
        KOKORO["Kokoro worker isolate<br/>OfflineTts, up to 4 threads"]
    end

    WS["whisper-server subprocess<br/>127.0.0.1:8177"]
    CLI["whisper-cli<br/>per call, until the server is ready"]
    GAMEW["Star Citizen window<br/>foreground checked by FocusGuard"]
    EDGE["Edge TTS<br/>wss speech.platform.bing.com"]
    SYS["OS speech engine<br/>flutter_tts"]

    MIC -->|"PCM16, 16 kHz"| LST
    LST -->|"speech segment"| SHERPA
    LST -->|"HTTP /inference"| WS
    LST -.->|"fallback"| CLI
    SHERPA -->|"text"| PIPE
    WS -->|"text"| PIPE
    PIPE --> EMB
    PIPE --> Q
    Q -->|"SendInput scancodes"| GAMEW
    PIPE -->|"reply text"| KOKORO
    KOKORO -->|"WAV"| SPK
    PIPE -.->|"reply text"| EDGE
    EDGE -.->|"audio"| SPK
    PIPE -.->|"reply text"| SYS
    SYS -.-> SPK
```

Two things to keep in mind when reading it:

- The microphone is fully closed while A.V.A speaks (and for 700 ms after), so it can never
  transcribe its own reply.
- Capture, playback and the child process are all owned by the UI isolate. `whisper-server`
  is not started while a sherpa model is selected, and closing the window kills it.

### Files on disk

Everything A.V.A stores or downloads lives in one folder, `%APPDATA%/com.ava/ava/`
(`getApplicationSupportDirectory()`), except the player's own `actionmaps.xml`, which is only read.

| Path | Holds | Written by | Read by |
|---|---|---|---|
| `shared_preferences.json` | every setting, one JSON file | `SettingsStore` | `SettingsStore` at startup |
| `embedding/` | MiniLM model, vocab, `anchors.bin` (cached anchor vectors) | downloader, anchor cache | embedding classifier |
| `sherpa/transducer`, `sherpa/moonshine` | Zipformer and Moonshine models | downloader | sherpa worker |
| `bin/whisper/`, `models/` | whisper.cpp program and ggml models | downloader | `whisper-server`, `whisper-cli` |
| `kokoro/` | Kokoro model, voices, lexicons | downloader | Kokoro worker |
| player's `actionmaps.xml` | the player's keybinds | Star Citizen | `KeymapWatcher` (polls for changes) |

## 3. Voice command sequence

One utterance, from the pilot's mouth to a key press and a spoken reply. Every `alt`
branch is a real drop point, and the label is what the Logs panel shows. The use case
runs once per clause, so "lights and gear" is two passes through the loop.

```mermaid
sequenceDiagram
    autonumber
    actor Pilot
    participant VL as VoiceListener<br/>+ VAD
    participant STT as Transcriber
    participant CR as VoicePipeline<br/>+ CommandRunner
    participant EV as ExecuteCommandChain<br/>+ ExecuteVoiceCommand
    participant IP as Intent parser
    participant Q as FocusGuard, queue,<br/>SendInput
    participant TTS as ConfirmationSpeaker

    Pilot->>VL: speaks (microphone)
    VL->>VL: gate opens, then closes<br/>after the silence hangover
    VL->>STT: speech segment
    Note right of VL: queue of 6, a segment older<br/>than 3.5 s is dropped unheard
    STT-->>VL: text
    VL->>CR: VoiceTranscript
    CR->>CR: log "Heard",<br/>strip the call word

    alt no call word
        CR-->>Pilot: Ignored, no call word
    else no command enabled
        CR-->>Pilot: Ignored, no commands enabled
    else same chain within 1.5 s
        CR-->>Pilot: Duplicate, repeated, ignored
    else run it
        loop each clause, 350 to 700 ms apart
            CR->>EV: clause
            EV->>IP: parse
            IP-->>EV: action + confidence
            alt no intent
                EV-->>CR: parseFailed
            else confidence below 0.55
                EV-->>CR: lowConfidence
            else action not in the catalogue
                EV-->>CR: unknownIntent
            else switched off in the Commands tab
                EV-->>CR: commandDisabled
            else a binding is missing
                EV-->>CR: unboundAction
            else a binding has no scancode
                EV-->>CR: notInjectable
            else game window not in the foreground
                EV->>Q: isForeground(StarCitizen.exe)
                Q-->>EV: false
                EV-->>CR: gameNotFocused
                Note right of CR: keys shown as NOT PRESSED
            else
                EV->>Q: tap each chord
                Note right of Q: 55 to 130 ms between chords,<br/>100 ms key latch
                Q-->>EV: done
                EV-->>CR: executed
            end
        end
        opt at least one clause executed
            CR->>VL: discardPending
            CR-)TTS: speak the reply
            Note right of CR: not awaited, injection<br/>is already finished
            TTS->>VL: pauseForPlayback
            TTS->>TTS: synthesise and play
            TTS->>VL: resumeAfterPlayback<br/>after a 700 ms tail
        end
    end
```

## 4. Provider cascade and state machines

### Speech settings in Riverpod

Choosing another speech model rebuilds a chain of providers. Anything that keeps a
reference to the old listener has to follow the replacement, which is the class of bug
behind "toggle continuous listening off and on to make it work".

```mermaid
flowchart TD
    SS["settingsStoreProvider"]
    STT["sttModelProvider<br/>the Speech processing dropdown"]
    WSM["whisperServerManagerProvider<br/>kills and respawns whisper-server"]
    BOOT["speechEngineBootProvider"]
    HW["sherpaHotwordsProvider<br/>sherpa only, finishes loading late"]
    TR["speechTranscriberProvider"]
    RDY["speechReadyProvider"]
    HANG["sttHangoverProvider"]
    LIS["voiceListenerProvider<br/>the old listener is disposed,<br/>which closes the shared microphone"]
    ENA["continuousListeningProvider"]
    PERM["micPermissionProvider"]
    SEL["selectedMicProvider<br/>waits for inputDevicesProvider"]
    PIPE["voicePipelineProvider<br/>starts and stops capture"]
    METER["MicLevelMeter"]
    BARS["AvaVoiceBars"]
    VIS["avaVisualStateProvider<br/>logo colour and bars"]

    SS --> STT
    STT --> WSM
    WSM --> BOOT
    STT --> TR
    WSM --> TR
    HW --> TR
    STT --> RDY
    HW --> RDY
    BOOT -.->|"watched, not awaited"| RDY
    TR --> RDY
    TR --> LIS
    HANG --> LIS

    ENA --> PIPE
    PERM --> PIPE
    SEL --> PIPE
    HANG --> PIPE
    RDY --> PIPE
    LIS --> PIPE

    LIS --> METER
    PIPE --> METER
    LIS --> BARS
    PIPE --> VIS
```

What happens when you pick another model:

1. `sttModelProvider` changes. The whisper server manager, the engine boot and the
   transcriber are rebuilt (a sherpa model rebuilds the transcriber twice, once more when
   its hotwords finish loading).
2. `voiceListenerProvider` yields a new listener and disposes the old one, whose stop
   closes the microphone.
3. `voicePipelineProvider` watches the listener, so it notices the replacement, waits for
   the old listener's stop to finish, and starts capture on the new one (up to two
   retries, 600 ms apart).
4. `MicLevelMeter` and `AvaVoiceBars` move their level subscription to the new listener.

### VoiceListener

`VoiceListenerPhase` has four values (`stopped`, `listening`, `hearing`, `transcribing`).
`paused` and `restarting` are internal states that report `listening`.

```mermaid
stateDiagram-v2
    [*] --> stopped
    stopped --> listening: start()
    listening --> hearing: speech onset (debounced)
    hearing --> listening: too quiet, discarded
    hearing --> transcribing: silence hangover, segment closed
    transcribing --> listening: text delivered or dropped
    listening --> paused: pauseForPlayback, reply is playing
    paused --> listening: resumeAfterPlayback
    listening --> restarting: stream ended unexpectedly
    restarting --> listening: reopened
    restarting --> stopped: 3 restarts failed, gives up
    listening --> stopped: stop()
    hearing --> stopped: stop()
```

### VoicePipeline

Decides whether capture should be running and keeps it that way. It restarts when the
device or hangover changes, or when the listener is replaced.

```mermaid
stateDiagram-v2
    [*] --> blocked
    blocked --> starting: enabled, permission granted,<br/>engine ready, microphone resolved
    starting --> running: listener.start() ok
    starting --> retrying: could not open the microphone
    retrying --> running: opened
    retrying --> blocked: 2 retries failed
    running --> starting: device, hangover or listener changed
    running --> blocked: toggled off, permission or engine lost
```

### Logo and voice-bar state

`avaVisualStateProvider` picks one state by priority, first match wins:

| Priority | Condition | State |
|---|---|---|
| 1 | a spoken reply is playing | `speaking` |
| 2 | a command outcome was just reported | `executed` (green or red blink) |
| 3 | listener phase `transcribing` | `processing` |
| 4 | listener phase `hearing` | `listening` |
| 5 | listener phase `listening` or `stopped` | `idle` |

## Diagrams still worth adding

Not drawn yet, in the order they would pay off:

1. **Why nothing happened**: every gate a command passes, mapped to the Logs message.
2. **Keymap resolution**: default JSON, `actionmaps.xml`, custom overrides, and how
   non-injectable placeholders are treated.
3. **Download and install flow**: manifest, probe, prerequisites, installer, refresh.
4. **CI and release**: analyze, test with the 80% hand-written coverage gate, tag, three-OS build.
5. **Lore RAG target architecture**, from `docs/lore-rag-plan.md`.
6. **Persisted data map**: every setting and file, its owner and what a reset loses.
