/// Star Citizen key-token -> IBM PC **Set 1** (XT) make-code translation.
///
/// A.V.A injects `KEYEVENTF_SCANCODE` events (ADR-05) because CryEngine's input
/// layer ignores some synthetic virtual-key events. Values here are the make
/// codes; extended keys (arrow cluster, right-hand modifiers, nav block) carry
/// the [kExtendedBit] so the Windows injector can set `KEYEVENTF_EXTENDEDKEY`.
library;

/// Marker OR-ed into a scancode to flag an E0-prefixed extended key.
/// Not a real hardware bit — an A.V.A transport convention.
const int kExtendedBit = 0x100;

int _ext(int code) => code | kExtendedBit;

/// Returns the raw 8-bit make code (strips [kExtendedBit]).
int rawScancode(int v) => v & 0xFF;

/// Whether [v] was flagged extended by [ScancodeMap].
bool isExtendedScancode(int v) => (v & kExtendedBit) != 0;

/// Immutable token -> scancode table. Tokens are lowercase, matching the
/// normalised output of the `actionmaps.xml` parser.
class ScancodeMap {
  const ScancodeMap._();

  static const Map<String, int> _table = <String, int>{
    // row 1
    'escape': 0x01, 'esc': 0x01,
    '1': 0x02, '2': 0x03, '3': 0x04, '4': 0x05, '5': 0x06,
    '6': 0x07, '7': 0x08, '8': 0x09, '9': 0x0A, '0': 0x0B,
    'minus': 0x0C, 'equals': 0x0D, 'backspace': 0x0E, 'tab': 0x0F,
    // row 2
    'q': 0x10, 'w': 0x11, 'e': 0x12, 'r': 0x13, 't': 0x14, 'y': 0x15,
    'u': 0x16, 'i': 0x17, 'o': 0x18, 'p': 0x19,
    'lbracket': 0x1A, 'rbracket': 0x1B, 'enter': 0x1C, 'return': 0x1C,
    // row 3
    'lctrl': 0x1D,
    'a': 0x1E, 's': 0x1F, 'd': 0x20, 'f': 0x21, 'g': 0x22, 'h': 0x23,
    'j': 0x24, 'k': 0x25, 'l': 0x26,
    'semicolon': 0x27, 'apostrophe': 0x28, 'grave': 0x29,
    // row 4
    'lshift': 0x2A, 'backslash': 0x2B,
    'z': 0x2C, 'x': 0x2D, 'c': 0x2E, 'v': 0x2F, 'b': 0x30, 'n': 0x31, 'm': 0x32,
    'comma': 0x33, 'period': 0x34, 'slash': 0x35, 'rshift': 0x36,
    // row 5
    'np_multiply': 0x37, 'lalt': 0x38, 'space': 0x39, 'capslock': 0x3A,
    // function
    'f1': 0x3B, 'f2': 0x3C, 'f3': 0x3D, 'f4': 0x3E, 'f5': 0x3F, 'f6': 0x40,
    'f7': 0x41, 'f8': 0x42, 'f9': 0x43, 'f10': 0x44, 'f11': 0x57, 'f12': 0x58,
    'numlock': 0x45, 'scrolllock': 0x46,
    // keypad
    'np_7': 0x47, 'np_8': 0x48, 'np_9': 0x49, 'np_subtract': 0x4A,
    'np_4': 0x4B, 'np_5': 0x4C, 'np_6': 0x4D, 'np_add': 0x4E,
    'np_1': 0x4F, 'np_2': 0x50, 'np_3': 0x51, 'np_0': 0x52, 'np_period': 0x53,
  };

  /// Extended (E0-prefixed) keys.
  static final Map<String, int> _extended = <String, int>{
    'rctrl': _ext(0x1D),
    'ralt': _ext(0x38),
    'np_enter': _ext(0x1C),
    'np_divide': _ext(0x35),
    'up': _ext(0x48),
    'down': _ext(0x50),
    'left': _ext(0x4B),
    'right': _ext(0x4D),
    'home': _ext(0x47),
    'end': _ext(0x4F),
    'pageup': _ext(0x49),
    'pagedown': _ext(0x51),
    'insert': _ext(0x52),
    'delete': _ext(0x53),
  };

  /// Aliases from Star Citizen notation to canonical tokens above.
  static const Map<String, String> _aliases = <String, String>{
    'lctrl': 'lctrl', 'rctrl': 'rctrl',
    'lshift': 'lshift', 'rshift': 'rshift',
    'lalt': 'lalt', 'ralt': 'ralt',
    'pgup': 'pageup', 'pgdn': 'pagedown', 'del': 'delete', 'ins': 'insert',
    'esc': 'escape', 'ret': 'enter',
    'np_divide': 'np_divide', 'np_multiply': 'np_multiply',
  };

  /// Look up a single token. Returns null when unmapped (caller must treat the
  /// binding as non-injectable — no silent substitution).
  static int? lookup(String token) {
    final t = _aliases[token.toLowerCase()] ?? token.toLowerCase();
    return _table[t] ?? _extended[t];
  }

  /// Resolve an ordered token list. Returns null if ANY token is unmapped.
  static List<int>? resolve(List<String> tokens) {
    final out = <int>[];
    for (final token in tokens) {
      final code = lookup(token);
      if (code == null) return null;
      out.add(code);
    }
    return out;
  }
}
