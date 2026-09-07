import 'dart:convert';

import 'entities/voice_intent.dart';

/// Recognises the "[call]" part of a "[call] + [command]" voice request — the
/// literal word for a ship in the speech language, or any Star Citizen ship
/// name / nickname (matched cross-language, so an English name still lands
/// under the Portuguese Whisper model).
///
/// Built from `assets/data/sc_ships.json`. Matching is accent-insensitive with
/// a small edit-distance tolerance, and the last word of a multi-word name is
/// also accepted (`Andromeda` → `Constellation Andromeda`).
class ShipLexicon {
  ShipLexicon._(this._genericEn, this._genericPt, this._names, this._fuzzy);

  final Set<String> _genericEn;
  final Set<String> _genericPt;

  /// Exact (normalised) ship names, nicknames and trailing-word tokens.
  final Set<String> _names;

  /// The same, kept as a list for the edit-distance pass.
  final List<String> _fuzzy;

  int get size => _names.length;

  factory ShipLexicon.fromJson(String jsonStr) {
    final root = jsonDecode(jsonStr) as Map<String, dynamic>;

    Set<String> gen(String lang) => {
          for (final w in (((root['generic'] as Map?)?[lang]) as List? ?? []))
            _normalize(w.toString()),
        }..removeWhere((s) => s.isEmpty);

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
      if (parts.length > 1 && parts.last.length >= 3) names.add(parts.last);
      for (final a in (entry['aka'] as List? ?? const [])) {
        final na = _normalize(a.toString());
        if (na.isNotEmpty) names.add(na);
      }
    }

    return ShipLexicon._(
      gen('en'),
      gen('pt'),
      names,
      names.where((s) => s.length >= 4).toList(growable: false),
    );
  }

  /// Whether [phrase] (1–3 words) names a ship or is the generic call word.
  bool isCall(String phrase, IntentLanguage language) {
    final n = _normalize(phrase);
    if (n.isEmpty) return false;

    // Generic term — accept either language's word, not just the active one.
    if (_genericEn.contains(n) || _genericPt.contains(n)) return true;
    if (_names.contains(n)) return true;

    // Fuzzy — tolerate Whisper mis-spelling an English name. Guard against
    // short words matching everything.
    if (n.length < 4) return false;
    final budget = n.length <= 6 ? 1 : 2;
    for (final cand in _fuzzy) {
      if ((cand.length - n.length).abs() > budget) continue;
      if (_editDistance(n, cand, budget) <= budget) return true;
    }
    return false;
  }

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

  /// Levenshtein, short-circuiting once it exceeds [max].
  static int _editDistance(String a, String b, int max) {
    final n = a.length, m = b.length;
    if ((n - m).abs() > max) return max + 1;
    var prev = List<int>.generate(m + 1, (i) => i);
    var cur = List<int>.filled(m + 1, 0);
    for (var i = 1; i <= n; i++) {
      cur[0] = i;
      var rowMin = cur[0];
      for (var j = 1; j <= m; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        cur[j] = [
          cur[j - 1] + 1,
          prev[j] + 1,
          prev[j - 1] + cost,
        ].reduce((x, y) => x < y ? x : y);
        if (cur[j] < rowMin) rowMin = cur[j];
      }
      if (rowMin > max) return max + 1;
      final tmp = prev;
      prev = cur;
      cur = tmp;
    }
    return prev[m];
  }
}
