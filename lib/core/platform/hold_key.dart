import '../scancode/scancode_map.dart';

/// A key or mouse button held to talk.
///
/// [token] names it the way `ScancodeMap` does (a place on the keyboard, so it
/// doesn't depend on the layout), or is one of [kMouseTokens]. [label] is what
/// is printed on it for this pilot.
class HoldKey {
  HoldKey({required this.token, required this.label}) {
    if (!kMouseTokens.contains(token) && ScancodeMap.lookup(token) == null) {
      throw FormatException('Not a key that can be held', token);
    }
    if (label.trim().isEmpty) throw const FormatException('A key needs a label');
  }

  /// The value [stored] holds; throws [FormatException] on anything else.
  factory HoldKey.parse(String stored) {
    final bar = stored.indexOf('|');
    if (bar <= 0) throw FormatException('Not a stored key', stored);
    return HoldKey(token: stored.substring(0, bar), label: stored.substring(bar + 1));
  }

  /// Free in the game's default keybindings, alone and in combinations.
  static final period = HoldKey(token: 'period', label: '.');

  static const kMouseTokens = {'mouse3', 'mouse4', 'mouse5'};

  final String token;
  final String label;

  String get stored => '$token|$label';

  bool get isMouse => kMouseTokens.contains(token);

  /// Whether pressing it is part of typing or editing text. Only mouse buttons
  /// and function keys never are (Shift and Ctrl write capitals and copy).
  bool get isForTyping => !isMouse && !RegExp(r'^f\d+$').hasMatch(token);

  @override
  bool operator ==(Object other) =>
      other is HoldKey && other.token == token && other.label == label;

  @override
  int get hashCode => Object.hash(token, label);

  @override
  String toString() => 'HoldKey($stored)';
}
