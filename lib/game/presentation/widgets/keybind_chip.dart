import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../presentation/theme/ava_theme.dart';
import '../../domain/entities/keybind.dart';
import 'key_labels.dart';

/// The raw-input pill for a resolved keybind ("Left Alt + N"), or "—" when
/// unbound — the same visual language used across the Keybinds tab and the
/// Logs tab. Purely visual; wrap in `InkWell` at the call site for a
/// tappable use (e.g. opening the customize dialog).
class KeybindChip extends StatelessWidget {
  const KeybindChip({super.key, required this.bind, this.muted = false});

  final Keybind? bind;

  /// Dimmed outline style for keys that were shown but not pressed.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final b = bind;
    final label = b == null || !b.isBound
        ? '—'
        : keyLabels(b).join(' + ') + (keybindIsHold(b) ? ' (Hold)' : '');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: muted ? null : AvaTheme.surfaceHi,
        border: muted ? Border.all(color: AvaTheme.surfaceHi) : null,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 12, color: muted ? AvaTheme.textDim : null)),
    );
  }
}

/// Injectable / mouse-device / unbound status color + label for [bind].
(Color, String) keybindBadge(AppL10n l10n, Keybind? bind) {
  return (bind == null || !bind.isBound)
      ? (AvaTheme.textDim, l10n.bindingsUnbound)
      : bind.isInjectable
          ? (AvaTheme.ok, l10n.bindingsInjectable)
          : (AvaTheme.warn, bind.device.name);
}

/// The uppercase status label that pairs with [KeybindChip].
class KeybindBadge extends StatelessWidget {
  const KeybindBadge({super.key, required this.bind});

  final Keybind? bind;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final (color, text) = keybindBadge(l10n, bind);
    return Text(text.toUpperCase(),
        style: TextStyle(color: color, fontSize: 10, letterSpacing: 1));
  }
}
