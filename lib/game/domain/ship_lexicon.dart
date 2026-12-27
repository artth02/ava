import 'dart:convert';

import '../../core/text/edit_distance.dart';
import '../../core/text/normalize.dart';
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
        if (normalizeName(w.toString()).isNotEmpty) normalizeName(w.toString()),
    };

    final names = <String>{
      for (final w in (root['assistant'] as List? ?? const []))
        if (normalizeName(w.toString()).isNotEmpty) normalizeName(w.toString()),
    };
    for (final entry in (root['ships'] as List? ?? const [])) {
      if (entry is! Map) continue;
      final name = normalizeName((entry['name'] ?? '').toString());
      if (name.isEmpty) continue;
      names.add(name);
      final parts = name.split(' ');
      if (parts.length > 1 &&
          parts.last.length >= 3 &&
          !_trailingStopwords.contains(parts.last)) {
        names.add(parts.last);
      }
      for (final a in (entry['aka'] as List? ?? const [])) {
        final na = normalizeName(a.toString());
        if (na.isNotEmpty) names.add(na);
      }
    }

    return ShipLexicon._(
      generic,
      names,
      names.where((s) => s.length >= 4).toList(growable: false),
    );
  }

  /// This lexicon with [words] also answering to the assistant's call (a
  /// persona's name). The words are matched like every other name: exactly,
  /// then by near spelling and sound when four letters or more. Nothing
  /// changes when [words] is empty.
  ShipLexicon withCallWords(Iterable<String> words) {
    final extra = {
      for (final w in words)
        if (normalizeName(w).isNotEmpty) normalizeName(w),
    };
    if (extra.isEmpty) return this;
    final names = {..._names, ...extra};
    return ShipLexicon._(_generic, names, names.where((s) => s.length >= 4).toList(growable: false));
  }

  /// Whether [phrase] is a call word exactly as listed (no near spelling).
  bool isExactCall(String phrase) {
    final n = normalizeName(phrase);
    return _generic.contains(n) || _names.contains(n);
  }

  /// Whether [phrase] (1–3 words) names a ship or is the generic call word.
  bool isCall(String phrase) {
    final n = normalizeName(phrase);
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
}
