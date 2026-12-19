import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../core/audio/clip_recorder.dart';
import '../../core/audio/fake_microphone_service.dart';
import '../../core/audio/fake_speech_transcriber.dart';
import '../../core/audio/mic_level_probe.dart';
import '../../core/audio/record_microphone_service.dart';
import '../../core/audio/sherpa_transcriber.dart';
import '../../core/audio/speech_transcriber.dart';
import '../../core/audio/stt_model.dart';
import '../../core/audio/voice_activity_detector.dart';
import '../../core/audio/voice_listener.dart';
import '../../core/audio/whisper_cli_transcriber.dart';
import '../../core/audio/whisper_server_manager.dart';
import '../../core/audio/whisper_server_transcriber.dart';
import '../../core/platform/hold_key.dart';
import '../../core/trace/command_trace.dart';
import '../../domain/listen_mode.dart';
import '../../game/domain/intent_catalog.dart';
import '../../game/domain/key_conflicts.dart';
import '../../game/domain/stt_hotwords.dart';
import 'app_providers.dart';
import 'audio_providers.dart';

// ---------------------------------------------------------------------------
// Speech-to-text engine
// ---------------------------------------------------------------------------

bool get _isDesktop =>
    Platform.isWindows || Platform.isMacOS || Platform.isLinux;

/// Selected speech model (persisted), spanning both engines — whisper.cpp
/// tiers and the sherpa-onnx models.
final sttModelProvider =
    NotifierProvider<SttModelController, SttModel>(SttModelController.new);

class SttModelController extends Notifier<SttModel> {
  @override
  SttModel build() =>
      SttModel.fromId(ref.watch(settingsStoreProvider).sttModel);

  Future<void> select(SttModel model) async {
    await ref.read(settingsStoreProvider).setSttModel(model.id);
    state = model;
  }
}

/// sherpa-onnx hotwords file body (command vocabulary + ship names), built once
/// from the catalogue + ship lexicon. Only the transducer model uses it.
final sherpaHotwordsProvider = FutureProvider<String>((ref) async {
  Iterable<String> callWords = const [];
  try {
    callWords = (await ref.watch(shipLexiconProvider.future)).callWords;
  } catch (_) {/* lexicon asset missing — keywords still bias */}
  return buildSttHotwords(kIntentCatalog, callWords);
});

/// Silence-hangover (ms) the VAD waits after speech before cutting an
/// utterance. Persisted; lower = snappier commands.
final sttHangoverProvider =
    NotifierProvider<SttHangover, int>(SttHangover.new);

class SttHangover extends Notifier<int> {
  @override
  int build() => ref.watch(settingsStoreProvider).sttSilenceHangoverMs;

  Future<void> set(int ms) async {
    await ref.read(settingsStoreProvider).setSttSilenceHangoverMs(ms);
    state = ms.clamp(200, 1200);
  }
}

/// The resident `whisper-server`. Recreated (old one killed) only when the
/// model preference changes — utterance language is sent per request.
final whisperServerManagerProvider = Provider<WhisperServerManager>((ref) {
  final manager = WhisperServerManager(
    modelPref: ref.watch(sttModelProvider).whisperPref,
    log: ref.watch(consoleLogProvider),
    startupTimeout: const Duration(seconds: 15),
    processJob: ref.watch(processJobProvider),
  );
  ref.onDispose(manager.dispose);
  return manager;
});

/// Boots the active engine. Watched (not awaited) by [speechReadyProvider] so
/// readiness never blocks on the whisper-server timeout — the CLI covers the
/// gap. sherpa-onnx has nothing to boot (the recogniser builds lazily).
final speechEngineBootProvider = FutureProvider<void>((ref) async {
  if (!_isDesktop) return;
  if (ref.watch(sttModelProvider).engine != SttEngine.whisper) return;

  final status = await ref.watch(whisperServerManagerProvider).ensureRunning();
  if (status != WhisperServerStatus.ready) {
    // CLI fallback path: warm the model so command #1 isn't a cold start.
    final cli = WhisperCliTranscriber(
      log: ref.watch(consoleLogProvider),
      modelPref: ref.watch(sttModelProvider).whisperPref,
    );
    if (await cli.isReady()) {
      await cli.transcribe(Uint8List(16000)); // ~0.5s silence
    }
  }
});

final speechTranscriberProvider = Provider<SpeechTranscriber>((ref) {
  if (!_isDesktop) return FakeSpeechTranscriber(ready: false);
  final log = ref.watch(consoleLogProvider);
  final model = ref.watch(sttModelProvider);

  if (model.engine == SttEngine.sherpa) {
    final sherpa = SherpaTranscriber(
      model: model,
      hotwords: ref.watch(sherpaHotwordsProvider).value ?? '',
      log: log,
    );
    ref.onDispose(sherpa.dispose);
    // If the model folder isn't installed, keep voice alive on whisper-cli
    // instead of dead-ending the pipeline. No whisper-server here — the ADR
    // keeps it unspawned while a sherpa model is selected.
    return _SherpaOrCli(
      sherpa: sherpa,
      cli: WhisperCliTranscriber(log: log, modelPref: model.whisperPref),
    );
  }

  return _AutoTranscriber(
    server: WhisperServerTranscriber(
      manager: ref.watch(whisperServerManagerProvider),
      log: log,
      // The game's jargon, so "chaff" isn't "Chef" (measured: see
      // whisperJargonPrompt).
      prompt: whisperJargonPrompt(),
    ),
    cli: WhisperCliTranscriber(
      log: log,
      modelPref: model.whisperPref,
    ),
  );
});

/// Prefers the chosen sherpa model; when its folder isn't installed, degrades
/// to `whisper-cli` so the voice pipeline still runs. Once [SherpaTranscriber]
/// has resolved (model present or not) the choice is stable.
class _SherpaOrCli implements SpeechTranscriber {
  _SherpaOrCli({required this.sherpa, required this.cli});

  final SherpaTranscriber sherpa;
  final WhisperCliTranscriber cli;

  Future<SpeechTranscriber> _pick() async =>
      await sherpa.isReady() ? sherpa : cli;

  @override
  Future<bool> isReady() async =>
      await sherpa.isReady() || await cli.isReady();

  @override
  Future<String> describe() => _pick().then((t) => t.describe());

  @override
  Future<String> transcribe(Uint8List pcm16) =>
      _pick().then((t) => t.transcribe(pcm16));
}

/// Prefers the resident server; falls back to a per-call `whisper-cli`.
class _AutoTranscriber implements SpeechTranscriber {
  _AutoTranscriber({required this.server, required this.cli});

  final WhisperServerTranscriber server;
  final WhisperCliTranscriber cli;

  @override
  Future<bool> isReady() async =>
      server.manager.isReady || await cli.isReady();

  @override
  Future<String> describe() async =>
      server.manager.isReady ? server.describe() : cli.describe();

  @override
  Future<String> transcribe(Uint8List pcm16) => server.manager.isReady
      ? server.transcribe(pcm16)
      : cli.transcribe(pcm16);
}

/// Whether some STT engine is usable now. Recomputes when the server boot
/// settles (so it upgrades from "cli only" to "server ready") and whenever the
/// transcriber itself is rebuilt.
///
/// It must *watch* the transcriber, not read it: [speechTranscriberProvider]
/// rebuilds (and disposes the old instance) when e.g. the sherpa hotwords finish
/// loading, and a readiness check that was started on the discarded instance
/// answers "not ready" for good — the app then sits on "Voice: no engine".
/// For sherpa the hotwords are awaited first, so the check normally runs once,
/// on the transcriber that will actually be used.
final speechReadyProvider = FutureProvider<bool>((ref) async {
  ref.watch(speechEngineBootProvider);
  if (_isDesktop && ref.watch(sttModelProvider).engine == SttEngine.sherpa) {
    try {
      await ref.watch(sherpaHotwordsProvider.future);
    } catch (_) {/* biasing is optional — carry on unbiased */}
  }
  return ref.watch(speechTranscriberProvider).isReady();
});

// ---------------------------------------------------------------------------
// Continuous-listening toggle (persisted)
// ---------------------------------------------------------------------------

final continuousListeningProvider =
    NotifierProvider<ContinuousListening, bool>(ContinuousListening.new);

class ContinuousListening extends Notifier<bool> {
  @override
  bool build() => ref.watch(settingsStoreProvider).continuousListening;

  Future<void> set(bool on) async {
    await ref.read(settingsStoreProvider).setContinuousListening(on);
    state = on;
  }
}

/// Push to talk needs the system-wide key reader, which only Windows has.
final pushToTalkSupportedProvider = Provider<bool>((ref) => Platform.isWindows);

/// Push to talk or always on (persisted).
final listenModeProvider =
    NotifierProvider<ListenModeController, ListenMode>(ListenModeController.new);

class ListenModeController extends Notifier<ListenMode> {
  @override
  ListenMode build() => ref.watch(pushToTalkSupportedProvider)
      ? ListenMode.fromName(ref.watch(settingsStoreProvider).listenMode)
      : ListenMode.alwaysOn;

  Future<void> set(ListenMode mode) async {
    await ref.read(settingsStoreProvider).setListenMode(mode.name);
    state = mode;
  }
}

/// The key held to talk (persisted).
final talkKeyProvider =
    NotifierProvider<TalkKeyController, HoldKey>(TalkKeyController.new);

class TalkKeyController extends Notifier<HoldKey> {
  @override
  HoldKey build() {
    final stored = ref.watch(settingsStoreProvider).talkKey;
    return stored == null ? HoldKey.period : HoldKey.parse(stored);
  }

  Future<void> set(HoldKey key) async {
    await ref.read(settingsStoreProvider).setTalkKey(key.stored);
    state = key;
  }
}

/// What the pilot's keybindings already use the talk key for.
final talkKeyConflictsProvider = Provider<List<String>>((ref) {
  final keymap = ref.watch(runtimeProvider).value;
  return keymap == null ? const [] : bindingsUsing(ref.watch(talkKeyProvider), keymap.all());
});

/// True while the settings wait for the pilot to press a new talk key: the old
/// one must not open the mic meanwhile.
final choosingTalkKeyProvider = StateProvider<bool>((ref) => false);

/// Whether the talk key is held and A.V.A is hearing it. Watches the key for as
/// long as push to talk is on.
final talkHeldProvider = NotifierProvider<TalkHeld, bool>(TalkHeld.new);

class TalkHeld extends Notifier<bool> {
  @override
  bool build() {
    final on = ref.watch(continuousListeningProvider) &&
        ref.watch(listenModeProvider) == ListenMode.pushToTalk &&
        !ref.watch(choosingTalkKeyProvider);
    if (!on) return false;

    final key = ref.watch(talkKeyProvider);
    final hook = ref.watch(hotkeyHookProvider);
    final listener = ref.watch(voiceListenerProvider);
    final sub = hook.pressed.listen((down) => _onKey(down, key, listener));
    unawaited(hook.start(key).catchError((Object e) {
      ref.read(consoleLogProvider).error('The talk key ${key.label} can\'t be watched: $e');
    }));
    ref.onDispose(() {
      sub.cancel();
      listener.holdEnded();
      unawaited(hook.stop());
    });
    return false;
  }

  void _onKey(bool down, HoldKey key, VoiceListener listener) {
    if (!down) {
      listener.holdEnded();
      state = false;
      return;
    }
    // A key A.V.A presses for a command, or one typed into its own fields, is
    // not the pilot asking to talk.
    if (ref.read(serialQueueProvider).isBusy) return;
    if (key.isForTyping && _typingHere()) return;
    listener.holdStarted();
    state = listener.isHeld;
  }

  /// A text field of A.V.A's has the keyboard, with its window in front.
  static bool _typingHere() =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
      FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<EditableText>() !=
          null;
}

// ---------------------------------------------------------------------------
// The listening loop
// ---------------------------------------------------------------------------

final voiceListenerProvider = Provider<VoiceListener>((ref) {
  final hangoverMs = ref.watch(sttHangoverProvider);
  final listener = VoiceListener(
    mic: ref.watch(microphoneServiceProvider),
    transcriber: ref.watch(speechTranscriberProvider),
    log: ref.watch(consoleLogProvider),
    holdToTalk: ref.watch(listenModeProvider) == ListenMode.pushToTalk,
    clips: ClipRecorder.fromEnvironment(log: ref.watch(consoleLogProvider)),
    vadFactory: () => VoiceActivityDetector(
      silenceHangover: Duration(milliseconds: hangoverMs),
    ),
  );
  ref.onDispose(listener.dispose);
  return listener;
});

/// Standalone mic-level probe for the settings meter, on its **own** capture
/// handle (see [MicLevelProbe]). autoDispose: released when the meter widget
/// leaves the tree.
final micLevelProbeProvider = Provider.autoDispose<MicLevelProbe>((ref) {
  final isDesktop =
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  final log = ref.watch(consoleLogProvider);
  final mic = isDesktop
      ? RecordMicrophoneService(log: log)
      : FakeMicrophoneService();
  final probe = MicLevelProbe(mic: mic, log: log);
  ref.onDispose(() async {
    await probe.dispose();
    await mic.dispose();
  });
  return probe;
});

enum VoiceBlock { permission, engine }

// A microphone that fails to open is retried this many times, this far apart.
const _kStartRetries = 2;
const _kStartRetryDelay = Duration(milliseconds: 600);

class VoicePipelineState {
  const VoicePipelineState({
    required this.enabled,
    required this.running,
    required this.phase,
    this.blockedBy,
    this.talkKey,
  });

  final bool enabled;
  final bool running;
  final VoiceListenerPhase phase;
  final VoiceBlock? blockedBy;

  /// The key to hold, with push to talk; null when always on.
  final HoldKey? talkKey;
}

/// Owns the capture→STT→command wiring. Something visible must `watch` this for
/// it to stay alive — the header mic indicator does.
final voicePipelineProvider =
    NotifierProvider<VoicePipeline, VoicePipelineState>(VoicePipeline.new);

class VoicePipeline extends Notifier<VoicePipelineState> {
  StreamSubscription<VoiceEvent>? _sub;
  String? _activeKey;
  VoiceListener? _seenListener;
  final _retired = <VoiceListener>[]; // replaced listeners still closing the mic
  VoiceListenerPhase _phase = VoiceListenerPhase.stopped;
  int _applyGen = 0;
  Future<void> _applyChain = Future<void>.value();

  @override
  VoicePipelineState build() {
    ref.onDispose(() {
      _sub?.cancel();
      _sub = null;
    });

    // Keeps the talk key watched for as long as the pipeline lives.
    ref.listen(talkHeldProvider, (_, _) {});

    final enabled = ref.watch(continuousListeningProvider);
    final permitted =
        ref.watch(micPermissionProvider).value ?? false;
    final ready = ref.watch(speechReadyProvider).value ?? false;
    final micChoice = ref.watch(selectedMicProvider);
    final deviceId = micChoice.value?.id;
    final hangover = ref.watch(sttHangoverProvider);
    // Wait for the saved microphone to be looked up: starting on "default" and
    // restarting on the saved device a moment later opens the mic twice in a row,
    // which the platform capture does not always survive on a cold start.
    final deviceKnown = micChoice.hasValue || micChoice.hasError;
    // Watched, not read: a rebuilt listener (its transcriber changed) disposes
    // the old one, which closes the mic — the new one has to be started.
    final listener = ref.watch(voiceListenerProvider);

    final shouldRun = enabled && permitted && ready && deviceKnown;
    final key = shouldRun ? '${deviceId ?? "default"}|$hangover' : null;

    // A replaced listener is disposed by its provider, but that stop is not
    // awaited by anyone: remember it, so the next start can wait for it to have
    // let go of the (shared) microphone.
    final previous = _seenListener;
    final replaced = previous != null && !identical(previous, listener);
    if (replaced) _retired.add(previous);
    _seenListener = listener;

    if (key != _activeKey || (key != null && replaced)) {
      _activeKey = key;
      final gen = ++_applyGen;
      // Serialize: an in-flight `_apply` must finish before the next starts,
      // or overlapping stop()/start() calls race the mic handle.
      _applyChain = _applyChain
          .then((_) => _apply(gen, listener, key, deviceId))
          .catchError((Object _) {});
    }

    return VoicePipelineState(
      enabled: enabled,
      running: shouldRun,
      phase: _phase,
      talkKey: ref.watch(listenModeProvider) == ListenMode.pushToTalk
          ? ref.watch(talkKeyProvider)
          : null,
      blockedBy: !enabled
          ? null
          : !permitted
              ? VoiceBlock.permission
              : !ready
                  ? VoiceBlock.engine
                  : null,
    );
  }

  Future<void> _apply(
    int gen,
    VoiceListener listener,
    String? key,
    String? deviceId,
  ) async {
    if (gen != _applyGen) return; // superseded before we ran

    // Their stop is queued behind the dispose that is already closing the mic,
    // so this returns once it has: a late stop would otherwise end the capture
    // we are about to open.
    final retired = List<VoiceListener>.of(_retired);
    _retired.clear();
    for (final old in retired) {
      try {
        await old.stop();
      } catch (_) {/* being disposed — nothing left to stop */}
    }
    await listener.stop();
    await _sub?.cancel();
    _sub = null;
    if (gen != _applyGen) return;

    if (key == null) {
      _phase = VoiceListenerPhase.stopped;
      return;
    }

    _sub = listener.events.listen(_onEvent);
    for (var attempt = 0;; attempt++) {
      try {
        await listener.start(deviceId: deviceId);
        return;
      } catch (_) {
        // start() already logged. The device may simply not be ready yet (a
        // cold start, a headset still waking), so try again a couple of times
        // before giving up.
        if (gen != _applyGen) return; // superseded: the newer attempt owns it
        if (attempt >= _kStartRetries) {
          // Drop back to a blocked state; a newer key must not be clobbered,
          // hence the generation check above.
          _activeKey = null;
          return;
        }
        await Future<void>.delayed(_kStartRetryDelay);
        if (gen != _applyGen) return;
      }
    }
  }

  void _onEvent(VoiceEvent e) {
    switch (e) {
      case VoicePhaseChanged(:final phase):
        _phase = phase;
        state = VoicePipelineState(
          enabled: state.enabled,
          running: state.running,
          phase: phase,
          blockedBy: state.blockedBy,
          talkKey: state.talkKey,
        );
      case VoiceTranscript(:final text, :final trace, :final held):
        unawaited(_dispatch(text, trace, held: held));
      case VoiceBargeIn() || VoiceHoldStarted():
        break; // the reply's own player stops the speaker
    }
  }

  /// A fired command means anything else the listener has queued or in flight is
  /// now stale — drop it so A.V.A doesn't run a backlog of chatter as further
  /// commands. What was said with the talk key [held] is never chatter: all of
  /// it runs.
  Future<void> _dispatch(String text, TraceRecorder trace, {required bool held}) async {
    final fired = await ref
        .read(commandRunnerProvider.notifier)
        .run(text, trace: trace, held: held);
    if (fired && !held) {
      ref
          .read(voiceListenerProvider)
          .discardPending(reason: 'command executed');
    }
  }
}
