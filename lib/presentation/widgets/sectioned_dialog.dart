import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/ava_theme.dart';

class DialogSection {
  const DialogSection({
    required this.icon,
    required this.label,
    required this.builder,
  });

  final IconData icon;
  final String label;
  final WidgetBuilder builder;
}

/// Near-fullscreen modal: a left list of sections, a right pane showing the
/// selected section's screen. Shared by Settings and Configuration.
class SectionedDialog extends StatefulWidget {
  SectionedDialog({super.key, required this.title, required this.sections})
      : assert(sections.isNotEmpty, 'SectionedDialog needs at least one section');

  final String title;
  final List<DialogSection> sections;

  @override
  State<SectionedDialog> createState() => _SectionedDialogState();
}

class _SectionedDialogState extends State<SectionedDialog> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final section = widget.sections[_selected];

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
                  child: Text(widget.title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 16)),
                ),
                for (var i = 0; i < widget.sections.length; i++)
                  _SectionRow(
                    icon: widget.sections[i].icon,
                    label: widget.sections[i].label,
                    selected: i == _selected,
                    onTap: () => setState(() => _selected = i),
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
                          section.label,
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
                Expanded(child: section.builder(context)),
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
      mouseCursor: AvaTheme.clickable,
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
