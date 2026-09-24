/// Resolves ship/item/commodity/location mentions (and component *families*,
/// e.g. "laser repeater") in an utterance — sync, in-memory, built once from
/// [UniverseDatabase.allEntityNames] at [LoreRepository.warmUp]
/// (`docs/lore-rag-plan.md` §3). Reuses the exact/fuzzy/phonetic recipe
/// [ShipLexicon.isCall] already uses for call words.
library;

import '../../../core/text/edit_distance.dart';
import '../../../core/text/normalize.dart';
import '../../../core/text/phonetic.dart';
import '../../domain/lore/lore_entities.dart';
import '../db/database.dart' show EntityName;

/// `"KLWE:WeaponGun:LaserRepeater"` -> `"WeaponGun:LaserRepeater"`: an item
/// family without its manufacturer — what a family-only [EntityHit] carries
/// as its id, so "laser repeater" spans every maker's line. Null for a
/// malformed family.
String? familyTypeKey(String family) {
  final parts = family.split(':');
  return parts.length < 3 ? null : parts.sublist(1).join(':');
}

const _kindPriority = {
  EntityKind.item: 0,
  EntityKind.ship: 1,
  EntityKind.commodity: 2,
  EntityKind.location: 3,
};

const _stopwords = {
  'a', 'an', 'and', 'the', 'is', 'are', 'do', 'does', 'i', 'me', 'my',
  'with', 'has', 'have', 'that', 'this', 'of', 'for', 'to', 'in', 'on',
  'it', 'its', 'what', 'which', 'where', 'when', 'why', 'how', 'who',
};

class _Match {
  _Match({
    required this.start,
    required this.end,
    required this.hit,
  });
  final int start;
  final int end;
  final EntityHit hit;
  int get length => end - start;
}

class EntityIndex {
  EntityIndex._(
    this._exactByNorm,
    this._fuzzyPool,
    this._familyAliasToId,
    this._familyDisplayName,
  );

  final Map<String, List<EntityName>> _exactByNorm;
  final List<String> _fuzzyPool;
  final Map<String, String> _familyAliasToId;
  final Map<String, String> _familyDisplayName;

  factory EntityIndex.build(List<EntityName> entities) {
    final exact = <String, List<EntityName>>{};
    for (final e in entities) {
      exact.putIfAbsent(e.nameNorm, () => []).add(e);
      // Catalog names are usually "CODE Common Name" ("CF-337 Panther
      // Repeater") — pilots say the common name, not the part code. Index
      // the trailing two words too, the same trailing-word trick
      // [ShipLexicon] already uses for ship nicknames.
      //
      // Skip it when the trailing word is a bare number: a name like "Ship
      // Ammunition - Size 3" would otherwise alias to "size 3" — a phrase
      // any weapon-size disambiguation question ("size 3 laser repeater")
      // also contains, so it exact-matched (score 1.0) and outranked the
      // real family alias (0.7) every time. Found live: "how far does a
      // size 3 laser repeater reach" resolved to that commodity instead of
      // the weapon. Nobody nicknames an item by a bare size number, so this
      // loses nothing real.
      final words = e.nameNorm.split(' ');
      if (words.length > 2 && !RegExp(r'^\d+$').hasMatch(words.last)) {
        exact.putIfAbsent(words.sublist(words.length - 2).join(' '), () => []).add(e);
      }
    }
    final fuzzyPool = exact.keys.where((n) => n.length >= 4).toList(growable: false);

    // Type-word aliases only ("laser repeater" -> every laser repeater). A
    // manufacturer-name alias ("klaus and werner repeater", "k and w") would
    // need a code -> spoken-initialism table (K&W, A&R, ...) the ingest data
    // doesn't carry — not fabricated here.
    //
    // Keyed by the manufacturer-agnostic type ("WeaponGun:LaserRepeater"),
    // not a full `MFR:Type:Line` family: every maker has its own family and
    // they all humanize to the same phrase, so keying by family kept only
    // whichever was indexed last. Found live via the question corpus: "laser
    // repeater" resolved to Aopoa's lone Yeng'tu Repeater instead of Klaus &
    // Werner's eleven.
    final aliasToId = <String, String>{};
    final displayName = <String, String>{};
    for (final e in entities) {
      final family = e.family;
      if (family == null) continue;
      final typeKey = familyTypeKey(family);
      if (typeKey == null || displayName.containsKey(typeKey)) continue;
      final typePhrase = _humanizeTypeWord(typeKey.split(':').last);
      if (typePhrase.isEmpty) continue;
      displayName[typeKey] = typePhrase;
      aliasToId[typePhrase] = typeKey;
    }
    return EntityIndex._(exact, fuzzyPool, aliasToId, displayName);
  }

  /// Resolves entity/family mentions in [text], longest window first so a
  /// multi-word name isn't shadowed by one of its own words matching
  /// something else.
  List<EntityHit> resolve(String text, {int limit = 5}) {
    final words = normalizeName(text).split(' ').where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return const [];

    final claimed = List<bool>.filled(words.length, false);
    final matches = <_Match>[];

    for (var windowLen = 4; windowLen >= 1; windowLen--) {
      for (var start = 0; start + windowLen <= words.length; start++) {
        final end = start + windowLen;
        if (_anyClaimed(claimed, start, end)) continue;
        final span = words.sublist(start, end);
        if (windowLen == 1 && _stopwords.contains(span.first)) continue;

        final windowText = span.join(' ');
        final hit = _matchWindow(windowText);
        if (hit != null) {
          matches.add(_Match(start: start, end: end, hit: hit));
          for (var i = start; i < end; i++) {
            claimed[i] = true;
          }
        }
      }
    }

    matches.sort((a, b) {
      final byScore = b.hit.score.compareTo(a.hit.score);
      if (byScore != 0) return byScore;
      final byLen = b.length.compareTo(a.length);
      if (byLen != 0) return byLen;
      return _kindPriority[a.hit.ref.kind]!.compareTo(_kindPriority[b.hit.ref.kind]!);
    });

    final seen = <EntityRef>{};
    final out = <EntityHit>[];
    for (final m in matches) {
      if (!seen.add(m.hit.ref)) continue;
      out.add(m.hit);
      if (out.length >= limit) break;
    }
    return out;
  }

  bool _anyClaimed(List<bool> claimed, int start, int end) {
    for (var i = start; i < end; i++) {
      if (claimed[i]) return true;
    }
    return false;
  }

  EntityHit? _matchWindow(String windowText) {
    final exact = _exactByNorm[windowText];
    if (exact != null && exact.isNotEmpty) {
      final e = _bestOfTies(exact);
      return EntityHit(
        ref: EntityRef(kind: _kindOf(e.kind), id: e.id, name: e.name),
        family: e.family,
        score: 1.0,
        matchedText: windowText,
      );
    }

    final fuzzy = _fuzzyMatch(windowText);
    if (fuzzy != null) {
      final e = _bestOfTies(_exactByNorm[fuzzy]!);
      return EntityHit(
        ref: EntityRef(kind: _kindOf(e.kind), id: e.id, name: e.name),
        family: e.family,
        score: 0.8,
        matchedText: windowText,
      );
    }

    final familyId = _familyAliasToId[windowText];
    if (familyId != null) {
      return EntityHit(
        ref: EntityRef(
            kind: EntityKind.item, id: familyId, name: _familyDisplayName[familyId]!),
        family: familyId,
        score: 0.7,
        matchedText: windowText,
      );
    }
    return null;
  }

  String? _fuzzyMatch(String windowText) {
    if (windowText.length < 4) return null;
    final budget = windowText.length <= 6 ? 1 : 2;
    final key = phoneticKey(windowText);
    for (final cand in _fuzzyPool) {
      if ((cand.length - windowText.length).abs() > budget) continue;
      if (levenshtein(windowText, cand, max: budget) <= budget) return cand;
      if (key.length >= 4 && phoneticKey(cand) == key) return cand;
    }
    return null;
  }

  EntityName _bestOfTies(List<EntityName> tied) {
    if (tied.length == 1) return tied.first;
    final sorted = [...tied]
      ..sort((a, b) => _kindPriority[_kindOf(a.kind)]!
          .compareTo(_kindPriority[_kindOf(b.kind)]!));
    return sorted.first;
  }

  static EntityKind _kindOf(String kind) => switch (kind) {
        'item' => EntityKind.item,
        'ship' => EntityKind.ship,
        'commodity' => EntityKind.commodity,
        'location' => EntityKind.location,
        _ => throw StateError('Unknown entity kind "$kind"'),
      };

  /// `"LaserRepeater"` -> `"laser repeater"`, `"MissileLauncher"` -> `"missile
  /// launcher"` — splits on internal capitals, lowercases, joins with spaces.
  static String _humanizeTypeWord(String camel) {
    final buf = StringBuffer();
    for (var i = 0; i < camel.length; i++) {
      final c = camel[i];
      if (i > 0 && c.toUpperCase() == c && c.toLowerCase() != c) buf.write(' ');
      buf.write(c.toLowerCase());
    }
    return buf.toString().trim();
  }
}
