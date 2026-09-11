import 'dart:convert';

import '../../core/text/edit_distance.dart';
import '../../core/text/phonetic.dart';

/// Recognises the "[call]" part of a "[call] + [command]" voice request — the
/// literal word for a ship, or any Star Citizen ship name / nickname.
///
/// Built from `assets/game/data/sc_ships.json`. Matching is accent-insensitive with
/// a small edit-distance tolerance, and the last word of a multi-word name is
/// also accepted (`Andromeda` → `Constellation Andromeda`).
class ShipLexicon {
  ShipLexicon._(this._generic, this._names, this._fuzzy);

  final Set<String> _generic;

  /// Exact (normalised) ship names, nicknames and trailing-word tokens.
  final Set<String> _names;

  /// The same, kept as a list for the edit-distance pass.
  final List<String> _fuzzy;

  int get size => _names.length;

  /// Every recognised call word — the generic term(s) plus all ship
  /// names / nicknames / assistant names. Used to build STT hotwords.
  Iterable<String> get callWords => {..._generic, ..._names};

  factory ShipLexicon.fromJson(String jsonStr) {
    final root = jsonDecode(jsonStr) as Map<String, dynamic>;

    final generic = <String>{
      for (final w in (root['generic'] as List? ?? const []))
        if (_normalize(w.toString()).isNotEmpty) _normalize(w.toString()),
    };

    final names = <String>{
      for (final w in (root['assistant'] as List? ?? const []))
        if (_normalize(w.toString()).isNotEmpty) _normalize(w.toString()),
    };
    for (final entry in (root['ships'] as List? ?? const [])) {
      if (entry is! Map) continue;
      final name = _normalize((entry['name'] ?? '').toString());
      if (name.isEmpty) continue;
      names.add(name);
      final parts = name.split(' ');
      if (parts.length > 1 &&
          parts.last.length >= 3 &&
          !_trailingStopwords.contains(parts.last)) {
        names.add(parts.last);
      }
      for (final a in (entry['aka'] as List? ?? const [])) {
        final na = _normalize(a.toString());
        if (na.isNotEmpty) names.add(na);
      }
    }

    return ShipLexicon._(
      generic,
      names,
      names.where((s) => s.length >= 4).toList(growable: false),
    );
  }

  /// Whether [phrase] (1–3 words) names a ship or is the generic call word.
  bool isCall(String phrase) {
    final n = _normalize(phrase);
    if (n.isEmpty) return false;

    if (_generic.contains(n)) return true;
    if (_names.contains(n)) return true;

    // Fuzzy — tolerate the recogniser mis-spelling a name. Guard against short
    // words matching everything.
    if (n.length < 4) return false;
    final budget = n.length <= 6 ? 1 : 2;
    final nKey = phoneticKey(n);
    for (final cand in _fuzzy) {
      if ((cand.length - n.length).abs() <= budget &&
          levenshtein(n, cand, max: budget) <= budget) {
        return true;
      }
      // Phonetic — "perseus" vs "persius", "gladius" vs "gladios".
      if (nKey.length >= 4 && phoneticKey(cand) == nKey) return true;
    }
    return false;
  }

  /// Generic trim/variant words that must not become standalone call tokens
  /// via the "last word of a multi-word name" rule (e.g. "Retaliator Base",
  /// "Gladius Pirate Edition", "C8X Pisces Expedition").
  static const Set<String> _trailingStopwords = {
    'base', 'edition', 'expedition', 'executive', 'pirate', 'renegade',
    'best', 'show', 'void', 'mk', 'series', 'variant',
  };

  // --- helpers -----------------------------------------------------------

  static const Map<String, String> _accents = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ç': 'c', 'ñ': 'n',
  };

  static String _normalize(String s) {
    final lower = s.toLowerCase().trim();
    final buf = StringBuffer();
    for (final ch in lower.split('')) {
      buf.write(_accents[ch] ?? ch);
    }
    return buf
        .toString()
        .replaceAll(RegExp(r"[^a-z0-9 ]"), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
