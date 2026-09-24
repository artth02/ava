/// Turns a raw utterance into a [QuestionFrame] — question-shaped check,
/// [QuestionKind] classification, [Facet] slots, unknown/cancel markers.
/// Pure text in, pure value out: no DB, no entity resolution (that's
/// [LoreRepository.resolveEntities], filled in by the caller once this frame
/// exists — see `lib/game/domain/usecases/ask_lore.dart`).
library;

import '../../../core/text/normalize.dart';
import 'lore_entities.dart';

const _leadingFillers = [
  'hey', 'ok', 'okay', 'so', 'well', 'um', 'uh', 'please',
];

const _questionOpeners = [
  "what's", 'whats', 'what', 'which', 'where', 'when', 'why', 'how', 'who',
  'is there', 'are there', 'does', 'do', 'can i', 'tell me', 'describe',
  'explain', 'show me', 'info on',
];

final _cancelPattern =
    RegExp(r"\b(?:never ?mind|cancel|forget it|stop)\b", caseSensitive: false);

final _unknownPattern = RegExp(
  r"\b(?:don'?t know|dont know|not sure|no idea|whatever|any|"
  r"doesn'?t matter|doesnt matter)\b",
  caseSensitive: false,
);

const Map<String, String> _wordNumbers = {
  'one': '1', 'two': '2', 'three': '3', 'four': '4', 'five': '5',
  'six': '6', 'seven': '7', 'eight': '8', 'nine': '9',
};

final _sizeSlot = RegExp(
  r'\b(?:size|s)\s*-?\s*([1-9]|one|two|three|four|five|six|seven|eight|nine)\b',
  caseSensitive: false,
);
final _gradeSlot = RegExp(r'\bgrade\s*([a-d])\b', caseSensitive: false);

final _howToGetWords = RegExp(
  r'\b(?:where (?:do|can) i (?:get|buy|find|purchase)|where to (?:get|buy|find)|'
  r'how do i get|sold at)\b',
  caseSensitive: false,
);
final _whereToMineWords = RegExp(
  r'\b(?:mine|mining|harvest|harvesting)\b',
  caseSensitive: false,
);
final _loadoutWords = RegExp(
  r"\b(?:loadout|components?|parts|equipped with|fitted with|stock (?:with|loadout)|"
  r"come(?:s)? equipped|what(?:'s| is| does it) (?:come|ship) with|hardpoints?|weapons? does)\b",
  caseSensitive: false,
);
final _statsWords = RegExp(
  r'\b(?:stats?|dps|damage|specs?|how much (?:damage|dps))\b',
  caseSensitive: false,
);
final _identifyShipWords = RegExp(
  r'\b(?:which ship|what ship)\b',
  caseSensitive: false,
);

/// True if [text] is cancel-shaped ("never mind", "cancel", ...).
bool isCancelWord(String text) => _cancelPattern.hasMatch(text);

/// True if [text] contains an "I don't know" / "whatever" style marker.
bool hasUnknownMarker(String text) => _unknownPattern.hasMatch(text);

/// After skipping leading fillers, true if [text] opens with a question word
/// or phrase, or ends with '?'.
bool isQuestionShaped(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return false;
  if (trimmed.endsWith('?')) return true;

  var n = normalizeName(trimmed);
  var words = n.split(' ');
  while (words.isNotEmpty && _leadingFillers.contains(words.first)) {
    words = words.skip(1).toList();
  }
  final rest = words.join(' ');
  return _questionOpeners.any((o) => rest == o || rest.startsWith('$o '));
}

Map<Facet, String> _extractSlots(String text) {
  final slots = <Facet, String>{};
  final size = _sizeSlot.firstMatch(text);
  if (size != null) {
    final raw = size.group(1)!.toLowerCase();
    slots[Facet.size] = _wordNumbers[raw] ?? raw;
  }
  final grade = _gradeSlot.firstMatch(text);
  if (grade != null) slots[Facet.grade] = grade.group(1)!.toUpperCase();
  return slots;
}

QuestionKind _classify(String text) {
  if (_whereToMineWords.hasMatch(text)) return QuestionKind.whereToMine;
  if (_howToGetWords.hasMatch(text)) return QuestionKind.howToGet;
  if (_loadoutWords.hasMatch(text)) return QuestionKind.loadout;
  if (_statsWords.hasMatch(text)) return QuestionKind.stats;
  if (_identifyShipWords.hasMatch(text)) return QuestionKind.identifyShip;
  if (isQuestionShaped(text)) return QuestionKind.describe;
  return QuestionKind.unknown;
}

/// Leftover content words once the question opener, slot text and stopwords
/// are stripped — feeds `identifyShip` passage retrieval when there's no
/// named entity to search on.
const _stopwords = {
  'a', 'an', 'and', 'the', 'is', 'are', 'do', 'does', 'i', 'me', 'my',
  'with', 'has', 'have', 'that', 'this', 'of', 'for', 'to', 'in', 'on',
  'it', 'its', "it's", 'what', "what's", 'whats', 'which', 'where', 'when',
  'why', 'how', 'who', 'tell', 'show', 'describe', 'explain', 'info',
  // The verbs `_howToGetWords` matches ("where to find/get/buy X") — without
  // these, the classification verb itself shows up as an "unexplained"
  // descriptor and false-hedges a perfectly answered question.
  'find', 'get', 'buy',
  // Conversational filler ("tell me *about*", "can you give me some info").
  'about', 'can', 'you', 'give', 'some', 'information', 'details', 'know', 'please',
};

List<String> _extractDescriptors(String text) {
  final n = normalizeName(text);
  return n
      .split(' ')
      .where((w) => w.length > 1 && !_stopwords.contains(w))
      .toList(growable: false);
}

/// [QuestionFrame.attributes] for [text]: entity names ([entityHits]) and slot
/// text ("size 3", "grade a") are blanked first, so "size 3 laser repeater"
/// doesn't ask about *size* and "Arbor MH1 Mining Laser" doesn't ask *where*.
/// What the coarse [QuestionKind] implies is added by
/// [QuestionFrame.askedAbout], not here.
Set<LoreAttribute> _extractAttributes(String withoutEntities, QuestionKind kind) {
  // "which ship has two seats and cargo" — those words are search terms for
  // the ship, not attributes to report on.
  if (kind == QuestionKind.identifyShip) return <LoreAttribute>{};
  final n = normalizeName(withoutEntities).replaceAll(_sizeSlot, ' ').replaceAll(_gradeSlot, ' ');
  return matchAttributes(n.replaceAll(RegExp(r'\s+'), ' ').trim());
}

/// [text] with every resolved entity name cut out — an entity's own words
/// ("Arbor MH1 *Mining* Laser") must not steer classification or attribute
/// matching. [EntityHit.matchedText] is normalized ("cf 337 panther
/// repeater"), so it's matched back against the raw text with any
/// punctuation/space run between its words.
String _stripEntities(String text, List<EntityHit> hits) {
  var out = text;
  for (final hit in hits) {
    final words = normalizeName(hit.matchedText).split(' ').where((w) => w.isNotEmpty);
    if (words.isEmpty) continue;
    final pattern = RegExp(
      '\\b${words.map(RegExp.escape).join(r'[^a-z0-9]+')}\\b',
      caseSensitive: false,
    );
    out = out.replaceAll(pattern, ' ');
  }
  return out;
}

class QuestionParser {
  const QuestionParser();

  /// [addressedCall] is the already-resolved ship id when the call word
  /// itself named a ship ("Gladius, what's your cargo?") — passed straight
  /// through as [QuestionFrame.addressedShipId]. [entityHits], when the caller
  /// has already resolved them, are carried on the frame and kept out of
  /// attribute matching.
  QuestionFrame parse(
    String text, {
    String? addressedCall,
    List<EntityHit> entityHits = const [],
  }) {
    final slots = _extractSlots(text);
    final unknown = <Facet>{};
    if (hasUnknownMarker(text)) {
      if (!slots.containsKey(Facet.size) &&
          RegExp(r'\bsize\b', caseSensitive: false).hasMatch(text)) {
        unknown.add(Facet.size);
      }
      if (!slots.containsKey(Facet.grade) &&
          RegExp(r'\bgrade\b', caseSensitive: false).hasMatch(text)) {
        unknown.add(Facet.grade);
      }
    }

    final withoutEntities = _stripEntities(text, entityHits);
    final kind = _classify(withoutEntities);
    return QuestionFrame(
      rawText: text,
      kind: kind,
      entityHits: entityHits,
      slots: slots,
      unknownFacets: unknown,
      descriptors: _extractDescriptors(text),
      addressedShipId: addressedCall,
      attributes: _extractAttributes(withoutEntities, kind),
    );
  }
}
