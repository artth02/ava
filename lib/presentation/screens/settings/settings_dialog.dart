import 'package:flutter/material.dart';

import '../../../game/presentation/screens/commands_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/ava_theme.dart';
import '../tactical/voice_settings_view.dart';

Future<void> showSettingsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const SettingsDialog(),
  );
}

enum _Section { voice, keybinds }

/// Near-fullscreen settings modal: a left list of sections, a right content
/// pane showing that section's existing screen — Voice
/// ([VoiceSettingsView]) and Keybinds ([CommandsView]) unmodified, just
/// re-hosted here instead of as tactical-panel tabs.
class SettingsDialog extends StatefulWidget {
  const SettingsDialog({super.key});

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  _Section _section = _Section.voice;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);

    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      backgroundColor: AvaTheme.surface,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 220,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 16, 12),
                  child: Text(l10n.sidebarSettings,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 16)),
                ),
                _SectionRow(
                  icon: Icons.graphic_eq,
                  label: l10n.tacticalSettings,
                  selected: _section == _Section.voice,
                  onTap: () => setState(() => _section = _Section.voice),
                ),
                _SectionRow(
                  icon: Icons.keyboard_alt_outlined,
                  label: l10n.tacticalCommands,
                  selected: _section == _Section.keybinds,
                  onTap: () => setState(() => _section = _Section.keybinds),
                ),
              ],
            ),
          ),
          VerticalDivider(width: 1, color: AvaTheme.dividerLow),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _section == _Section.voice
                              ? l10n.tacticalSettings
                              : l10n.tacticalCommands,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 16),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: l10n.traceClose,
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: AvaTheme.dividerLow),
                Expanded(
                  child: switch (_section) {
                    _Section.voice => const VoiceSettingsView(),
                    _Section.keybinds => const CommandsView(),
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionRow extends StatelessWidget {
  const _SectionRow({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        color: selected ? AvaTheme.surfaceHi : Colors.transparent,
        child: Row(
          children: [
            Icon(icon,
                size: 18, color: selected ? AvaTheme.accent : AvaTheme.textDim),
            const SizedBox(width: 12),
            Text(label,
                style: TextStyle(
                  color: selected ? null : AvaTheme.textDim,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                )),
          ],
        ),
      ),
    );
  }
}
