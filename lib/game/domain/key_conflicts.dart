import '../../core/platform/hold_key.dart';
import 'entities/keybind.dart';
import 'intent_catalog.dart';

/// What the pilot's keybindings already use [key] for, as names to show: the
/// key on its own first, then combinations it is part of, each name once.
List<String> bindingsUsing(HoldKey key, Iterable<Keybind> bindings) {
  final alone = <String>{};
  final combined = <String>{};
  for (final b in bindings) {
    if (!b.isBound) continue;
    if (key.isMouse) {
      if (_usesMouse(key.token, b.rawInput)) alone.add(_nameOf(b.action));
    } else if (b.keyTokens.contains(key.token)) {
      (b.keyTokens.length == 1 ? alone : combined).add(_nameOf(b.action));
    }
  }
  return {...alone, ...combined}.toList();
}

/// Mouse bindings keep no tokens, only what was written: `mo1_mouse4` in a
/// player's file, "Middle Mouse Button" in the defaults.
bool _usesMouse(String token, String raw) {
  final r = raw.toLowerCase();
  return RegExp('(^|[^a-z0-9])$token(?![0-9])').hasMatch(r) ||
      (token == 'mouse3' && r.contains('middle mouse'));
}

String _nameOf(String action) {
  for (final spec in kIntentCatalog) {
    if (spec.bindingIds.contains(action)) return spec.label;
  }
  final words = action.replaceFirst(RegExp('^v_'), '').replaceAll('_', ' ').trim();
  return words.isEmpty ? action : '${words[0].toUpperCase()}${words.substring(1)}';
}
