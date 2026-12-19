/// Resolves ship/item/commodity/location mentions (and component *families*,
/// e.g. "laser repeater") in an utterance — sync, in-memory, built once from
/// [UniverseDatabase.allEntityNames] at [LoreRepository.warmUp]
/// (`docs/lore-rag-plan.md` §3). Reuses the exact/fuzzy/phonetic recipe
/// [ShipLexicon.isCall] already uses for call words.
library;

import '../../../core/text/edit_distance.dart';
import '../../../core/text/normalize.dart';
import '../../../core/text/phonetic.dart';
import '../../domain/lore/exploration.dart' show kListCategories, kListKindNouns;
import '../../domain/lore/lore_entities.dart';
import '../../domain/lore/question_parser.dart' show kComparisonWords;
import '../db/database.dart' show EntityName;
import 'everyday_words.dart';
import 'ingest/corpus_manifest.dart' show kFamilyAliasApiTypes;

/// `"KLWE:WeaponGun:LaserRepeater"` -> `"WeaponGun:LaserRepeater"`: an item
/// family without its manufacturer — what a family-only [EntityHit] carries
/// as its id, so "laser repeater" spans every maker's line. Null for a
/// malformed family.
String? familyTypeKey(String family) {
  final parts = family.split(':');
  return parts.length < 3 ? null : parts.sublist(1).join(':');
}

final _digit = RegExp(r'\d');

/// The words a pilot actually says for [e]'s name: its `nameNorm` without a
/// leading maker code equal to its id prefix ("misc freelancer max" ->
/// "freelancer max" for `MISC_Freelancer_MAX`) and without the leading part
/// code (tokens holding a digit, plus a single letter next to one): "f7c s
/// hornet ghost mk ii" -> "hornet ghost mk ii", "cf 337 panther repeater" ->
/// "panther repeater", "l 21 wolf" -> "wolf". Empty for an all-code name
/// ("100i").
List<String> spokenCore(EntityName e) {
  var words = e.nameNorm.split(' ').where((w) => w.isNotEmpty).toList();
  final maker = e.id.split('_').first.toLowerCase();
  if (words.length > 1 && words.first == maker) words = words.sublist(1);
  bool isCode(int k) =>
      _digit.hasMatch(words[k]) ||
      (words[k].length == 1 &&
          ((k > 0 && _digit.hasMatch(words[k - 1])) ||
              (k + 1 < words.length && _digit.hasMatch(words[k + 1]))));
  var start = 0;
  while (start < words.length && isCode(start)) {
    start++;
  }
  return words.sublist(start);
}

/// [core] and, when a mark ("mk iv") sits inside it with words after,
/// the core without the mark and the words after it alone:
/// "constellation mk iv andromeda" -> also "constellation andromeda",
/// "andromeda". A trailing mark ("hornet mk ii") adds nothing: the prefix
/// aliases already cover "hornet".
List<List<String>> _withoutMark(List<String> core) {
  final mk = core.indexOf('mk');
  if (mk < 1 || mk + 2 >= core.length || !_variantMarks.contains(core[mk + 1])) return [core];
  final tail = core.sublist(mk + 2);
  return [core, [...core.sublist(0, mk), ...tail], tail];
}

const _kindPriority = {
  EntityKind.item: 0,
  EntityKind.ship: 1,
  EntityKind.commodity: 2,
  EntityKind.location: 3,
  // A blueprint only has a name of its own when no item has it.
  EntityKind.blueprint: 4,
};

const _stopwords = {
  'a', 'an', 'and', 'the', 'is', 'are', 'do', 'does', 'i', 'me', 'my',
  'with', 'has', 'have', 'that', 'this', 'of', 'for', 'to', 'in', 'on',
  'it', 'its', 'what', 'which', 'where', 'when', 'why', 'how', 'who',
  'can', 'could', 'should', 'would', 'will', 'be', 'there', 'you', 'your',
  'at', 'by', 'from', 'or', 'any', 'all', 'some', 'most', 'best',
  // What's left of a possessive or contraction once normalized ("gladius's"
  // -> "gladius s"): "s top" fuzzy-matched an item named STOP.
  's',
};

/// Words that name a *kind* of thing, never one thing — alone they must not
/// fuzzy-match a name. Found live: "fastest ship" resolved "ship" to the
/// Shiv (one edit away).
const _genericNouns = {
  'ship', 'ships', 'vehicle', 'vehicles', 'craft', 'weapon', 'weapons', 'gun', 'guns',
  'item', 'items', 'ore', 'ores', 'place', 'places',
};

/// Conversation around a place question ("closest", "I'm at", "yes") — never
/// part of a name, and a reply to "where are you?" is full of them.
const _conversational = {
  'closest', 'nearest', 'near', 'nearby', 'around', 'close', 'here', 'now',
  'currently', 'im', 'am', 'we', 're', 'yes', 'yeah', 'yep', 'no', 'nope',
  'spot', 'spots', 'orbiting', 'parked', 'docked', 'landed',
  // Asking for a list, or more of one: "more" fuzzy-matched the MOLE,
  // "kinds" the Kins outpost.
  'more', 'next', 'else', 'list', 'show', 'kind', 'kinds', 'type', 'types', 'sort', 'sorts',
  'example', 'examples',
};

/// A window can't start or end on one of these, nor be one alone.
const _notAnEdge = {..._stopwords, ..._genericNouns, ..._conversational};

/// Question vocabulary: a fuzzy window made only of these ("range", "top
/// speed", "rate of fire") is the question talking, not a misheard name.
final _notAName = {..._notAnEdge, ...kAttributeWords, ...kComparisonWords};

/// Words that mean a whole sort of thing, though an item is literally named
/// one (the "ARMOR" shield generator, a "rifle"): that item is meant only
/// with its type after it ("the ARMOR shield").
final _categoryWords = {
  ...kListKindNouns.keys,
  for (final c in kListCategories)
    for (final n in c.nouns)
      if (!n.contains(' ')) n,
  'rifle', 'pistol', 'shotgun', 'sniper', 'knife', 'stop', 'safe', 'power', 'guard',
};

/// A misheard name never opens on one: "get rich" is not the "tea rich"
/// drink.
const _talkVerbs = {
  'get', 'got', 'make', 'earn', 'buy', 'sell', 'find', 'need', 'want', 'take', 'give', 'become',
};

/// Sub types that are only a size: no family is called by one.
const _sizeWords = {'small', 'medium', 'large', 'light', 'heavy'};

/// `mk` and roman numerals: a mark-only alias ("mk ii") names no ship.
const _variantMarks = {'mk', 'i', 'ii', 'iii', 'iv', 'v', 'vi'};

/// Id prefix of a group hit — see [isGroupId].
const _groupPrefix = 'group:';

/// True for the id of a group hit: a name several entities of one kind answer
/// to ("hornet" -> every Hornet variant, "missile rack" -> every rack named
/// "… Missile Rack"). Like a family-only hit, its `ref.id` equals its
/// `family`; [EntityIndex.groupMembers] lists who it stands for.
bool isGroupId(String id) => id.startsWith(_groupPrefix);

class _Group {
  _Group(this.id, this.kind, this.display, this.ids);
  final String id;
  final EntityKind kind;
  final String display;
  final List<String> ids;
}

/// The names a misheard window may stand for, searched the way it always was
/// (first in pool order within the edit budget, else the first sharing its
/// phonetic key) but without the full scan: each name's phonetic key is
/// computed once here, and only names whose length is within the budget of
/// the window's are looked at. With every wiki item indexed (about 10,000
/// names) the full scan, recomputing a phonetic key per name per window, no
/// longer fit the 20 ms a spoken sentence gets.
class FuzzyNamePool {
  FuzzyNamePool(List<String> names)
      : _names = [
          for (final n in names)
            if (n.length >= _minLength) n,
        ] {
    _keys = [for (final n in _names) phoneticKey(n)];
    for (var i = 0; i < _names.length; i++) {
      (_byLength[_names[i].length] ??= []).add(i);
    }
  }

  static const _minLength = 4;
  final List<String> _names;
  late final List<String> _keys;
  final Map<int, List<int>> _byLength = {};

  String? match(String window) {
    if (window.length < _minLength) return null;
    final budget = window.length <= 6 ? 1 : 2;
    final key = phoneticKey(window);
    // Pool order across the lengths in budget, so the pick is the one the
    // full scan made.
    final candidates = [
      for (var len = window.length - budget; len <= window.length + budget; len++)
        ...?_byLength[len],
    ]..sort();
    for (final i in candidates) {
      if (levenshtein(window, _names[i], max: budget) <= budget) return _names[i];
      if (key.length >= 4 && _keys[i] == key) return _names[i];
    }
    return null;
  }
}

/// [FuzzyNamePool.match] as a plain scan of [names] — the reference its
/// buckets are tested against.
String? fuzzyMatchByScan(List<String> names, String window) {
  if (window.length < 4) return null;
  final budget = window.length <= 6 ? 1 : 2;
  final key = phoneticKey(window);
  for (final cand in names) {
    if (cand.length < 4 || (cand.length - window.length).abs() > budget) continue;
    if (levenshtein(window, cand, max: budget) <= budget) return cand;
    if (key.length >= 4 && phoneticKey(cand) == key) return cand;
  }
  return null;
}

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
  EntityIndex._({
    required Map<String, List<EntityName>> exactByNorm,
    required Map<String, List<EntityName>> nicknames,
    required Map<String, _Group> groups,
    required Map<String, String> familyAliasToId,
    required Map<String, String> familyDisplayName,
    required List<String> crossKind,
  })  : _exactByNorm = exactByNorm,
        _nicknames = nicknames,
        _groups = groups,
        _groupsById = {for (final g in groups.values) g.id: g},
        _familyAliasToId = familyAliasToId,
        _familyDisplayName = familyDisplayName,
        _crossKind = crossKind,
        _fuzzyNames = FuzzyNamePool([
          for (final MapEntry(:key, :value) in exactByNorm.entries)
            if (value.any((e) => e.fuzzy)) key,
          for (final MapEntry(:key, :value) in nicknames.entries)
            if (value.any((e) => e.fuzzy)) key,
          ...groups.keys,
        ]),
        _maxWindow = [
          for (final k in [
            ...exactByNorm.keys,
            ...nicknames.keys,
            ...groups.keys,
            ...familyAliasToId.keys,
          ])
            k.split(' ').length,
        ].fold(1, (a, b) => a > b ? a : b);

  /// Full names -> the entities carrying them (several on a full-name tie).
  final Map<String, List<EntityName>> _exactByNorm;

  /// Aliases one entity (or one tied name) answers to: "panther repeater",
  /// "hornet ghost mk ii".
  final Map<String, List<EntityName>> _nicknames;

  /// Aliases several entities of one kind answer to, by alias.
  final Map<String, _Group> _groups;
  final Map<String, _Group> _groupsById;
  final Map<String, String> _familyAliasToId;
  final Map<String, String> _familyDisplayName;
  final List<String> _crossKind;
  final FuzzyNamePool _fuzzyNames;

  /// Longest indexed name in words — the widest window [resolve] tries. A
  /// fixed 4 left every longer name unmatchable: "CF-337 Panther
  /// "Hazard-Zone" Repeater" (6 words) fell through to a shared "zone
  /// repeater" alias and resolved to the Bulldog.
  final int _maxWindow;

  factory EntityIndex.build(List<EntityName> entities) {
    final exact = <String, List<EntityName>>{};
    for (final e in entities) {
      exact.putIfAbsent(e.nameNorm, () => []).add(e);
    }

    // Aliases, kept apart from full names: who answers to each.
    final aliasMembers = <String, List<EntityName>>{};
    void alias(String key, EntityName e) {
      final members = aliasMembers.putIfAbsent(key, () => []);
      if (!members.contains(e)) members.add(e);
    }

    // A colour variant answers to its exact name only: no aliases, nothing
    // fuzzy ("ADP Core Aqua" would otherwise add "core aqua").
    for (final e in entities.where((e) => e.fuzzy)) {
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
      final pair = words.length > 2 ? words.sublist(words.length - 2).join(' ') : '';
      // Nor a grade: "Irradiated Valakkar Pearl (Grade A)" aliased to "grade
      // a", which "show me grade A coolers" contains.
      if (words.length > 2 &&
          !RegExp(r'^\d+$').hasMatch(words.last) &&
          !RegExp(r'^grade [a-d]$').hasMatch(pair)) {
        alias(pair, e);
      }
    }

    // Ships go by their spoken core and its leading words: "hornet ghost mk
    // ii", "super hornet", "hornet". A prefix stands for every ship whose
    // core contains it, so "hornet" covers the Super Hornets too.
    // A mark in the middle of a name is said or not: "Constellation Mk IV
    // Andromeda" is "constellation andromeda" too, and what follows the mark
    // ("andromeda", "centaurus") names it as well. Found 2026-10-25: 4.10.2
    // renamed the Constellations, and "Centaurus" fuzzy-matched the Centauri
    // system.
    final ships = [
      for (final e in entities)
        if (e.kind == 'ship')
          for (final core in _withoutMark(spokenCore(e))) (entity: e, core: core),
    ];
    final prefixes = {
      for (final s in ships)
        for (var n = 1; n <= s.core.length; n++) s.core.sublist(0, n).join(' '),
    };
    for (final p in prefixes) {
      for (final s in ships) {
        if (' ${s.core.join(' ')} '.contains(' $p ')) alias(p, s.entity);
      }
    }

    // An item's code-free name ("swarm" for M2C "Swarm") — a nickname only
    // when one name answers to it: a shared one ("cannon" for M3A/M4A/M5A
    // Cannon) is a generic word, never a group.
    final itemCores = <String, List<EntityName>>{};
    // A colour variant's one too ("auspicious red dog livery" for the "100i
    // 2954 …" paint): an exact-only nickname, never in the fuzzy pool.
    for (final e in entities.where((e) => e.kind == 'item')) {
      final core = spokenCore(e).join(' ');
      if (core.isNotEmpty && core != e.nameNorm) itemCores.putIfAbsent(core, () => []).add(e);
    }

    final nicknames = <String, List<EntityName>>{};
    final groups = <String, _Group>{};
    final crossKind = <String>[];
    itemCores.forEach((core, members) {
      if (aliasMembers.containsKey(core) || exact.containsKey(core)) return;
      if ({for (final m in members) m.nameNorm}.length != 1) return;
      final words = core.split(' ');
      if (words.length == 1 ? _notAName.contains(core) : words.every(kAttributeWords.contains)) {
        return;
      }
      nicknames[core] = members;
    });
    aliasMembers.forEach((key, members) {
      final words = key.split(' ');
      // A real name always wins; a mark-only ("mk ii") or dangling ("hornet
      // mk") alias names nothing; question vocabulary ("hull", "top speed")
      // is never a name — "hull health" must keep its attribute. A letter
      // after it still makes one ("hull a" -> MISC Hull A).
      // Nor does one that opens on filler: "Scarper's Turn" gave the pair "s
      // turn", which "the Gladius's turn rate" contains.
      if (exact.containsKey(key) ||
          _stopwords.contains(words.first) ||
          words.last == 'mk' ||
          words.every(_variantMarks.contains) ||
          (words.length == 1
              ? _notAName.contains(key)
              : words.every((w) => kAttributeWords.contains(w) || _genericNouns.contains(w)))) {
        return;
      }
      final kinds = {for (final m in members) m.kind};
      if (kinds.length > 1) {
        crossKind.add(key);
        return;
      }
      if ({for (final m in members) m.nameNorm}.length == 1) {
        nicknames[key] = members;
        return;
      }
      final id = '$_groupPrefix${kinds.single}:$key';
      groups[key] = _Group(id, _kindOf(kinds.single), _display(key, members),
          [for (final m in members) m.id]);
    });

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
      if (!kFamilyAliasApiTypes.contains(typeKey.split(':').first)) continue;
      final typePhrase = _humanizeTypeWord(typeKey.split(':').last);
      // "Medium" is how big, never a line of items: "medium fighter".
      if (typePhrase.isEmpty || _sizeWords.contains(typePhrase)) continue;
      displayName[typeKey] = typePhrase;
      aliasToId[typePhrase] = typeKey;
    }

    // A type's head word ("repeater" for laser, ballistic and distortion
    // repeaters) is a group of every item of those types, when several
    // types share it and nothing else answers to it. Found live: "where can
    // I buy some repeaters" found nothing, only "laser repeater" did.
    final typesByHead = <String, Set<String>>{};
    displayName.forEach((typeKey, phrase) {
      final words = phrase.split(' ');
      if (words.length > 1) typesByHead.putIfAbsent(words.last, () => {}).add(typeKey);
    });
    typesByHead.forEach((head, typeKeys) {
      if (typeKeys.length < 2 ||
          _notAName.contains(head) ||
          exact.containsKey(head) ||
          nicknames.containsKey(head) ||
          groups.containsKey(head) ||
          aliasToId.containsKey(head)) {
        return;
      }
      final members = [
        for (final e in entities)
          if (e.kind == 'item' && e.family != null && typeKeys.contains(familyTypeKey(e.family!))) e.id,
      ];
      if (members.length < 2) return;
      groups[head] = _Group('${_groupPrefix}item:$head', EntityKind.item, head, members);
    });

    return EntityIndex._(
      exactByNorm: exact,
      nicknames: nicknames,
      groups: groups,
      familyAliasToId: aliasToId,
      familyDisplayName: displayName,
      crossKind: crossKind..sort(),
    );
  }

  /// The entity ids a group hit ([isGroupId]) stands for; empty for anything
  /// that isn't a group.
  List<String> groupMembers(String groupId) => _groupsById[groupId]?.ids ?? const [];

  /// What alias building did, for `tool/lore/audit_corpus.dart`: how many
  /// groups (the biggest as examples) and which aliases were dropped because
  /// entities of different kinds answer to them.
  ({int groups, List<String> groupExamples, List<String> crossKind}) get aliasSummary {
    final biggest = _groups.entries.toList()
      ..sort((a, b) => b.value.ids.length.compareTo(a.value.ids.length));
    return (
      groups: _groups.length,
      groupExamples: [for (final e in biggest) '"${e.key}" x${e.value.ids.length}'],
      crossKind: _crossKind,
    );
  }

  /// Resolves entity/family mentions in [text], longest window first so a
  /// multi-word name isn't shadowed by one of its own words matching
  /// something else. Two passes: every exact name/family phrase claims its
  /// words first, then fuzzy/phonetic matching runs over what's left — a
  /// fuzzy longer window never takes words from an exact shorter one (found
  /// live: "agricium for" fuzzy-matched "Agricium (Ore)" before the exact
  /// "agricium" got a turn). Fuzzy windows can't start or end on filler
  /// ("where can i" phonetically matched the 'WAR' Cannon), nor be only
  /// question vocabulary ("range" fuzzy-matched the Ranger quantum drive).
  List<EntityHit> resolve(String text, {int limit = 5}) {
    final words = normalizeName(text).split(' ').where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return const [];

    final claimed = List<bool>.filled(words.length, false);
    final matches = <_Match>[];
    void pass(EntityHit? Function(String window, String after) match, {required bool edgesMatter}) {
      for (var windowLen = _maxWindow; windowLen >= 1; windowLen--) {
        for (var start = 0; start + windowLen <= words.length; start++) {
          final end = start + windowLen;
          if (_anyClaimed(claimed, start, end)) continue;
          final span = words.sublist(start, end);
          if (windowLen == 1 && _notAnEdge.contains(span.first)) continue;
          if (edgesMatter &&
              (_notAnEdge.contains(span.first) ||
                  _notAnEdge.contains(span.last) ||
                  span.every(_notAName.contains) ||
                  (windowLen == 1
                      ? isEverydayWord(span.first)
                      : _talkVerbs.contains(span.first)))) {
            continue;
          }

          final hit = match(span.join(' '), words.sublist(end).join(' '));
          if (hit != null) {
            matches.add(_Match(start: start, end: end, hit: hit));
            for (var i = start; i < end; i++) {
              claimed[i] = true;
            }
          }
        }
      }
    }

    pass(_exact, edgesMatter: false);
    pass(_fuzzy, edgesMatter: true);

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

  /// A full name or nickname (1.0), else a type family (0.7), else a group
  /// (0.7). [windowText] and what follows it.
  EntityHit? _exact(String windowText, String after) =>
      _lookup(windowText, windowText, after: after, fuzzy: false);

  EntityHit? _fuzzy(String windowText, String after) {
    final key = _fuzzyMatch(windowText);
    return key == null ? null : _lookup(key, windowText, after: after, fuzzy: true);
  }

  /// [after]: what the text says right after the name.
  EntityHit? _lookup(String key, String matchedText, {required String after, required bool fuzzy}) {
    var named = _exactByNorm[key] ?? _nicknames[key];
    if (named != null && _categoryWords.contains(key)) {
      // The word means the category; an item of that name needs its type said.
      named = [
        for (final e in named)
          if (e.kind != 'item' || _typeWords(e.family).any((t) => '$after '.startsWith('$t '))) e,
      ];
      if (named.isEmpty) named = null;
    }
    if (named != null) {
      final e = _bestOfTies(_shipOrPart(named, after));
      return EntityHit(
        ref: EntityRef(kind: _kindOf(e.kind), id: e.id, name: e.name),
        family: e.family,
        score: fuzzy ? 0.8 : 1.0,
        matchedText: matchedText,
      );
    }

    final familyId = fuzzy ? null : _familyAliasToId[key];
    if (familyId != null) {
      return EntityHit(
        ref: EntityRef(
            kind: EntityKind.item, id: familyId, name: _familyDisplayName[familyId]!),
        family: familyId,
        score: 0.7,
        matchedText: matchedText,
      );
    }

    final group = _groups[key];
    if (group != null) {
      return EntityHit(
        ref: EntityRef(kind: group.kind, id: group.id, name: group.display),
        family: group.id,
        score: fuzzy ? 0.6 : 0.7,
        matchedText: matchedText,
      );
    }

    // A type or group said in the plural ("laser cannons", "repeaters",
    // "hornets"); never a full name, so "Shields" can't stand for a ship.
    if (!fuzzy && key.endsWith('s') && !key.endsWith('ss') && key.length > 4) {
      final singular = key.substring(0, key.length - 1);
      if ((_familyAliasToId.containsKey(singular) || _groups.containsKey(singular)) &&
          _exactByNorm[singular] == null &&
          _nicknames[singular] == null) {
        return _lookup(singular, matchedText, after: after, fuzzy: false);
      }
    }
    return null;
  }

  String? _fuzzyMatch(String windowText) => _fuzzyNames.match(windowText);

  /// Five ships share their name with a part or a knife (Eclipse, Guardian,
  /// Liberator, Nova, Shiv, on 2026-12-19): the ship is meant, unless the part's
  /// type follows the name ("Eclipse power plant", "Nova drive") or it goes on
  /// something of the pilot's ("a Guardian on my Arrow").
  static List<EntityName> _shipOrPart(List<EntityName> tied, String after) {
    final ships = [for (final e in tied) if (e.kind == 'ship') e];
    final items = [for (final e in tied) if (e.kind == 'item') e];
    if (ships.isEmpty || items.isEmpty) return tied;
    if (_ontoMine.hasMatch(after)) return items;
    final typed = [
      for (final e in items)
        if (_typeWords(e.family).any((t) => '$after '.startsWith('$t '))) e,
    ];
    return typed.isEmpty ? ships : typed;
  }

  static final _ontoMine = RegExp(r'^(on|onto|in|into|to) (my|our)\b');

  /// "TYDT:PowerPlant:Power" -> "power plant", "plant", "power".
  static Iterable<String> _typeWords(String? family) sync* {
    for (final part in (family ?? '').split(':').skip(1)) {
      final words = part.replaceAllMapped(_camel, (m) => ' ${m[0]}').trim().toLowerCase();
      if (words.isEmpty || words == 'undefined') continue;
      yield words;
      yield words.split(' ').last;
    }
  }

  static final _camel = RegExp(r'(?<=[a-z])[A-Z]');

  /// One entity for a name several carry: by kind priority, then the one the
  /// corpus knows most about ([EntityName.weight]), then the shortest id —
  /// the base model over its editions (`DRAK_Cutlass_Black` over
  /// `…_BIS2950`, which no terminal sells or rents: found live, "cheapest
  /// place to rent a Cutlass Black" said there was none).
  EntityName _bestOfTies(List<EntityName> tied) {
    if (tied.length == 1) return tied.first;
    final sorted = [...tied]
      ..sort((a, b) {
        final byKind =
            _kindPriority[_kindOf(a.kind)]!.compareTo(_kindPriority[_kindOf(b.kind)]!);
        if (byKind != 0) return byKind;
        final byWeight = b.weight.compareTo(a.weight);
        if (byWeight != 0) return byWeight;
        final byLength = a.id.length.compareTo(b.id.length);
        return byLength != 0 ? byLength : a.id.compareTo(b.id);
      });
    return sorted.first;
  }

  static EntityKind _kindOf(String kind) => switch (kind) {
        'item' => EntityKind.item,
        'ship' => EntityKind.ship,
        'commodity' => EntityKind.commodity,
        'location' => EntityKind.location,
        'blueprint' => EntityKind.blueprint,
        _ => throw StateError('Unknown entity kind "$kind"'),
      };

  static final _nameToken = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

  /// How a group is named in an answer: the alias's words as a member spells
  /// them ("Hornet", "Super Hornet", "Missile Rack") — the member's own name
  /// split the way [normalizeName] splits it, so the words line up.
  static String _display(String key, List<EntityName> members) {
    final want = key.split(' ');
    final byLength = [...members]..sort((a, b) => a.name.length.compareTo(b.name.length));
    for (final m in byLength) {
      final norm = m.nameNorm.split(' ');
      final original = m.name.split(_nameToken).where((t) => t.isNotEmpty).toList();
      if (original.length != norm.length) continue;
      for (var i = 0; i + want.length <= norm.length; i++) {
        if (norm.sublist(i, i + want.length).join(' ') == key) {
          return original.sublist(i, i + want.length).join(' ');
        }
      }
    }
    return want.map((w) => '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
  }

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
