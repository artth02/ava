import '../../../core/scancode/scancode_map.dart';
import '../../domain/entities/keybind.dart';

/// Result of interpreting a human-readable key string like `"Left Alt + N"`,
/// `"V (Hold)"`, `"Backspace (Hold)"`, `"F5"`, `"Mouse Wheel Up"`.
class ParsedKey {
  const ParsedKey({
    required this.device,
    required this.tokens,
    required this.scancodes,
    required this.isHold,
  });

  final InputDevice device;
  final List<String> tokens;
  final List<int> scancodes;
  final bool isHold;

  bool get isInjectable =>
      device == InputDevice.keyboard &&
      tokens.isNotEmpty &&
      scancodes.length == tokens.length;
}

/// Translates the human notation used in `star_citizen_keybinds.json` into
/// scancode-resolvable tokens. Anything ambiguous (mouse, wheel, key ranges,
/// "respective F-key") parses to a non-injectable [ParsedKey] — never a guess.
class HumanKeyParser {
  const HumanKeyParser();

  static const Map<String, String> _phrase = <String, String>{
    'left alt': 'lalt', 'lalt': 'lalt', 'alt': 'lalt',
    'right alt': 'ralt', 'ralt': 'ralt',
    'left control': 'lctrl', 'left ctrl': 'lctrl', 'lctrl': 'lctrl',
    'ctrl': 'lctrl', 'control': 'lctrl',
    'right control': 'rctrl', 'right ctrl': 'rctrl', 'rctrl': 'rctrl',
    'left shift': 'lshift', 'lshift': 'lshift', 'shift': 'lshift',
    'right shift': 'rshift', 'rshift': 'rshift',
    'spacebar': 'space', 'space': 'space',
    'backspace': 'backspace', 'enter': 'enter', 'return': 'enter',
    'tab': 'tab', 'escape': 'escape', 'esc': 'escape',
    'page up': 'pageup', 'page down': 'pagedown',
    'delete': 'delete', 'del': 'delete', 'insert': 'insert',
    'up arrow': 'up', 'down arrow': 'down',
    'left arrow': 'left', 'right arrow': 'right',
    '[': 'lbracket', 'left bracket': 'lbracket', 'lbracket': 'lbracket',
    ']': 'rbracket', 'right bracket': 'rbracket', 'rbracket': 'rbracket',
  };

  static final RegExp _paren = RegExp(r'\([^)]*\)');
  static final RegExp _simpleKey = RegExp(r'^([a-z]|[0-9]|f[1-9]|f1[0-2])$');

  ParsedKey parse(String raw) {
    final lower = raw.toLowerCase();
    final isHold = lower.contains('hold');

    if (lower.contains('mouse') || lower.contains('wheel')) {
      return ParsedKey(
        device: InputDevice.mouse,
        tokens: const [],
        scancodes: const [],
        isHold: isHold,
      );
    }

    final cleaned = raw.replaceAll(_paren, ' ').trim();

    // Unbounded / descriptive bindings we will not injection-guess.
    if (cleaned.contains('/') ||
        cleaned.contains(',') ||
        lower.contains('arrow keys') ||
        lower.contains('respective')) {
      return ParsedKey(
        device: InputDevice.unknown,
        tokens: const [],
        scancodes: const [],
        isHold: isHold,
      );
    }

    final tokens = <String>[];
    for (final part in cleaned.split('+')) {
      final p = part.trim().toLowerCase();
      if (p.isEmpty) continue;
      final mapped = _phrase[p] ?? (_simpleKey.hasMatch(p) ? p : null);
      if (mapped == null) {
        return ParsedKey(
          device: InputDevice.unknown,
          tokens: const [],
          scancodes: const [],
          isHold: isHold,
        );
      }
      tokens.add(mapped);
    }

    final scancodes = ScancodeMap.resolve(tokens);
    return ParsedKey(
      device: InputDevice.keyboard,
      tokens: tokens,
      scancodes: scancodes ?? const <int>[],
      isHold: isHold,
    );
  }
}
