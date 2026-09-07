import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../theme/ava_theme.dart';
import 'console_log_view.dart';
import 'dev_query_field.dart';
import 'keybind_search_view.dart';
import 'voice_settings_view.dart';

enum _Tab { console, keybinds, settings }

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
            _Tab.keybinds => const KeybindSearchView(),
            _Tab.settings => const VoiceSettingsView(),
          },
        ),
        if (tab != _Tab.settings) ...[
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
    final listening = ref.watch(micListeningProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          _MicIndicator(active: listening),
          const SizedBox(width: 16),
          _TabButton(
            label: l10n.tacticalConsole,
            selected: tab == _Tab.console,
            onTap: () => ref.read(_tabProvider.notifier).state = _Tab.console,
          ),
          _TabButton(
            label: l10n.tacticalKeybinds,
            selected: tab == _Tab.keybinds,
            onTap: () => ref.read(_tabProvider.notifier).state = _Tab.keybinds,
          ),
          _TabButton(
            label: l10n.tacticalSettings,
            selected: tab == _Tab.settings,
            onTap: () => ref.read(_tabProvider.notifier).state = _Tab.settings,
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
        ),
        child: Text(label.toUpperCase(),
            style: const TextStyle(fontSize: 11, letterSpacing: 1.5)),
      ),
    );
  }
}

class _MicIndicator extends StatelessWidget {
  const _MicIndicator({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final color = active ? AvaTheme.ok : AvaTheme.textDim;
    return Row(
      children: [
        Icon(active ? Icons.mic : Icons.mic_off, size: 16, color: color),
        const SizedBox(width: 6),
        Text(active ? l10n.micListening : l10n.micIdle,
            style: TextStyle(color: color, fontSize: 11)),
      ],
    );
  }
}
