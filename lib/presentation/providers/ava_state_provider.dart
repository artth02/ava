import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../core/audio/voice_listener.dart';
import '../../game/domain/usecases/execute_voice_command.dart';
import 'listening_providers.dart';

/// The HUD's 5 states (spec's visual state machine), derived from providers
/// that today live in three unrelated places — the voice pipeline's phase,
/// the last command outcome, and TTS playback — with no single source
/// combining them until now.
enum AvaVisualState { idle, listening, processing, executed, speaking }

/// Color for the [AvaVisualState.executed] blink. Yellow is reserved for a
/// future conversational/no-injection [CommandOutcome] that doesn't exist
/// yet (see docs/lore-rag-plan.md) — nothing produces it today.
enum AvaOutcomeColor { green, yellow, red }

AvaOutcomeColor? avaOutcomeColorFor(CommandOutcome? outcome) {
  if (outcome == null) return null;
  return outcome == CommandOutcome.executed
      ? AvaOutcomeColor.green
      : AvaOutcomeColor.red;
}

/// True while a spoken confirmation is actively playing
/// ([ConfirmationSpeaker.speak] in voice_providers.dart).
final isSpeakingProvider = StateProvider<bool>((ref) => false);

/// Most recent command outcome, held for [LastCommandOutcomeNotifier.holdDuration]
/// then cleared automatically so the `executed` visual state reverts on its
/// own without any widget needing its own timer.
final lastCommandOutcomeProvider =
    NotifierProvider<LastCommandOutcomeNotifier, CommandOutcome?>(
        LastCommandOutcomeNotifier.new);

class LastCommandOutcomeNotifier extends Notifier<CommandOutcome?> {
  static const holdDuration = Duration(milliseconds: 1500);
  Timer? _timer;

  @override
  CommandOutcome? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void report(CommandOutcome outcome) {
    _timer?.cancel();
    state = outcome;
    _timer = Timer(holdDuration, () => state = null);
  }
}

/// Combines the voice pipeline phase, the last command outcome, and TTS
/// playback into the single state [AvaStateLogo] renders. Depends only on
/// app-wide providers — no widget/window-specific state — so it works
/// identically wherever it's watched from (today: the sidebar; later: a
/// standalone overlay window, unchanged).
final avaVisualStateProvider = Provider<AvaVisualState>((ref) {
  if (ref.watch(isSpeakingProvider)) return AvaVisualState.speaking;
  if (ref.watch(lastCommandOutcomeProvider) != null) {
    return AvaVisualState.executed;
  }

  final phase = ref.watch(voicePipelineProvider).phase;
  return switch (phase) {
    VoiceListenerPhase.transcribing => AvaVisualState.processing,
    // `listening` = armed but silent; only `hearing` means real speech is
    // actually being picked up. Silence should show the idle mark, not a
    // wave with nothing driving it.
    VoiceListenerPhase.hearing => AvaVisualState.listening,
    VoiceListenerPhase.listening ||
    VoiceListenerPhase.stopped =>
      AvaVisualState.idle,
  };
});
