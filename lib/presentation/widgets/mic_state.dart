import 'package:flutter/material.dart';

import '../../core/audio/voice_listener.dart';
import '../../l10n/app_localizations.dart';
import '../providers/listening_providers.dart';
import '../theme/ava_theme.dart';

/// What the mic is doing, as an icon, a colour, a word and a line about how
/// it listens: the sidebar's voice card. A blocked microphone or a missing
/// speech model is the card's to explain.
({IconData icon, Color color, String title, String detail}) micStateOf(
    VoicePipelineState state, AppL10n l10n) {
  final key = state.talkKey;
  final mode =
      key == null ? l10n.listenAlwaysOn : l10n.micHoldToTalk(key.label);
  return switch (state) {
    _ when !state.enabled => (
        icon: Icons.mic_off,
        color: AvaTheme.textDim,
        title: l10n.micOff,
        detail: l10n.micOffHint
      ),
    // Still being looked into, or about to be explained as a problem.
    _ when state.blockedBy != null => (
        icon: Icons.mic_none,
        color: AvaTheme.textDim,
        title: l10n.micStarting,
        detail: mode
      ),
    _ => switch (state.phase) {
        VoiceListenerPhase.hearing => (
            icon: Icons.graphic_eq,
            color: AvaTheme.ok,
            title: l10n.micHearing,
            detail: mode
          ),
        VoiceListenerPhase.transcribing => (
            icon: Icons.pending,
            color: AvaTheme.accent,
            title: l10n.micTranscribing,
            detail: mode
          ),
        VoiceListenerPhase.listening => (
            icon: key == null ? Icons.mic : Icons.mic_none,
            color: AvaTheme.ok,
            title: l10n.micListening,
            detail: mode
          ),
        VoiceListenerPhase.stopped => (
            icon: Icons.mic_off,
            color: AvaTheme.textDim,
            title: l10n.micIdle,
            detail: mode
          ),
      },
  };
}
