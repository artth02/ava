import '../../domain/entities/keybind.dart';

/// Player-facing labels for keys, for keycaps and chips. Bindings arrive in
/// three notations — `actionmaps.xml` (`kb1_rctrl+rbracket`), the bundled
/// defaults (`Right Ctrl + [`) and user overrides (either) — but the canonical
/// [Keybind.keyTokens] (`rctrl`, `rbracket`) are the same for all of them, so
/// labels are derived from those; only bindings with no tokens (mouse,
/// joystick, anything the key parser refused) fall back to the raw text.

const Map<String, String> _names = <String, String>{
  // modifiers — the side matters to the game, so it is always spelled out
  'lctrl': 'Left Ctrl', 'rctrl': 'Right Ctrl',
  'lalt': 'Left Alt', 'ralt': 'Right Alt',
  'lshift': 'Left Shift', 'rshift': 'Right Shift',
  'ctrl': 'Ctrl', 'control': 'Ctrl', 'alt': 'Alt', 'shift': 'Shift',
  // whitespace / editing
  'space': 'Space', 'spacebar': 'Space',
  'enter': 'Enter', 'return': 'Enter', 'ret': 'Enter',
  'escape': 'Esc', 'esc': 'Esc',
  'backspace': 'Backspace', 'tab': 'Tab',
  'capslock': 'Caps Lock', 'numlock': 'Num Lock', 'scrolllock': 'Scroll Lock',
  'insert': 'Insert', 'ins': 'Insert', 'delete': 'Delete', 'del': 'Delete',
  // navigation
  'up': '↑', 'down': '↓', 'left': '←', 'right': '→',
  'home': 'Home', 'end': 'End',
  'pageup': 'Page Up', 'pgup': 'Page Up',
  'pagedown': 'Page Down', 'pgdn': 'Page Down',
  // punctuation
  'lbracket': '[', 'rbracket': ']',
  'minus': '-', 'equals': '=',
  'semicolon': ';', 'apostrophe': "'", 'grave': '`',
  'comma': ',', 'period': '.', 'slash': '/', 'backslash': r'\',
  // keypad
  'np_multiply': 'Num *', 'np_subtract': 'Num -', 'np_add': 'Num +',
  'np_divide': 'Num /', 'np_period': 'Num .', 'np_enter': 'Num Enter',
  // mouse wheel
  'mwheel_up': 'Wheel Up', 'mwheel_down': 'Wheel Down',
};

final RegExp _keypadDigit = RegExp(r'^np_(\d)$');
final RegExp _letterDigit = RegExp(r'([a-z])(\d)');
final RegExp _deviceHead = RegExp(r'^(kb|mo|js|gp)(\d+)_', caseSensitive: false);
final RegExp _parenthetical = RegExp(r'\([^)]*\)');

/// The label for one key token (`rbracket` -> `]`, `rctrl` -> `Right Ctrl`,
/// `n` -> `N`, `np_7` -> `Num 7`). Tokens it does not know are prettified
/// (`button3` -> `Button 3`) rather than dropped.
String keyLabel(String token) {
  final t = token.trim().toLowerCase();
  final named = _names[t];
  if (named != null) return named;
  if (t.length == 1) return t.toUpperCase(); // a letter, digit or symbol
  if (RegExp(r'^f\d{1,2}$').hasMatch(t)) return t.toUpperCase(); // F1..F12
  final pad = _keypadDigit.firstMatch(t);
  if (pad != null) return 'Num ${pad.group(1)}';
  return _prettify(t);
}

String _prettify(String t) => t
    .replaceAllMapped(_letterDigit, (m) => '${m.group(1)} ${m.group(2)}')
    .split(RegExp(r'[_\s]+'))
    .where((w) => w.isNotEmpty)
    .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
    .join(' ');

/// The keycap labels for [bind], in press order (modifiers first).
List<String> keyLabels(Keybind bind) {
  if (bind.keyTokens.isNotEmpty) {
    return [for (final t in bind.keyTokens) keyLabel(t)];
  }

  // No canonical tokens: mouse / joystick / unparsed. Show what was written,
  // tidied — drop the "(Hold)" note and the "kb1_"-style device prefix.
  var raw = bind.rawInput.replaceAll(_parenthetical, ' ').trim();
  String? device;
  final head = _deviceHead.firstMatch(raw);
  if (head != null) {
    final kind = head.group(1)!.toLowerCase();
    if (kind == 'js' || kind == 'gp') {
      device = '${kind == 'js' ? 'Joy' : 'Pad'} ${head.group(2)}';
    }
    raw = raw.substring(head.end);
  }
  final parts = raw
      .split('+')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      // Human wording ("Left Mouse Button") is already a label.
      .map((p) => p.contains(' ') ? p : keyLabel(p))
      .toList();
  if (device != null && parts.isNotEmpty) parts[0] = '$device ${parts[0]}';
  return parts;
}

/// Whether [bind] is a press-and-hold binding.
bool keybindIsHold(Keybind bind) =>
    bind.holdMs != null || bind.rawInput.toLowerCase().contains('hold');
