/// What the game data lacks about places, written by hand
/// (`assets/game/data/sc_places.json`): one short line per well-known place,
/// other names it goes by ("Stanton I" for Hurston), and a place the data
/// doesn't list at all (Delamar).
library;

import 'dart:convert';

import '../../../core/text/normalize.dart';

class PlaceNote {
  const PlaceNote({
    required this.name,
    required this.line,
    this.aliases = const [],
    this.kind,
    this.parent,
  });

  /// The place's name in the game data.
  final String name;

  /// A whole sentence saying what it is like, around ten words.
  final String line;

  /// Other names for it. One that is another entry of the data ("Pyro II" is
  /// Monox) means this place.
  final List<String> aliases;

  /// Set together, for a place the data doesn't list: what it is and which
  /// place holds it.
  final String? kind;
  final String? parent;
}

class PlaceGuide {
  PlaceGuide(this.notes, {this.uncounted = const {}}) {
    final seen = <String>{};
    for (final n in notes) {
      if (n.name.trim().isEmpty || n.line.trim().isEmpty) {
        throw FormatException('Place note without a name or line: "${n.name}"');
      }
      if ((n.kind == null) != (n.parent == null)) {
        throw FormatException('Place note "${n.name}" needs both kind and parent, or neither');
      }
      for (final name in [n.name, ...n.aliases]) {
        if (!seen.add(normalizeName(name))) {
          throw FormatException('Two place notes answer to "$name"');
        }
      }
    }
  }

  factory PlaceGuide.fromJson(String source) {
    final root = jsonDecode(source);
    if (root is! Map<String, dynamic> || root['places'] is! List) {
      throw const FormatException('sc_places.json: expected {"places": [...]}');
    }
    String text(Map<String, dynamic> m, String key) {
      final v = m[key];
      if (v is! String) throw FormatException('sc_places.json: "$key" must be text in $m');
      return v;
    }

    final uncounted = root['uncounted'] as List? ?? const [];
    return PlaceGuide(uncounted: {for (final n in uncounted) normalizeName(n as String)}, [
      for (final m in (root['places'] as List).cast<Map<String, dynamic>>())
        PlaceNote(
          name: text(m, 'name'),
          line: text(m, 'line'),
          aliases: [for (final a in (m['aliases'] as List? ?? const [])) a as String],
          kind: m['kind'] as String?,
          parent: m['parent'] as String?,
        ),
    ]);
  }

  /// No notes: places answer from the game data alone.
  const PlaceGuide.none()
      : notes = const [],
        uncounted = const {};

  /// The key the guide travels under in the game data's meta table: the
  /// daily price build copies the repo's file there, so a new line reaches
  /// installed apps without a release.
  static const String metaKey = 'placeGuide';

  final List<PlaceNote> notes;

  /// Entries of the data left out when a system's planets are counted: the
  /// star map lists a "Green" in Stanton that is no planet.
  final Set<String> uncounted;
}

const _numbers = {
  'i': ('1', 'one'),
  'ii': ('2', 'two'),
  'iii': ('3', 'three'),
  'iv': ('4', 'four'),
  'v': ('5', 'five'),
  'vi': ('6', 'six'),
  'vii': ('7', 'seven'),
  'viii': ('8', 'eight'),
  'ix': ('9', 'nine'),
  'x': ('10', 'ten'),
};

/// How a numbered place is said or typed: "nyx i" is "nyx 1" and "nyx one"
/// too. Empty for a name that doesn't end in a roman numeral.
List<String> numberedForms(String nameNorm) {
  final words = nameNorm.split(' ');
  if (words.length < 2) return const [];
  final number = _numbers[words.last];
  if (number == null) return const [];
  final base = words.sublist(0, words.length - 1).join(' ');
  return ['$base ${number.$1}', '$base ${number.$2}'];
}
