import 'package:flutter/material.dart';

import '../theme/ava_theme.dart';

/// A rounded section card for settings screens: a small uppercase [label]
/// (with an optional trailing [action]) over its [children].
///
/// Inputs inside pick up a field fill one tier lighter than the card
/// ([AvaTheme.fieldOnCard]) and rounded corners, via a scoped theme — the
/// app-wide input theme is untouched.
class SettingsCard extends StatelessWidget {
  const SettingsCard({
    super.key,
    required this.label,
    required this.children,
    this.action,
    this.divided = false,
    this.gap = 12,
  });

  final String label;
  final Widget? action;
  final List<Widget> children;

  /// Hairline dividers between [children] (toggle rows) instead of a [gap].
  final bool divided;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hairline = Colors.white.withValues(alpha: 0.06);
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: color),
    );

    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          fillColor: AvaTheme.fieldOnCard,
          border: border(Colors.transparent),
          enabledBorder: border(hairline),
          focusedBorder: border(AvaTheme.accent),
        ),
      ),
      // A Material (not a DecoratedBox) so ListTile ink shows on the card.
      child: Material(
        color: AvaTheme.surfaceHi,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 32,
                child: Row(
                  children: [
                    Text(
                      label.toUpperCase(),
                      style: TextStyle(
                        color: AvaTheme.textDim,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const Spacer(),
                    ?action,
                  ],
                ),
              ),
              SizedBox(height: divided ? 2 : 6),
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  divided
                      ? Divider(height: 1, color: hairline)
                      : SizedBox(height: gap),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A titled on/off row for a [SettingsCard]: title, dim [subtitle], and a
/// switch. The whole row toggles, but only the switch lights up on hover: a
/// tinted row reads as one that opens something.
class SettingsToggleRow extends StatelessWidget {
  const SettingsToggleRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      hoverColor: Colors.transparent,
      value: value,
      onChanged: onChanged,
      title: Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(color: AvaTheme.textDim, fontSize: 12),
      ),
    );
  }
}

/// A [DropdownButtonFormField] with the settings look: full width, hand
/// cursor, rounded menu and a rounded chevron.
class SettingsDropdown<T> extends StatelessWidget {
  const SettingsDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.selectedItemBuilder,
    this.label,
  });

  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final DropdownButtonBuilder? selectedItemBuilder;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      mouseCursor: AvaTheme.clickable,
      initialValue: value,
      isExpanded: true,
      borderRadius: BorderRadius.circular(10),
      dropdownColor: AvaTheme.surfaceHi,
      icon: const Icon(Icons.keyboard_arrow_down_rounded),
      decoration: InputDecoration(isDense: true, labelText: label),
      selectedItemBuilder: selectedItemBuilder,
      items: items,
      onChanged: onChanged,
    );
  }
}
