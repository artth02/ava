import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/fake_microphone_service.dart';
import '../../core/audio/fake_speech_transcriber.dart';
import '../../core/audio/mic_level_probe.dart';
import '../../core/audio/record_microphone_service.dart';
import '../../core/audio/speech_transcriber.dart';
import '../../core/audio/voice_listener.dart';
import '../../core/audio/whisper_cli_transcriber.dart';
import 'app_providers.dart';
import 'audio_providers.dart';
import 'voice_providers.dart';

// ---------------------------------------------------------------------------
// Speech-to-text engine
// ---------------------------------------------------------------------------

final speechTranscriberProvider = Provider<SpeechTranscriber>((ref) {
  final isDesktop =
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  return isDesktop
      ? WhisperCliTranscriber(log: ref.watch(consoleLogProvider))
      : FakeSpeechTranscriber(ready: false);
});

/// Whether the STT engine (whisper binary + model) is usable. Invalidate to
/// re-check after installing the model.
final speechReadyProvider = FutureProvider<bool>(
  (ref) => ref.watch(speechTranscriberProvider).isReady(),
);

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

// ---------------------------------------------------------------------------
// The listening loop
// ---------------------------------------------------------------------------

final voiceListenerProvider = Provider<VoiceListener>((ref) {
  final listener = VoiceListener(
    mic: ref.watch(microphoneServiceProvider),
    transcriber: ref.watch(speechTranscriberProvider),
    log: ref.watch(consoleLogProvider),
  );
  ref.onDispose(listener.dispose);
  return listener;
});

/// Live mic RMS (0..1) from the running pipeline. Idle (last value / 0) when
/// continuous listening is off — the settings meter falls back to its own
/// [MicLevelProbe] then.
final voiceInputLevelsProvider = StreamProvider<double>(
  (ref) => ref.watch(voiceListenerProvider).levels,
);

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

class VoicePipelineState {
  const VoicePipelineState({
    required this.enabled,
    required this.running,
    required this.phase,
    this.blockedBy,
  });

  final bool enabled;
  final bool running;
  final VoiceListenerPhase phase;
  final VoiceBlock? blockedBy;
}

/// Owns the capture→STT→command wiring. Something visible must `watch` this for
/// it to stay alive — the header mic indicator does.
final voicePipelineProvider =
    NotifierProvider<VoicePipeline, VoicePipelineState>(VoicePipeline.new);

class VoicePipeline extends Notifier<VoicePipelineState> {
  StreamSubscription<VoiceEvent>? _sub;
  String? _activeKey;
  VoiceListenerPhase _phase = VoiceListenerPhase.stopped;

  @override
  VoicePipelineState build() {
    ref.onDispose(() {
      _sub?.cancel();
      _sub = null;
    });

    final enabled = ref.watch(continuousListeningProvider);
    final permitted =
        ref.watch(micPermissionProvider).valueOrNull ?? false;
    final ready = ref.watch(speechReadyProvider).valueOrNull ?? false;
    final deviceId = ref.watch(selectedMicProvider).valueOrNull?.id;
    final lang = ref.watch(assistantLanguageProvider);

    final shouldRun = enabled && permitted && ready;
    final key = shouldRun ? '${deviceId ?? "default"}|${lang.iso6391}' : null;

    if (key != _activeKey) {
      _activeKey = key;
      Future.microtask(() => _apply(key, deviceId, lang.iso6391));
    }

    return VoicePipelineState(
      enabled: enabled,
      running: shouldRun,
      phase: _phase,
      blockedBy: !enabled
          ? null
          : !permitted
              ? VoiceBlock.permission
              : !ready
                  ? VoiceBlock.engine
                  : null,
    );
  }

  Future<void> _apply(String? key, String? deviceId, String iso) async {
    final listener = ref.read(voiceListenerProvider);
    await listener.stop();
    await _sub?.cancel();
    _sub = null;

    if (key == null) {
      _phase = VoiceListenerPhase.stopped;
      return;
    }

    _sub = listener.events.listen(_onEvent);
    try {
      await listener.start(deviceId: deviceId, language: iso);
    } catch (_) {
      // start() already logged; drop back to a blocked state.
      _activeKey = null;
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
        );
      case VoiceTranscript(:final text):
        // ExecuteVoiceCommand logs the transcript itself.
        ref.read(commandRunnerProvider.notifier).run(text);
    }
  }
}
