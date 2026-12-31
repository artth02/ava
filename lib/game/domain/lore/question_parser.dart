/// Turns a raw utterance into a [QuestionFrame] — question-shaped check,
/// [QuestionKind] classification, [Facet] slots, unknown/cancel markers.
/// Pure text in, pure value out: no DB, no entity resolution (that's
/// [LoreRepository.resolveEntities], filled in by the caller once this frame
/// exists — see `lib/game/domain/usecases/ask_lore.dart`).
library;

import '../../../core/text/normalize.dart';
import '../../../domain/request_frame.dart';
import 'exploration.dart';
import 'lore_entities.dart';

const _leadingFillers = [
  'hey', 'ok', 'okay', 'so', 'well', 'um', 'uh', 'please',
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
  r'\b(?:mine|mining|harvest|harvesting|collect|collecting|gather|gathering|forage|foraging)\b',
  caseSensitive: false,
);

/// "Closest place to mine iron", "nearest terminal", "near me".
final _nearestWords = RegExp(
  r'\b(?:closest|nearest|near me|near here|around me|around here|close to me|close by|nearby)\b',
  caseSensitive: false,
);

/// First person, then a place preposition: "I'm at Lorville", "we are
/// orbiting Hurston", "currently on Daymar". Only a statement when it names
/// a location and isn't question-shaped — see [isLocationStatement].
final _locationStatement = RegExp(
  r"^\W*(?:(?:hey|ok|okay|so|well)\W+)?(?:i'?m|i am|im|we'?re|we are|currently|now|right now)\b"
  r'.*\b(?:at|on|in|near|around|by|orbiting|over|parked at|docked at|landed at|landed on)\b',
  caseSensitive: false,
);

/// True when [text] tells A.V.A where the pilot is — not a question, opens
/// in the first person with a place preposition, and [hits] include a
/// location.
bool isLocationStatement(String text, List<EntityHit> hits) =>
    !isQuestionShaped(text) &&
    opensWithPilotPlace(text) &&
    hits.any((h) => h.ref.kind == EntityKind.location);

/// [text] opens by saying where the pilot is ("I'm at Lorville, where can
/// I sell iron?") — a question can do that too; its place is remembered.
bool opensWithPilotPlace(String text) => _locationStatement.hasMatch(text);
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

/// True if [text] asks to be told something rather than to have something
/// done ([analyzeRequest], `lib/domain/request_frame.dart`): a question word
/// or an information wrapper once the polite frame is off ("can you tell me
/// where …"), "show me …", a bare "…?", or a request to list something that
/// names a set ("list the blueprints", "can you show me some ships"). "Can
/// you turn on the lights?" is not: what follows the frame is an action.
bool isQuestionShaped(String text) {
  final request = analyzeRequest(text);
  if (request.isInfo) return true;
  return request.kind == RequestKind.action &&
      _listStart.hasMatch(request.core) &&
      namesListNoun(request.core);
}

String _withoutFillers(String normalized) {
  var words = normalized.split(' ');
  while (words.isNotEmpty && _leadingFillers.contains(words.first)) {
    words = words.skip(1).toList();
  }
  return words.join(' ');
}

// ---- list questions ---------------------------------------------------------

/// A request to list, opening the sentence: "list …", "show me …", "give
/// me …", "name some …", "find me …", "search for …", "can you list …".
/// "Can you" counts only before one of these, so "can you lower the gear"
/// stays a command.
final _listStart = RegExp(
    r'^(?:(?:can|could|would|will) you )?(?:please )?(?:list|show|give|name|find|search|look|browse)\b');

/// A list request anywhere: "which kinds of …", "examples of …", "are
/// there any …".
final _listAnywhere = RegExp(r'\b(?:list|lists|listing)\b|'
    r'\b(?:what|which) (?:kind|kinds|type|types|sort|sorts) of\b|'
    r'\bexamples? of\b|\bare there\b|\bis there any\b');

/// "What ships does Drake make?", "what does Anvil build?".
final _whatDoesMake =
    RegExp(r'^(?:what|which)\b.*\b(?:does|do)\b.*\b(?:make|build|produce|manufacture)\b');

/// "What can I mine in Pyro?", "what can I buy at Lorville?", "what can I
/// craft?".
final _whatCanI = RegExp(
    r'^(?:what|which)\b.*\bcan (?:i|we) (mine|harvest|collect|gather|find|buy|purchase|sell|craft|make|build)\b');

/// "Which blueprints drop from …", "what moons does Hurston have": the
/// word after "what"/"which" is a plural list noun.
final _whPlural = RegExp(r'^(?:what|which) (?:are the |are )?([a-z]+s)\b');

ListVerb? _listVerbOf(String? verb) => switch (verb) {
      'mine' || 'harvest' || 'collect' || 'gather' || 'find' => ListVerb.mine,
      'buy' || 'purchase' => ListVerb.buy,
      'sell' => ListVerb.sell,
      'craft' || 'make' || 'build' => ListVerb.craft,
      _ => null,
    };

/// A list question's [ListRequest], or null when [normalized] (entity
/// names already cut out) isn't one: it needs a list cue and something that
/// names a set — a list noun, a family or group hit, or a verb that implies
/// one ("what can I mine in Pyro"). One named item or ship with no list
/// noun is about that thing ("show me the Gladius").
ListRequest? _extractList(
  String text,
  List<EntityHit> allHits,
  Set<LoreAttribute> attributes,
) {
  // A name that is itself a list word ("coolers" is also a commodity,
  // "terminals" sounds like Terminus) is the list word here.
  final hits = listHits(allHits);
  final n = _withoutFillers(normalizeName(_stripEntities(text, hits)));
  final canI = _whatCanI.firstMatch(n);
  final makes = _whatDoesMake.hasMatch(n);
  final plural = _whPlural.firstMatch(n)?.group(1);
  final explicit = _listStart.hasMatch(n) || RegExp(r'\blist\b').hasMatch(n);
  final cue = explicit ||
      _listAnywhere.hasMatch(n) ||
      makes ||
      canI != null ||
      (plural != null && firstListNoun(plural) != null) ||
      _nounLed(n);
  if (!cue) return null;

  final noun = firstListNoun(n);
  bool isSet(EntityHit h) => h.family != null && h.ref.id == h.family;
  final namesSet = hits.any(isSet);
  final verb = makes && canI == null ? ListVerb.make : _listVerbOf(canI?.group(1));
  final kinds = RegExp(r'\b(?:what|which) (?:kind|kinds|type|types|sort|sorts) of\b').hasMatch(n);
  if (noun == null && !namesSet && verb == null) {
    // "List some": a list asked for with nothing named — the answer asks
    // what. "What size 3 laser repeaters are there?": a plural the corpus
    // may know as a family — the repository tries.
    final strong = explicit || _listAnywhere.hasMatch(n);
    final plural = n.split(' ').any((w) => w.length > 3 && w.endsWith('s') && !kListFillerWords.contains(w));
    return strong && hits.isEmpty && (explicit || plural) ? ListRequest(words: n, kinds: kinds) : null;
  }
  // One named item or ship makes it a question about that thing: "what
  // components does the Gladius have?" is its loadout, not a list.
  final specific = hits.any((h) =>
      !isSet(h) && (h.ref.kind == EntityKind.item || h.ref.kind == EntityKind.ship));
  if (specific && verb != ListVerb.make) return null;

  final sort = LoreAttribute.values
      .where((a) => attributes.contains(a) && a.rankMeasure != null)
      .firstOrNull
      ?.rankMeasure;
  return ListRequest(
    words: n.replaceAll(_sizeSlot, ' ').replaceAll(_gradeSlot, ' ').replaceAll(RegExp(r'\s+'), ' ').trim(),
    kind: noun?.kind,
    sortKey: sort?.name,
    verb: verb,
    kinds: kinds,
  );
}

/// Words a noun-led list request can't open on: a statement or a question
/// of another shape.
const _notNounLed = {
  'i', 'we', 'my', 'our', 'is', 'are', 'do', 'does', 'can', 'how', 'why', 'where', 'when', 'who',
  'what', 'which', 'the', 'it', 'its', 'you', 'your', 'tell', 'describe',
};

/// "Blueprints that need Hadanite", "Drake ships", "ores in Pyro": a plural
/// list noun among the first three words of a phrase that doesn't open like
/// a statement or another question.
bool _nounLed(String n) {
  final words = n.split(' ');
  if (words.isEmpty || _notNounLed.contains(words.first)) return false;
  for (final w in words.take(3)) {
    if (w.length > 3 && w.endsWith('s') && firstListNoun(w) != null) return true;
  }
  return false;
}

/// The hits a list request takes as filters: not a name that is itself a
/// list word ("coolers" is also a commodity) or list talk ("kinds").
List<EntityHit> listHits(List<EntityHit> hits) => [
      for (final h in hits)
        if (firstListNoun(normalizeName(h.matchedText)) == null &&
            !normalizeName(h.matchedText).split(' ').every(
                (w) => kListFillerWords.contains(singularWord(w)) || kListFillerWords.contains(w)))
          h,
    ];

/// True when [text] is a list request that names something listable by a
/// common noun ("list some blueprints", "what can I mine in Pyro") — game
/// vocabulary, so it's answered without the call word like a question that
/// names a ship.
bool isListRequest(String text, List<EntityHit> hits) {
  final frame = const QuestionParser().parse(text, entityHits: hits);
  return frame.listing != null;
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
  // Proximity words ([_nearestWords]) — they reorder places, they don't
  // describe the thing asked about.
  'closest', 'nearest', 'near', 'nearby', 'around', 'close',
  // Ordinals point back at what the last answer named ("the second one");
  // they don't describe it.
  'first', 'second', 'third', 'fourth', 'fifth', 'last', 'one', 'number',
};

List<String> _extractDescriptors(String text) {
  final n = normalizeName(text);
  return n
      .split(' ')
      .where((w) => w.length > 1 && !_stopwords.contains(w))
      .toList(growable: false);
}

/// Attribute matches for [text]: entity names ([entityHits]) and slot text
/// ("size 3", "grade a") are blanked first, so "size 3 laser repeater"
/// doesn't ask about *size* and "Arbor MH1 Mining Laser" doesn't ask *where*.
/// What the coarse [QuestionKind] implies is added by
/// [QuestionFrame.askedAbout], not here. `rest` is every word no attribute
/// phrase claimed.
_Matched _matchAttributes(String withoutEntities) {
  final n = normalizeName(withoutEntities).replaceAll(_sizeSlot, ' ').replaceAll(_gradeSlot, ' ');
  final all = n.replaceAll(RegExp(r'\s+'), ' ').trim();
  final matched = matchAttributesWithRest(all);
  return (
    attributes: {
      ...matched.attributes,
      if (_howLongIsIt.hasMatch(all)) LoreAttribute.length,
    },
    rest: matched.rest,
    all: all,
  );
}

/// "How long is the Gladius?" (its name already cut out). "How long is the
/// claim time" asks about something else.
final _howLongIsIt = RegExp(r'\bhow long is(?: the| a| an)?$');

/// What [_matchAttributes] read: the attributes named, the words no
/// attribute claimed, and every word (slots gone).
typedef _Matched = ({Set<LoreAttribute> attributes, String rest, String all});

/// Superlatives that name their own attribute ("fastest" ranks speed).
const Map<String, (LoreAttribute, RankOrder)> _impliedSuperlatives = {
  'most expensive': (LoreAttribute.price, RankOrder.highest),
  'hardest hitting': (LoreAttribute.dps, RankOrder.highest),
  'fastest': (LoreAttribute.speed, RankOrder.highest),
  'quickest': (LoreAttribute.speed, RankOrder.highest),
  'slowest': (LoreAttribute.speed, RankOrder.lowest),
  'heaviest': (LoreAttribute.mass, RankOrder.highest),
  'lightest': (LoreAttribute.mass, RankOrder.lowest),
  'toughest': (LoreAttribute.hull, RankOrder.highest),
  'tankiest': (LoreAttribute.hull, RankOrder.highest),
  'sturdiest': (LoreAttribute.hull, RankOrder.highest),
  'deadliest': (LoreAttribute.dps, RankOrder.highest),
  'cheapest': (LoreAttribute.price, RankOrder.lowest),
  'priciest': (LoreAttribute.price, RankOrder.highest),
  'richest': (LoreAttribute.location, RankOrder.highest),
  'rarest': (LoreAttribute.rarity, RankOrder.highest),
  'most valuable': (LoreAttribute.price, RankOrder.highest),
  'most profitable': (LoreAttribute.price, RankOrder.highest),
};

/// Generic superlatives that still mean something with no stat named
/// ("biggest ship", "best fighter", "strongest shield"): the kind's main
/// stat, or its length. "Most", "highest" and their like need a stat.
const _mainStatSuperlatives = {
  'best', 'worst', 'strongest', 'weakest', 'most powerful', ...kSizeSuperlatives,
};

/// Superlatives that rank a sell price, whatever else is said.
const _sellSuperlatives = {'most valuable', 'most profitable'};

/// Superlatives that take their attribute from the rest of the question
/// ("most cargo", "highest DPS") — with no attribute there's nothing to rank
/// on, and the question is answered as a plain one. "top"/"max" are left
/// out on purpose: "top speed", "max range" ask for a value far more often
/// than for a ranking.
const Map<String, RankOrder> _genericSuperlatives = {
  'highest': RankOrder.highest,
  'most': RankOrder.highest,
  'best': RankOrder.highest,
  'largest': RankOrder.highest,
  'biggest': RankOrder.highest,
  'greatest': RankOrder.highest,
  'longest': RankOrder.highest,
  'furthest': RankOrder.highest,
  'farthest': RankOrder.highest,
  'lowest': RankOrder.lowest,
  'least': RankOrder.lowest,
  'smallest': RankOrder.lowest,
  'fewest': RankOrder.lowest,
  'shortest': RankOrder.lowest,
  'worst': RankOrder.lowest,
  'strongest': RankOrder.highest,
  'most powerful': RankOrder.highest,
  'weakest': RankOrder.lowest,
};

final _superlativeIndex = [
  for (final e in _impliedSuperlatives.entries) (phrase: e.key, implied: e.value, order: e.value.$2),
  for (final e in _genericSuperlatives.entries) (phrase: e.key, implied: null, order: e.value),
]..sort((a, b) => b.phrase.split(' ').length.compareTo(a.phrase.split(' ').length));

/// Words that only frame a ranking question, never name its scope.
const _rankFillerWords = {
  ..._stopwords, 'ones', 'there', 'any', 'all', 'out', 'currently', 'right', 'now',
  'place', 'places', 'spot', 'spots', 'should', 'would', 'could', 'go', 'will',
  // Conversation glue ("what's the best system *then*"), and the "s" of
  // "what's" once normalized ("what s").
  'then', 'also', 's',
};

/// A place ranking over whole star systems: "best system to mine iron".
const _systemNouns = {'system', 'systems'};

/// A place ranking about terminals rather than mine sites: "which system
/// sells Agricium for the most".
final _tradeWords =
    RegExp(r'\b(?:sells?|sold|selling|buys?|buying|bought|purchase|rents?|rental|renting)\b');

/// Words that point back at what was just discussed: "what's *its* mass",
/// "best system *then*", "*and* the cheapest place?". Not "that"/"this": a
/// relative clause ("the ship that has…") isn't a reference back.
final _continuationCue = RegExp(r"\b(?:it|its|them|they|then|also|what about)\b|^\W*and\b");

/// A pronoun standing in for the subject itself: with nothing else named,
/// the question is about the last subject whatever else it says ("This
/// means I can only mine *it* in Pyro?"). "then"/"also" only glue a
/// sentence on, so they need the stricter every-word-frames test.
final _subjectPronoun = RegExp(r'\b(?:it|its|them|they)\b');

/// A place standing in for the subject: "what do we have *there*?", "what does
/// *this planet* have?" (found live, after an answer about Nyx I). Not "is
/// there any iron?", "are there any", or "out there", which say nothing of the
/// last answer.
final _placePointer = RegExp(
    r'(?<!\b(?:is|are|was|were|out) )\bthere\b'
    r'|\b(?:this|that|the same) (?:planet|place|moon|system|station|location|city|belt)\b');

/// Whether [normalized] (see `normalizeName`) points back at a place, so a
/// follow-up is read against the last answer's place and not its subject.
bool pointsAtPlace(String normalized) => _placePointer.hasMatch(normalized);

/// "Can I *only* mine it in Pyro?" — with a place named, a yes/no question
/// about whether that place is the only one.
final _onlyWord = RegExp(r'\bonly\b', caseSensitive: false);

/// Words a follow-up can carry besides its question words: "tell me *more*
/// about it", "what *else*".
const _followUpFiller = {'it', 'its', 'them', 'they', 'then', 'also', 'more', 'else'};

final _superlativeWords = {for (final s in _superlativeIndex) ...s.phrase.split(' ')};

/// True when a question that names nothing ([normalized], entity names
/// already cut out) reads as a follow-up to the last one: a pronoun stands
/// in for the subject ("can I only mine *it* in Pyro?"), or every word only
/// frames the question (filler, a superlative, a system noun, "then") and
/// it either points back or asks something (an attribute, a superlative, a
/// system ranking). "Which system is best?" and "what's its mass?" do;
/// "what's the fastest ship then?" doesn't ("ship" scopes it), nor does
/// "tell me about the javelin" (a name that didn't resolve).
bool _readsAsFollowUp(String normalized, _Matched matched) {
  if (_subjectPronoun.hasMatch(normalized) || _placePointer.hasMatch(normalized)) return true;
  final words = matched.rest.split(' ').where((w) => w.isNotEmpty).toList();
  final onlyFraming = words.every((w) =>
      w.length < 2 ||
      _rankFillerWords.contains(w) ||
      _followUpFiller.contains(w) ||
      _systemNouns.contains(w) ||
      _superlativeWords.contains(w));
  if (!onlyFraming) return false;
  final rest = ' ${matched.rest} ';
  final asks = matched.attributes.isNotEmpty ||
      words.any(_systemNouns.contains) ||
      _superlativeIndex.any((s) => rest.contains(' ${s.phrase} '));
  return asks || _continuationCue.hasMatch(normalized);
}

// ---- comparisons: "which is faster, the Gladius or the Arrow?" ---------------

/// Comparatives that name their own attribute, and which end wins.
const Map<String, (LoreAttribute, RankOrder)> _impliedComparatives = {
  'faster': (LoreAttribute.speed, RankOrder.highest),
  'quicker': (LoreAttribute.speed, RankOrder.highest),
  'slower': (LoreAttribute.speed, RankOrder.lowest),
  'heavier': (LoreAttribute.mass, RankOrder.highest),
  'lighter': (LoreAttribute.mass, RankOrder.lowest),
  'tougher': (LoreAttribute.hull, RankOrder.highest),
  'tankier': (LoreAttribute.hull, RankOrder.highest),
  'sturdier': (LoreAttribute.hull, RankOrder.highest),
  'deadlier': (LoreAttribute.dps, RankOrder.highest),
  'hits harder': (LoreAttribute.dps, RankOrder.highest),
  'bigger': (LoreAttribute.size, RankOrder.highest),
  'smaller': (LoreAttribute.size, RankOrder.lowest),
};

/// Comparatives that take their attribute from the question ("more
/// shields", "less cargo", "better DPS").
const Map<String, RankOrder> _genericComparatives = {
  'more': RankOrder.highest,
  'higher': RankOrder.highest,
  'greater': RankOrder.highest,
  'better': RankOrder.highest,
  'larger': RankOrder.highest,
  'longer': RankOrder.highest,
  'less': RankOrder.lowest,
  'fewer': RankOrder.lowest,
  'lower': RankOrder.lowest,
  'worse': RankOrder.lowest,
  'shorter': RankOrder.lowest,
};

/// Plain adjectives that compare inside a "which" question ("which one is
/// slow?", "which is heavy, …"). Not "light": "light fighter" is a role.
const Map<String, (LoreAttribute, RankOrder)> _impliedAdjectives = {
  'fast': (LoreAttribute.speed, RankOrder.highest),
  'quick': (LoreAttribute.speed, RankOrder.highest),
  'slow': (LoreAttribute.speed, RankOrder.lowest),
  'heavy': (LoreAttribute.mass, RankOrder.highest),
  'tough': (LoreAttribute.hull, RankOrder.highest),
  'deadly': (LoreAttribute.dps, RankOrder.highest),
  'big': (LoreAttribute.size, RankOrder.highest),
  'small': (LoreAttribute.size, RankOrder.lowest),
};

/// Every word a comparison is made of: question vocabulary, never a name
/// (`EntityIndex` won't fuzzy-match them: "slow" once matched Glow).
final Set<String> kComparisonWords = {
  for (final w in [..._impliedComparatives.keys, ..._genericComparatives.keys, ..._impliedAdjectives.keys])
    ...w.split(' '),
};

/// Words that set things side by side without a comparative of their own.
final _compareWords =
    RegExp(r'\b(?:compare|compared|comparison|vs|versus|or|than|difference|between|which one|which is)\b');

final _comparativeWords = RegExp('\\b(?:${[
  ..._impliedComparatives.keys,
  ..._genericComparatives.keys,
].map(RegExp.escape).join('|')})\\b');

/// True when [normalized] (entity names already cut out) sets things side by
/// side: a comparative ("faster", "more shields") or a compare word
/// ("compare", "vs", "which one"). With no names of its own, a follow-up
/// like this compares what the last answer named ("which one is slower?").
bool comparisonCue(String normalized) =>
    _compareWords.hasMatch(normalized) || _comparativeWords.hasMatch(normalized);

/// A [Comparison] when [subjects] holds two or more distinct things of one
/// kind and [normalized] (entity names cut out) compares them; else null.
/// The attribute comes from a comparative that names it ("faster"), a
/// superlative ("which is the fastest, …"), else the attribute the question
/// names ("which has more shields"); none is a general comparison.
Comparison? _extractComparison(
  String normalized,
  _Matched matched,
  List<EntityHit> subjects,
) {
  final refs = {for (final h in subjects) h.ref};
  if (refs.length < 2 || refs.map((r) => r.kind).toSet().length != 1) return null;
  if (subjects.any((h) => h.family != null && h.ref.id == h.family)) return null;
  final text = ' $normalized ';
  final yesNo = RegExp(r'^\s*(?:is|are|does|do|has|was)\b').hasMatch(normalized) && text.contains(' than ');
  for (final e in _impliedComparatives.entries) {
    if (text.contains(' ${e.key} ')) {
      return Comparison(attribute: e.value.$1, order: e.value.$2, word: e.key, yesNo: yesNo);
    }
  }
  for (final s in _superlativeIndex.where((s) => s.implied != null)) {
    if (text.contains(' ${s.phrase} ')) {
      return Comparison(attribute: s.implied!.$1, order: s.order, word: s.phrase);
    }
  }
  if (text.contains(' which ')) {
    for (final e in _impliedAdjectives.entries) {
      if (text.contains(' ${e.key} ')) {
        // Said back as the comparative: "slow" -> "slower".
        final word = _impliedComparatives.entries
            .where((c) => c.value == e.value && c.key.startsWith(e.key.substring(0, 3)))
            .firstOrNull
            ?.key;
        return Comparison(attribute: e.value.$1, order: e.value.$2, word: word);
      }
    }
  }
  if (!comparisonCue(normalized) && !_superlativeIndex.any((s) => text.contains(' ${s.phrase} '))) {
    return null;
  }
  final asked = LoreAttribute.values
      .where((a) => matched.attributes.contains(a) && a.isFact && a.rankMeasure != null)
      .firstOrNull;
  final generic = [
    for (final e in _genericComparatives.entries)
      if (text.contains(' ${e.key} ')) e.value,
    for (final s in _superlativeIndex.where((s) => s.implied == null))
      if (text.contains(' ${s.phrase} ')) s.order,
  ].firstOrNull;
  // "Which is the biggest, …": how big they are.
  final bySize = asked == null && kSizeSuperlatives.any((w) => text.contains(' $w '));
  return Comparison(
    attribute: bySize ? LoreAttribute.size : asked,
    order: generic ?? RankOrder.highest,
    yesNo: yesNo && asked != null,
  );
}

/// [hits] in the order the question says them ("the Gladius or the Arrow"):
/// the answer and "the second one" follow that order.
List<EntityHit> _inSaidOrder(List<EntityHit> hits, String normalized) {
  int at(EntityHit h) {
    final words = normalizeName(h.matchedText);
    final i = words.isEmpty ? -1 : normalized.indexOf(words);
    return i < 0 ? normalized.length : i;
  }

  // Ties (a name not in the text, carried over) keep their order.
  final indexed = [for (final (i, h) in hits.indexed) (i: i, at: at(h), hit: h)]
    ..sort((a, b) => a.at != b.at ? a.at.compareTo(b.at) : a.i.compareTo(b.i));
  return [for (final e in indexed) e.hit];
}

// ---- follow-ups: "and the Arrow?", "the second one" -------------------------

/// Words an elliptical follow-up is made of besides the name it brings:
/// "and the Arrow?", "no, I meant the Aurora MR", "what about in Nyx?".
const _glueWords = {
  'and', 'what', 'about', 'how', 'no', 'nope', 'not', 'i', 'meant', 'mean', 'actually', 'instead',
  'the', 'a', 'an', 'one', 'then', 'rather', 'sorry', 'wait', 'oh', 'ok', 'okay', 'so', 'of', 'for',
  'in', 'at', 'on', 'near', 'around', 'that', 'this', 's', 'please', 'also', 'same', 'with', 'like',
};

/// True when [rest] (entity names cut out) is only glue: the utterance asks
/// nothing of its own beyond what it names.
bool _onlyGlue(String rest) =>
    rest.split(' ').where((w) => w.isNotEmpty).every(_glueWords.contains);

/// "The second one", "the last one", "number three". "One" is required:
/// "first person view" is a command, not a reference back.
final _ordinals = RegExp(
    r'\b(?:the )?(first|second|third|fourth|fifth|last|1st|2nd|3rd|4th|5th) one\b|\bnumber (one|two|three|four|five|[1-5])\b');

const _ordinalIndex = {
  'first': 0, '1st': 0, 'one': 0, '1': 0,
  'second': 1, '2nd': 1, 'two': 1, '2': 1,
  'third': 2, '3rd': 2, 'three': 2, '3': 2,
  'fourth': 3, '4th': 3, 'four': 3, '4': 3,
  'fifth': 4, '5th': 4, 'five': 4, '5': 4,
  'last': -1,
};

/// The entry "the second one", "the last one", "number three" points at
/// (0-based, -1 for the last), or null when [text] has no ordinal.
int? ordinalReference(String text) {
  final m = _ordinals.firstMatch(normalizeName(text));
  if (m == null) return null;
  return _ordinalIndex[m.group(1) ?? m.group(2)];
}

final _rentWords = RegExp(r'\b(?:rent|rental|renting|rented)\b');
final _sellWords = RegExp(r'\b(?:sell|sold|selling)\b');

/// Which terminal price [normalized] asks about: renting, selling, else
/// buying ("how much is the Hornet" is what it costs the pilot).
PriceSide priceSideOf(String normalized) => _rentWords.hasMatch(normalized)
    ? PriceSide.rent
    : _sellWords.hasMatch(normalized)
        ? PriceSide.sell
        : PriceSide.buy;

/// The kinds a ranking can rank.
const _rankedKinds = {ListKind.ship, ListKind.item, ListKind.commodity};

/// Words that make a price question about places, not things.
final _placeWords = RegExp(r'\b(?:where|place|places|spot|spots|system|systems)\b');

/// Stat words that also describe what's ranked ("heavy fighter", "mining
/// ship"), so they stay in the scope whatever is ranked.
const _roleStatWords = {'heavy', 'mining'};

/// [words] without [attribute]'s own phrases ("most *cargo*"), except where
/// one is part of a category's name ("strongest *shield* generator").
String _withoutStatWords(String words, LoreAttribute attribute) {
  var out = ' $words ';
  final categories = [
    for (final c in kListCategories)
      for (final n in c.nouns)
        if (' ${singularWords(words)} '.contains(' ${singularWords(n)} ')) ' ${singularWords(n)} ',
  ];
  for (final p in attribute.phrases) {
    if (_roleStatWords.contains(p)) continue;
    if (categories.any((c) => c.contains(' ${singularWords(p)} '))) continue;
    out = out.replaceAll(' $p ', ' ');
  }
  return out.trim();
}

/// A superlative's [Ranking], or null when [text] has none or it can't be
/// answered as a ranking: a generic superlative names no attribute and no
/// kind of thing, the attribute has no sort key, a place ranking (where to
/// mine, where to sell) has no entity to rank the places of, or a ranking of
/// things names one specific item/ship ("is the Gladius the fastest") — that
/// asks for its value, not a list. [Ranking.scopeWords] is what's left once
/// entity names, slots, the superlative, the ranked stat and filler are gone
/// ("light fighter", "drake ship") — the repository filters by it as a list
/// question's words.
Ranking? _extractRanking(
  String normalized,
  _Matched matched,
  List<EntityHit> hits,
) {
  final text = ' ${matched.rest} ';
  final hit = _superlativeIndex.where((s) => text.contains(' ${s.phrase} ')).firstOrNull;
  if (hit == null) return null;
  final bySystem = _systemNouns.any((n) => text.contains(' $n '));
  final top = hits.firstOrNull;
  // A family or series hit: its id is its own family.
  final namesSet = top != null && top.family != null && top.ref.id == top.family;
  // A kind of thing ("ship", "fighter", "shield") or a family to rank.
  final namesKind = namesSet || _rankedKinds.contains(firstListNoun(matched.all)?.kind);

  final LoreAttribute? attribute;
  if (hit.implied != null) {
    attribute = hit.implied!.$1;
  } else if (bySystem &&
      !matched.attributes.contains(LoreAttribute.location) &&
      !matched.attributes.contains(LoreAttribute.price)) {
    // "Best system": a place ranking whose attribute is in the verb, if
    // any — trading ("which system sells Agricium for the most") ranks
    // terminals, anything else ("best system then", "best system to mine
    // it") ranks mine sites.
    attribute = _tradeWords.hasMatch(normalized) ? LoreAttribute.price : LoreAttribute.location;
  } else {
    final asked = matched.attributes;
    // "radar signature" also matches its alternative, the rock scanner
    // signal — ranking on the rankable one would answer about rocks when a
    // ship's signature was meant. Ambiguous, so no ranking.
    bool ambiguous(LoreAttribute a) => kAlternativeAttributes.any((g) =>
        g.contains(a) && g.any((o) => o != a && asked.contains(o) && o.rankMeasure == null));
    // With nothing named, "mining" describes a ship, not a place to mine.
    attribute = asked.contains(LoreAttribute.price)
        ? LoreAttribute.price
        : asked.contains(LoreAttribute.location) && hits.isNotEmpty
            ? LoreAttribute.location
            : LoreAttribute.values
                .where((a) => asked.contains(a) && a.rankMeasure != null && !ambiguous(a))
                .firstOrNull;
    // No stat named ("biggest ship"): the repository takes the main one. A
    // stat that can't be ranked ("biggest radar signature") is not that.
    if (attribute == null &&
        (!_mainStatSuperlatives.contains(hit.phrase) || !namesKind || asked.any((a) => a.isFact))) {
      return null;
    }
  }

  final across = attribute == LoreAttribute.price &&
      !_placeWords.hasMatch(normalized) &&
      (top == null ? namesKind : namesSet);
  final byPlace = attribute == LoreAttribute.location || (attribute == LoreAttribute.price && !across);
  if (!byPlace &&
      attribute != null &&
      attribute != LoreAttribute.price &&
      attribute != LoreAttribute.rarity &&
      attribute.rankMeasure == null) {
    return null;
  }
  if (byPlace ? top == null : (top != null && !namesSet)) return null;

  final side = attribute != LoreAttribute.price
      ? null
      : _sellSuperlatives.contains(hit.phrase)
          ? PriceSide.sell
          : priceSideOf(normalized);
  // "best"/"worst" are the pilot's view: the best price to buy or rent at is
  // the lowest one.
  final flips = (side == PriceSide.buy || side == PriceSide.rent) &&
      (hit.phrase == 'best' || hit.phrase == 'worst');
  final order = flips
      ? (hit.order == RankOrder.highest ? RankOrder.lowest : RankOrder.highest)
      : hit.order;

  final words = attribute == null ? matched.all : _withoutStatWords(matched.all, attribute);
  final scopeWords = ' $words '
      .replaceAll(' ${hit.phrase} ', ' ')
      .split(' ')
      .where((w) => w.isNotEmpty && !_rankFillerWords.contains(w) && !_systemNouns.contains(w))
      .join(' ');
  return Ranking(attribute, order,
      word: hit.phrase,
      implied: hit.implied != null,
      side: side,
      scopeWords: scopeWords,
      acrossThings: across,
      level: byPlace && bySystem ? PlaceLevel.system : PlaceLevel.site);
}

/// True when [hit]'s words sit inside a stat phrase the question
/// ([normalized]) uses: "armor", "hydrogen fuel", or the "power" of "power
/// generation" (a commodity is named "Power:" — found by the real-corpus
/// sweep).
bool _inStatPhrase(EntityHit hit, String normalized) {
  final words = ' ${normalizeName(hit.matchedText)} ';
  final question = ' $normalized ';
  for (final a in LoreAttribute.values.where((a) => a.isFact)) {
    for (final p in a.phrases) {
      if (question.contains(' $p ') && ' $p '.contains(words)) return true;
    }
  }
  return false;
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
  /// attribute matching. [carriedSubject] is the conversation's subject for
  /// a question that named none ([QuestionFrame.followsUp]); it's answered
  /// about as if it had been said, and the frame is marked
  /// [QuestionFrame.carried].
  QuestionFrame parse(
    String text, {
    String? addressedCall,
    List<EntityHit> entityHits = const [],
    EntityHit? carriedSubject,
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

    // A stat that is also some entity's name ("armor", "hydrogen fuel" are
    // commodities) is the stat when the question names something else —
    // "What's the Gladius's armor?" asks about the Gladius.
    final question = normalizeName(text);
    final named = entityHits.where((h) => !_inStatPhrase(h, question)).toList();
    var hits = [
      // Not in the text, so nothing of it is stripped from the question.
      if (carriedSubject != null)
        EntityHit(ref: carriedSubject.ref, family: carriedSubject.family, score: 1, matchedText: ''),
      ...named.isEmpty ? entityHits : named,
    ];

    // "I'm at Lorville": where the pilot is, not a question about Lorville.
    if (isLocationStatement(text, hits)) {
      final place = hits.firstWhere((h) => h.ref.kind == EntityKind.location);
      return QuestionFrame(
        rawText: text,
        kind: QuestionKind.statesLocation,
        entityHits: hits,
        addressedShipId: addressedCall,
        near: place.ref,
      );
    }

    // A place named alongside the subject ("mine iron near Hurston", "buy
    // the Panther in Lorville") is where the answer is relative to, not
    // what it's about — it leaves the hits the answer is built from.
    final subjects = hits.where((h) => h.ref.kind != EntityKind.location).toList();
    final nearHit = subjects.isEmpty
        ? null
        : hits.where((h) => h.ref.kind == EntityKind.location).firstOrNull;
    if (nearHit != null) hits = subjects;

    final withoutEntities = _stripEntities(text, [...hits, ?nearHit]);
    final matched = _matchAttributes(withoutEntities);
    final comparison = _extractComparison(normalizeName(withoutEntities), matched, subjects);
    if (comparison != null) hits = _inSaidOrder(hits, question);
    final ranking = comparison != null ? null : _extractRanking(normalizeName(withoutEntities), matched, hits);
    var kind = _classify(withoutEntities);
    // "Which ship has the most cargo" ranks ships; it isn't a search for one.
    if (ranking != null && kind == QuestionKind.identifyShip) kind = QuestionKind.describe;
    // "which ship has two seats and cargo" — those words are search terms
    // for the ship, not attributes to report on.
    final attributes = kind == QuestionKind.identifyShip
        ? const <LoreAttribute>{}
        : {...matched.attributes, ?ranking?.attribute, ?comparison?.attribute};
    // A superlative ranks; a where-to question about one thing is about
    // that thing ("find me a place to mine iron"); anything else with a
    // list cue and a set lists.
    final aboutOne = subjects.isNotEmpty &&
        (kind == QuestionKind.whereToMine || kind == QuestionKind.howToGet);
    final listing = ranking != null || aboutOne || comparison != null
        ? null
        : _extractList(text, [...hits, ?nearHit], matched.attributes);
    return QuestionFrame(
      listing: listing,
      comparison: comparison,
      elliptical: hits.isNotEmpty &&
          matched.attributes.isEmpty &&
          ranking == null &&
          comparison == null &&
          listing == null &&
          _onlyGlue(matched.rest),
      rawText: text,
      kind: kind,
      entityHits: hits,
      slots: slots,
      unknownFacets: unknown,
      descriptors: _extractDescriptors(text),
      addressedShipId: addressedCall,
      attributes: attributes,
      ranking: ranking,
      priceSide: attributes.contains(LoreAttribute.price) || kind == QuestionKind.howToGet
          ? priceSideOf(normalizeName(withoutEntities))
          : null,
      near: nearHit?.ref,
      wantsNearest: _nearestWords.hasMatch(withoutEntities),
      followsUp: subjects.isEmpty &&
          addressedCall == null &&
          kind != QuestionKind.identifyShip &&
          _readsAsFollowUp(normalizeName(withoutEntities), matched),
      carried: carriedSubject != null,
      onlyIn: nearHit != null && _onlyWord.hasMatch(withoutEntities) ? nearHit.ref : null,
    );
  }
}
