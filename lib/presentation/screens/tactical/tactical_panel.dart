import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/voice_listener.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/listening_providers.dart';
import '../../theme/ava_theme.dart';
import '../../../game/presentation/screens/commands_view.dart';
import 'console_log_view.dart';
import 'dev_query_field.dart';
import '../../../game/presentation/screens/keybind_search_view.dart';
import 'mic_level_meter.dart';
import 'voice_settings_view.dart';

enum _Tab { console, commands, keybinds, settings }

final _tabProvider = StateProvider<_Tab>((_) => _Tab.console);

/// Right-hand host panel for the active profile (spec §5).
class TacticalPanel extends ConsumerWidget {
  const TacticalPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(_tabProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(tab: tab),
        const Divider(height: 1),
        Expanded(
          child: switch (tab) {
            _Tab.console => const ConsoleLogView(),
            _Tab.commands => const CommandsView(),
            _Tab.keybinds => const KeybindSearchView(),
            _Tab.settings => const VoiceSettingsView(),
          },
        ),
        if (tab == _Tab.console || tab == _Tab.keybinds) ...[
          const Divider(height: 1),
          const Padding(
            padding: EdgeInsets.all(12),
            child: DevQueryField(),
          ),
        ],
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.tab});

  final _Tab tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          const _MicIndicator(),
          const MicLevelMini(),
          const SizedBox(width: 12),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: Row(
                children: [
                  _TabButton(
                    label: l10n.tacticalConsole,
                    selected: tab == _Tab.console,
                    onTap: () =>
                        ref.read(_tabProvider.notifier).state = _Tab.console,
                  ),
                  _TabButton(
                    label: l10n.tacticalCommands,
                    selected: tab == _Tab.commands,
                    onTap: () =>
                        ref.read(_tabProvider.notifier).state = _Tab.commands,
                  ),
                  _TabButton(
                    label: l10n.tacticalKeybinds,
                    selected: tab == _Tab.keybinds,
                    onTap: () =>
                        ref.read(_tabProvider.notifier).state = _Tab.keybinds,
                  ),
                  _TabButton(
                    label: l10n.tacticalSettings,
                    selected: tab == _Tab.settings,
                    onTap: () =>
                        ref.read(_tabProvider.notifier).state = _Tab.settings,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: selected ? AvaTheme.accent : AvaTheme.textDim,
          backgroundColor:
              selected ? AvaTheme.surfaceHi : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          minimumSize: const Size(0, 36),
        ),
        child: Text(label.toUpperCase(),
            style: const TextStyle(fontSize: 11, letterSpacing: 1.2)),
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
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(color: color, fontSize: 11)),
      ],
    );
  }
}
