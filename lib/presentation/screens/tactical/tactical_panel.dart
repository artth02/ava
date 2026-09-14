import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/voice_listener.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/listening_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/ava_state_logo.dart';
import 'console_log_view.dart';
import 'dev_query_field.dart';
import 'mic_level_meter.dart';

/// Right-hand host panel for the active profile (spec §5). Keybinds and
/// Voice moved into the Settings modal — this is just the log stream + its
/// dev command field now.
class TacticalPanel extends ConsumerWidget {
  const TacticalPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Header(),
        Divider(height: 1, color: AvaTheme.dividerLow),
        const Expanded(child: ConsoleLogView()),
        Divider(height: 1, color: AvaTheme.dividerLow),
        const Padding(
          padding: EdgeInsets.all(12),
          child: DevQueryField(),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          // Balances MicLevelMini's trailing width so the centered cluster
          // below sits in the middle of the header, not the middle of the
          // leftover space after it.
          SizedBox(width: 56),
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AvaStateLogo(size: 40),
                  SizedBox(height: 4),
                  _MicIndicator(),
                ],
              ),
            ),
          ),
          MicLevelMini(),
        ],
      ),
    );
  }
}

class _MicIndicator extends ConsumerWidget {
  const _MicIndicator();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final s = ref.watch(voicePipelineProvider);

    final (IconData icon, Color color, String text) = switch (s) {
      _ when !s.enabled => (Icons.mic_off, AvaTheme.textDim, l10n.micIdle),
      _ when s.blockedBy == VoiceBlock.permission =>
        (Icons.mic_off, AvaTheme.warn, l10n.micBlocked),
      _ when s.blockedBy == VoiceBlock.engine =>
        (Icons.mic_none, AvaTheme.textDim, l10n.micNoEngine),
      _ => switch (s.phase) {
          VoiceListenerPhase.hearing =>
            (Icons.graphic_eq, AvaTheme.ok, l10n.micHearing),
          VoiceListenerPhase.transcribing =>
            (Icons.pending, AvaTheme.accent, l10n.micTranscribing),
          VoiceListenerPhase.listening =>
            (Icons.mic, AvaTheme.ok, l10n.micListening),
          VoiceListenerPhase.stopped =>
            (Icons.mic_off, AvaTheme.textDim, l10n.micIdle),
        },
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(color: color, fontSize: 11)),
      ],
    );
  }
}
