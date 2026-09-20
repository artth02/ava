import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/ava_theme.dart';
import 'tabbed_panel.dart';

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

// Rail geometry: the tab behind the selected row is drawn from these, so the
// rows must be laid out at exactly these sizes.
const double _railWidth = 220;
const double _titleBlock = 64;
const double _rowHeight = 44;
const double _rowGap = 4;
const double _tabLeft = 12;

double _rowTop(int i) => _titleBlock + i * (_rowHeight + _rowGap);

/// Near-fullscreen modal: a left list of sections, a right panel showing the
/// selected section's screen. The selected row is joined to the panel by a
/// curved tab that slides between rows. The panel carries no heading of its
/// own — the selected rail row already names it. Shared by Settings and
/// Configuration.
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
      backgroundColor: AvaTheme.bg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: TabbedPanel(
        railWidth: _railWidth,
        tabTop: _rowTop(_selected),
        tabHeight: _rowHeight,
        tabLeft: _tabLeft,
        rail: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: _titleBlock,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 28),
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ),
            for (var i = 0; i < widget.sections.length; i++)
              Padding(
                padding: const EdgeInsets.only(
                  left: _tabLeft,
                  bottom: _rowGap,
                ),
                child: SizedBox(
                  height: _rowHeight,
                  child: _SectionRow(
                    icon: widget.sections[i].icon,
                    label: widget.sections[i].label,
                    selected: i == _selected,
                    onTap: () => setState(() => _selected = i),
                  ),
                ),
              ),
          ],
        ),
        panel: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 8, 10, 0),
                child: IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: l10n.traceClose,
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
            Expanded(child: section.builder(context)),
          ],
        ),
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
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        mouseCursor: AvaTheme.clickable,
        borderRadius: BorderRadius.circular(10),
        hoverColor: selected ? Colors.transparent : AvaTheme.surface,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? AvaTheme.accent : AvaTheme.textDim,
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  color: selected ? null : AvaTheme.textDim,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
