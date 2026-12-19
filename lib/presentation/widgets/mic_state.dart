import 'package:flutter/material.dart';

import '../../core/audio/voice_listener.dart';
import '../../l10n/app_localizations.dart';
import '../providers/listening_providers.dart';
import '../theme/ava_theme.dart';

/// What the mic is doing, as an icon, a colour and a word: the sidebar's
/// status block and the main page's dock both show it.
({IconData icon, Color color, String text}) micStateOf(
    VoicePipelineState state, AppL10n l10n) {
  return switch (state) {
    _ when !state.enabled =>
      (icon: Icons.mic_off, color: AvaTheme.textDim, text: l10n.micIdle),
    _ when state.blockedBy == VoiceBlock.permission =>
      (icon: Icons.mic_off, color: AvaTheme.warn, text: l10n.micBlocked),
    _ when state.blockedBy == VoiceBlock.engine =>
      (icon: Icons.mic_none, color: AvaTheme.textDim, text: l10n.micNoEngine),
    _ => switch (state.phase) {
        VoiceListenerPhase.hearing =>
          (icon: Icons.graphic_eq, color: AvaTheme.ok, text: l10n.micHearing),
        VoiceListenerPhase.transcribing => (
            icon: Icons.pending,
            color: AvaTheme.accent,
            text: l10n.micTranscribing
          ),
        VoiceListenerPhase.listening when state.talkKey != null => (
            icon: Icons.mic_none,
            color: AvaTheme.ok,
            text: l10n.micHoldToTalk(state.talkKey!.label)
          ),
        VoiceListenerPhase.listening =>
          (icon: Icons.mic, color: AvaTheme.ok, text: l10n.micListening),
        VoiceListenerPhase.stopped =>
          (icon: Icons.mic_off, color: AvaTheme.textDim, text: l10n.micIdle),
      },
  };
}
