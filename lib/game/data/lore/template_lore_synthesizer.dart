/// The no-LLM answer path (`docs/lore-rag-plan.md` §6) — instant, English,
/// built straight from [LoreContext]'s already-decided facts. Never invents:
/// every sentence is assembled from [LoreCandidate.facts] /
/// [LoreContext.stockOnShips] / [LoreContext.listings] / [LoreContext.mineSites]
/// / [LoreContext.passages].
///
/// Answers are shaped by [QuestionFrame.askedAbout]: a question naming an
/// attribute ("mass of the Panther") gets that fact alone, in one sentence (a
/// one-line identity only when the fact is missing); only a general "tell
/// me about X" gets the full description.
library;

import 'dart:math';

import '../../../core/text/natural_join.dart';
import '../../../core/text/normalize.dart';
import '../../../core/trace/command_trace.dart';
import '../../domain/lore/exploration.dart';
import '../../domain/lore/lore_entities.dart';
import '../../domain/lore/lore_reply.dart';
import '../../domain/lore/lore_session.dart';
import '../../domain/lore/proximity.dart';
import '../../domain/lore/prose_markup.dart';
import 'entity_index.dart' show isGroupId;
import 'ingest/corpus_manifest.dart';

/// Opening phrases, one bank per [LoreDecision] shape. A [_SeededPicker]
/// cycles each bank so six consecutive replies of the same shape don't sound
/// robotic, without ever repeating the immediately-previous opener. Each
/// opener is a short, complete sentence on its own — the body that follows
/// is a separate sentence, never a dash-joined fragment.
class PhraseBank {
  const PhraseBank();

  List<String> get answerOpeners => const [
        'Here you go.',
        "That's the one.",
        'Got it.',
        'Sure thing.',
        'Right, so.',
      ];

  List<String> get askOpeners => const [
        'Quick check first.',
        'One thing first.',
        'Before I answer.',
        "Let's narrow it down.",
        'One more detail needed.',
      ];

  List<String> get teachOpeners => const [
        'No worries.',
        "Here's the thing.",
        'Let me explain.',
        'Good question.',
      ];

  List<String> get notFoundOpeners => const [
        'Hmm.',
        'No luck there.',
        "Can't find that one.",
      ];

  /// What follows a not-found opener. Each says "I don't have", which the
  /// question corpus guards on.
  List<String> get notFoundTails => const [
        "I don't have anything on that yet.",
        "I don't have that on file yet.",
        "I don't have data on that one.",
      ];
}

/// Cycles [options] as a shuffled bag so every option is used once before any
/// repeats, and a fresh cycle never starts on the opener that just closed the
/// previous one.
class _SeededPicker {
  _SeededPicker(this._options, this._random) {
    _refill();
  }

  final List<String> _options;
  final Random _random;
  final List<String> _bag = [];
  String? _last;

  void _refill() {
    _bag
      ..clear()
      ..addAll(_options)
      ..shuffle(_random);
    if (_bag.length > 1 && _bag.first == _last) {
      _bag.add(_bag.removeAt(0));
    }
  }

  String next() {
    if (_bag.isEmpty) _refill();
    final picked = _bag.removeAt(0);
    _last = picked;
    return picked;
  }
}

/// Raw `items.type` values aren't prose ("WeaponGun", "Char_Armor_Torso") —
/// the ones a plain split would say wrong or awkwardly ("It's a pants")
/// are named here; the rest read fine split ([itemTypeNoun]).
const _kItemTypeNames = {
  'WeaponGun': 'gun',
  'MissileLauncher': 'missile launcher',
  'Shield': 'shield generator',
  'WeaponPersonal': 'personal weapon',
  'WeaponAttachment': 'weapon attachment',
  'WeaponMining': 'mining laser',
  'MiningModifier': 'mining module',
  'SalvageModifier': 'salvage module',
  'Gadget': 'mining gadget',
  'Armor': 'ship armor',
  'Paints': 'ship paint',
  'Char_Armor_Helmet': 'helmet',
  'Char_Armor_Torso': 'chest armor piece',
  'Char_Armor_Arms': 'arm armor piece',
  'Char_Armor_Legs': 'leg armor piece',
  'Char_Armor_Undersuit': 'undersuit',
  'Char_Armor_Backpack': 'backpack',
  'Char_Clothing_Torso_0': 'shirt',
  'Char_Clothing_Torso_1': 'jacket',
  'Char_Clothing_Legs': 'pair of pants',
  'Char_Clothing_Feet': 'pair of shoes',
  'Char_Clothing_Hands': 'pair of gloves',
  'Char_Clothing_Hat': 'hat',
  'Char_Clothing_Backpack': 'backpack',
  'Char_Accessory_Eyes': 'pair of glasses',
  'FPS_Consumable': 'medical item',
  'Food': 'food item',
  'Flair_Surface': 'decoration',
  'Flair_Wall': 'wall decoration',
  'Flair_Floor': 'decoration',
  'Flair_Cockpit': 'cockpit decoration',
  'Misc': 'item',
  'Usable': 'item',
};

/// An item's API type as said aloud: [_kItemTypeNames], else its words
/// split ("QuantumFuelTank" -> "quantum fuel tank", "ExternalFuelTank" ->
/// "external fuel tank").
String itemTypeNoun(String type) {
  final named = _kItemTypeNames[type];
  if (named != null) return named;
  final words = <String>[];
  for (final part in type.split('_')) {
    final buf = StringBuffer();
    for (var i = 0; i < part.length; i++) {
      final c = part[i];
      if (i > 0 && c.toUpperCase() == c && c.toLowerCase() != c && buf.isNotEmpty) {
        words.add(buf.toString());
        buf.clear();
      }
      buf.write(c.toLowerCase());
    }
    if (buf.isNotEmpty) words.add(buf.toString());
  }
  return words.where((w) => w != 'char' && w != 'fps').join(' ');
}

/// How many mine sites / shop listings / ships a place answer names before
/// summarising the rest as "plus N more".
const _kMaxPlaces = kMaxPlacesNamed;

/// Terminals quoted per price side — spoken, three places is plenty.
const _kMaxListed = kMaxTerminalsNamed;

/// Places a "closest to …" answer names.
const _kMaxNearest = 3;

/// An answer that is itself a yes or a no ("No, Tungsten is also mined …").
final _yesNo = RegExp(r'^(?:Yes|No),');

/// The closing offer after an answer that summarised its places.
String offerText(OfferActivity activity) => switch (activity) {
      OfferActivity.mine =>
        "Heading out to mine it? Tell me where you are and I'll point you to the closest spots.",
      OfferActivity.collect =>
        "Heading out to collect it? Tell me where you are and I'll point you to the closest spots.",
      OfferActivity.buy || OfferActivity.sell || OfferActivity.rent =>
        "Tell me where you are and I'll find the closest terminal.",
    };

/// "Where are you?" for a "closest" question with no known location.
const kAskLocationText = 'Where are you? Name a planet, moon or station.';

/// "Lorville on Hurston", "Everus Harbor near Hurston", "Hurston in
/// Stanton" — a place and its parent, read aloud.
String placeWithParent(PlacePath path) {
  final place = path.place;
  if (place == null) return '';
  if (path.nodes.length < 2) return place.name;
  final parent = path.nodes[1];
  if (parent.kind == 'system' || path.nodes.length == 2) {
    return '${place.name} in ${parent.name}';
  }
  const surface = {'landingzone', 'outpost', 'city', 'hathor', 'cave'};
  return '${place.name} ${surface.contains(place.kind) ? 'on' : 'near'} ${parent.name}';
}

/// Mine-site kinds grouped the way an overview names them, in the order it
/// names them.
const _siteKindGroups = <(Set<String>, String)>[
  ({'asteroid_belt', 'asteroid_cluster', 'cluster', 'ring'}, 'in asteroid fields'),
  ({'lagrange', 'lagrange_field'}, 'at Lagrange points'),
  ({'hathor', 'cave'}, 'in caves'),
  ({'outpost'}, 'around outposts'),
  ({'station', 'landingzone'}, 'at stations'),
];

String _article(String word) =>
    word.isNotEmpty && 'AEIOU'.contains(word[0].toUpperCase()) ? 'an' : 'a';

String _capitalize(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// "10,000 aUEC" — whole credits, grouped.
String _aUec(double price) => '${formatMeasureNumber(price.roundToDouble())} aUEC';

/// The verb phrase answering [attr] with [value] inlined — several are
/// joined with "and" ("weighs 200 kg and has a range of 1924 m").
String _predicate(LoreAttribute attr, String value) => switch (attr) {
      LoreAttribute.mass => 'weighs $value',
      LoreAttribute.range => 'has a range of $value',
      LoreAttribute.rateOfFire => 'fires at $value',
      // A ship's total already says "DPS (… sustained)".
      LoreAttribute.dps => value.endsWith(')') ? 'deals $value' : 'deals $value DPS',
      LoreAttribute.temperature => 'keeps its wearer alive from $value',
      LoreAttribute.damageReduction => 'takes $value off each hit',
      LoreAttribute.gforce => 'changes its wearer\'s g-force tolerance by $value',
      LoreAttribute.radiation => 'holds off $value of radiation',
      LoreAttribute.carryCapacity => 'carries $value',
      LoreAttribute.weaponModifiers => 'changes $value',
      LoreAttribute.zoom => 'zooms $value',
      // A part's size is a class ("size 3"), a ship's its dimensions.
      LoreAttribute.size => value.endsWith(' high') ? 'is $value' : 'is size $value',
      LoreAttribute.grade => 'is grade $value',
      LoreAttribute.manufacturer => 'is made by $value',
      LoreAttribute.role => 'is ${_article(value)} ${value.toLowerCase()}',
      LoreAttribute.crew => 'takes a crew of $value',
      LoreAttribute.cargo => 'carries $value of cargo',
      LoreAttribute.loadout => 'comes with $value',
      LoreAttribute.shield => 'has $value of shields',
      LoreAttribute.rarity => 'is ${value.toLowerCase()}',
      LoreAttribute.shieldRegen => 'regenerates $value',
      LoreAttribute.spoolTime => 'spools up in $value',
      LoreAttribute.ammo => 'holds $value',
      LoreAttribute.missileDamage => 'deals $value damage',
      LoreAttribute.lockTime => 'locks on in $value',
      LoreAttribute.tracking => 'tracks $value signatures',
      LoreAttribute.boostSpeed => 'boosts to $value',
      LoreAttribute.agility => 'turns at $value',
      LoreAttribute.armor => 'has $value of armor',
      _ => 'has ${_article(attr.label)} ${attr.label} of $value',
    };

// ---- lists: "list me some blueprints" ------------------------------------------

/// Role words that read as a plural noun ("light fighters"); any other role
/// reads as `<role> ships` ("medium freight ships").
const _countableRoles = {
  'fighter', 'bomber', 'gunship', 'dropship', 'interceptor', 'corvette', 'frigate', 'destroyer',
  'tank', 'carrier', 'pathfinder',
};

/// Nouns with no plural of their own.
const _uncountable = {'armor', 'remains', 'food', 'clothing', 'equipment', 'gear', 'ammo'};

/// [noun] for [count] of it: "helmet" / "helmets", "torso armor", "pair of
/// pants" / "pairs of pants", "FPS weapons".
String _countNoun(String noun, int count) {
  if (count == 1) return noun;
  if (noun.startsWith('pair of ')) return 'pairs of ${noun.substring(8)}';
  final last = noun.split(' ').last;
  if (_uncountable.contains(last.toLowerCase())) return noun;
  if (RegExp(r'(?:s|sh|ch|x)$').hasMatch(noun)) return '${noun}es';
  if (RegExp(r'[^aeiou]y$').hasMatch(noun)) return '${noun.substring(0, noun.length - 1)}ies';
  return '${noun}s';
}

String _rolePlural(String role, int count) {
  if (count == 1) return role;
  return _countableRoles.contains(role.split(' ').last) ? '${role}s' : '$role ships';
}

/// "219 helmets", "158 from Headhunters", "24 heavy fighters", "12 by Drake".
String _breakdownRow(ListFacet facet, String label, int count) {
  final n = formatMeasureNumber(count.toDouble());
  return switch (facet) {
    ListFacet.type => '$n ${_countNoun(label, count)}',
    ListFacet.role => '$n ${_rolePlural(label, count)}',
    ListFacet.maker => '$n by $label',
    ListFacet.giver => '$n from $label',
    ListFacet.makes => '$n making ${_countNoun(label, 2)}',
    _ => '$n $label',
  };
}

/// "a type", "a mission giver" — what the offer invites narrowing by.
String _facetChoice(ListFacet facet) => switch (facet) {
      ListFacet.type => 'a type',
      ListFacet.maker => 'a maker',
      ListFacet.size => 'a size',
      ListFacet.grade => 'a grade',
      ListFacet.role => 'a role',
      ListFacet.giver => 'a mission giver',
      ListFacet.method => "how it's gathered",
      ListFacet.illegal => 'legal or illegal',
      ListFacet.makes => 'what they make',
      _ => 'a ${facet.name}',
    };

/// "a, b or c".
String _orJoin(List<String> parts) => parts.length <= 1
    ? parts.join()
    : '${parts.sublist(0, parts.length - 1).join(', ')} or ${parts.last}';

/// A list answer's words: an overview of a big mixed list (how it breaks
/// down, and what to narrow by), a page of examples strongest first (and
/// "more"), everything when it's short, or what it couldn't find. [hedged]
/// marks the replies that open on their own words.
({String text, String? followUp, List<String> used, bool hedged}) listReply(ListResult r) {
  String n(int v) => formatMeasureNumber(v.toDouble());
  String entry(ListEntry e) => e.keyText == null ? e.name : '${e.name} (${e.keyText})';

  if (r.namesNothing) {
    return (
      text: 'What should I list? Blueprints, ships, weapons, armor, ores, places, missions or terminals.',
      followUp: null,
      used: const [],
      hedged: true,
    );
  }
  final note = r.unmatched.isEmpty ? '' : 'I don\'t know "${r.unmatched.join(' ')}". ';
  if (r.total == 0) {
    final b = r.broader;
    return (
      text: "${note}I don't have any ${r.label}."
          '${b == null || b.total == 0 ? '' : ' There are ${n(b.total)} ${b.label}.'}',
      followUp: null,
      used: const [],
      hedged: true,
    );
  }

  final page = r.page;
  final used = [for (final e in page) e.name];
  final left = r.total - r.nextFrom;
  final nextCount = left < kMaxListed ? left : kMaxListed;
  if (r.paging) {
    if (page.isEmpty) {
      return (text: "That's all ${n(r.total)} ${r.label}.", followUp: null, used: used, hedged: true);
    }
    return (
      text: '${n(r.from + 1)}-${n(r.nextFrom)} of ${n(r.total)}: ${naturalJoin([for (final e in page) entry(e)])}.',
      followUp: left > 0 ? 'Say "more" for the next ${n(nextCount)}.' : "That's all of them.",
      used: used,
      hedged: true,
    );
  }

  final choices = [
    for (final f in [?r.breakdownFacet, ...r.nextFacets.where((f) => f != r.breakdownFacet)])
      _facetChoice(f),
    if (r.startCount case final s?) 'the ${n(s)} you start with',
  ];
  if (r.total == 1) {
    return (
      text: '$note${_capitalize(r.label)}: only ${entry(page.single)}.',
      followUp: null,
      used: used,
      hedged: note.isNotEmpty,
    );
  }
  if (r.total <= kMaxListed) {
    return (
      text: '$note${_capitalize('${n(r.total)} ${r.label}')}: ${naturalJoin([for (final e in page) entry(e)])}.',
      followUp: null,
      used: used,
      hedged: note.isNotEmpty,
    );
  }
  if (!r.showsEntries) {
    final shownCount = r.breakdown.fold<int>(0, (a, b) => a + b.count);
    final others = r.total - shownCount;
    final rows = [
      for (final b in r.breakdown) _breakdownRow(r.breakdownFacet!, b.label, b.count),
    ];
    final breakdown = others > 0 ? '${rows.join(', ')} and ${n(others)} others' : naturalJoin(rows);
    return (
      text: '${note}There are ${n(r.total)} ${r.label}: $breakdown.',
      followUp: choices.isEmpty ? null : 'Want ${_orJoin(choices)}?',
      used: [for (final b in r.breakdown) '${b.count} ${b.label}'],
      hedged: note.isNotEmpty,
    );
  }
  return (
    text: '$note${_capitalize('${n(r.total)} ${r.label}')}. ${r.sortHeading ?? 'For example'}: '
        '${[for (final e in page) entry(e)].join(', ')} and ${n(r.total - page.length)} more.',
    followUp: 'Say "more" for the next ${n(nextCount)}'
        '${choices.isEmpty ? '' : ', or narrow it by ${_orJoin(choices)}'}.',
    used: used,
    hedged: note.isNotEmpty,
  );
}

/// The body of an [Answer], whether it already opens with its own honest
/// caveat ([hedged] — no cheerful opener in front of it), and the fact
/// values it actually drew on (the trace dialog's "Facts used").
typedef _Body = ({String text, bool hedged, List<String> used});

/// One candidate's value for the attribute being compared.
typedef _Row = ({String name, String? maker, String? size, String? value});

class TemplateLoreSynthesizer implements LoreAnswerSynthesizer {
  /// [withOpeners] off gives bare drafts ("The Gladius has a speed of …")
  /// for `LlmLorePolisher` to reword — the LLM supplies its own natural
  /// opening, and a canned "Right, so." would only be reworded away.
  TemplateLoreSynthesizer(
      {this.bank = const PhraseBank(), Random? random, this.withOpeners = true})
      : _random = random ?? Random() {
    _answer = _SeededPicker(bank.answerOpeners, _random);
    _ask = _SeededPicker(bank.askOpeners, _random);
    _teach = _SeededPicker(bank.teachOpeners, _random);
    _notFound = _SeededPicker(bank.notFoundOpeners, _random);
    _notFoundTail = _SeededPicker(bank.notFoundTails, _random);
  }

  final PhraseBank bank;
  final Random _random;
  final bool withOpeners;
  late final _SeededPicker _answer;
  late final _SeededPicker _ask;
  late final _SeededPicker _teach;
  late final _SeededPicker _notFound;
  late final _SeededPicker _notFoundTail;

  @override
  Future<LoreReply> synthesize(
    LoreDecision decision, {
    required String languageTag,
    int? turnSeed,
    List<LoreTurn> history = const [],
  }) async {
    final sw = Stopwatch()..start();
    final String answer;
    final LoreOutcome outcome;
    var used = const <String>[];
    var hedged = false;
    String? followUp;
    LoreTable? table;
    switch (decision) {
      case Answer(:final context) when context.list != null:
        final list = listReply(context.list!);
        // Pages and admissions open on their own words.
        final text = list.hedged || !withOpeners ? list.text : '${_answer.next()} ${list.text}';
        followUp = list.followUp;
        answer = followUp == null ? text : '$text $followUp';
        used = list.used;
        hedged = list.hedged;
        outcome = LoreOutcome.answered;
      case Answer(:final context, :final offer):
        final body = _answerBody(context);
        // A "found it" opener right before an admission that it didn't find
        // that detail reads as self-contradictory — skip it when hedging.
        // A yes/no answer opens on its own "Yes,"/"No," ("Sure thing. No, …"
        // reads backwards).
        final text = body.hedged || !withOpeners || _yesNo.hasMatch(body.text)
            ? body.text
            : '${_answer.next()} ${body.text}';
        followUp = offer == null ? null : offerText(offer);
        answer = followUp == null ? text : '$text $followUp';
        used = body.used;
        hedged = body.hedged;
        outcome = LoreOutcome.answered;
        table = _comparisonTable(context);
      case AskLocation():
        answer = kAskLocationText;
        outcome = LoreOutcome.asked;
      case Noted(:final path, :final location):
        final where = path.isEmpty ? location.name : placeWithParent(path);
        answer = "Got it, you're ${path.place?.kind == 'system' ? 'in' : 'at'} $where.";
        used = [where];
        outcome = LoreOutcome.noted;
      case Ask(:final facet, :final options):
        answer = '${_ask.next()} ${_askBody(facet, options)}';
        used = options;
        outcome = LoreOutcome.asked;
      case Teach(:final facet):
        answer = '${_teach.next()} ${kFacetExplainers[facet] ?? ''}';
        used = [kFacetExplainers[facet] ?? ''];
        outcome = LoreOutcome.taught;
      case NotFound():
        answer = '${_notFound.next()} ${_notFoundTail.next()}';
        outcome = LoreOutcome.notFound;
    }
    sw.stop();

    return LoreReply(
      answer: answer.trim(),
      usedFacts: used,
      sources: _sources(decision),
      languageTag: languageTag,
      mode: LoreReplyMode.template,
      outcome: outcome,
      latency: sw.elapsed,
      understood: understandingOf(decision),
      hedged: hedged,
      followUp: followUp,
      table: table,
      stages: [
        TraceStep(label: 'Draft', status: TraceStepStatus.ok, durationMs: sw.elapsedMilliseconds),
      ],
    );
  }

  _Body _answerBody(LoreContext ctx) {
    if (ctx.frame.comparison case final comparison? when ctx.candidates.length >= 2) {
      return _compared(ctx.candidates, comparison);
    }
    if (_blueprintAnswer(ctx) case final body?) return body;
    if (ctx.frame.ranking case final ranking?) {
      if (_ranked(ctx, ranking) case final body?) return body;
    }
    final asked = ctx.frame.askedAbout;
    if (asked.isNotEmpty && ctx.candidates.length == 1) {
      return _focusedOne(ctx, ctx.candidates.single, asked);
    }
    if (asked.any((a) => a.isFact) && ctx.candidates.length > 1) {
      return _comparison(ctx, asked);
    }
    return _general(ctx);
  }

  // ---- blueprints: "where do I get the Killshot Rifle blueprint?" --------

  static final _ownWords = RegExp(r"\b(?:my|mine|i have|i own|i ve got|i got)\b");

  /// A question about blueprints, or naming one ("tell me about the
  /// Killshot Rifle", when the blueprint is all we have of it): where each
  /// can drop and what crafting it takes. Named nothing: how many there
  /// are, and an invite to name one. Null for any other question.
  _Body? _blueprintAnswer(LoreContext ctx) {
    final asked = ctx.frame.askedAbout.contains(LoreAttribute.blueprint);
    if (!asked && !ctx.candidates.any((c) => c.ref.kind == EntityKind.blueprint)) return null;
    final used = <String>[];
    if (ctx.candidates.isEmpty) {
      final o = ctx.blueprintOverview;
      if (o == null) return null;
      // The pilot's own blueprints are their profile's answer; this one
      // comes when they haven't told A.V.A about any yet.
      final own = _ownWords.hasMatch(normalizeName(ctx.frame.rawText));
      used.addAll(['${o.total}', '${o.defaultCount}']);
      return (
        text: "${own ? "I don't know which blueprints you own yet. Tell me as you get "
                'them, like "I got the Killshot Rifle blueprint". ' : ''}"
            'There are ${formatMeasureNumber(o.total.toDouble())} blueprints, '
            '${o.defaultCount} of them available from the start. '
            "Name one and I'll tell you where it drops and what it takes to craft.",
        hedged: own,
        used: used,
      );
    }
    if (ctx.blueprints.isEmpty) {
      return (
        text: "I don't have a blueprint for ${_objectName(ctx.candidates.first)}.",
        hedged: true,
        used: used,
      );
    }
    final shown = ctx.blueprints.take(kMaxBlueprintsNamed).toList();
    final names = shown.map((b) => b.name).toList();
    final sentences = [
      for (final b in shown)
        _blueprintSentence(b,
            qualify: names.where((n) => n == b.name).length > 1, used: used),
      if (ctx.blueprints.length > shown.length)
        '${ctx.blueprints.length - shown.length} more blueprints make '
            '${ctx.candidates.length > 1 ? 'these' : 'it'} too.',
    ];
    return (text: sentences.join(' '), hedged: false, used: used);
  }

  /// "The Killshot Rifle blueprint can drop from 3 missions: A Challenging
  /// Contract (Vaughn, illegal), …. Crafting takes 2 minutes 30 seconds and
  /// needs 0.36 SCU of Iron and 7 Hadanite." [qualify] adds what it makes
  /// when two blueprints share a name.
  String _blueprintSentence(BlueprintInfo b,
      {required bool qualify, required List<String> used}) {
    final what = [b.outputType, if (b.grade != null) 'grade ${b.grade}'].join(', ');
    final head = 'The ${b.name}${qualify ? ' ($what)' : ''} blueprint';
    used.add(b.name);
    final String where;
    if (b.defaultAvailable) {
      where = '$head is available from the start.';
    } else if (b.drops.isEmpty) {
      where = "$head isn't known to drop from any mission.";
    } else {
      where = '$head can drop from ${_missions(b.drops, used)}.';
    }
    final craft = _crafting(b, used);
    return craft == null ? where : '$where $craft';
  }

  /// The missions a blueprint drops from, best chance first, one entry per
  /// distinct mission: "A Challenging Contract (Vaughn, illegal)", with the
  /// reward pool's chance when it isn't certain.
  String _missions(List<BlueprintDrop> drops, List<String> used) {
    final best = <String, BlueprintDrop>{};
    for (final d in drops) {
      final key = '${d.missionTitle}|${d.giver}|${d.illegal}';
      final seen = best[key];
      if (seen == null || d.dropChance > seen.dropChance) best[key] = d;
    }
    final ordered = best.values.toList()
      ..sort((a, b) {
        final byChance = b.dropChance.compareTo(a.dropChance);
        return byChance != 0 ? byChance : a.missionTitle.compareTo(b.missionTitle);
      });
    String label(BlueprintDrop d) {
      final pct = (d.dropChance * 100).round();
      final notes = [
        ?d.giver,
        if (d.illegal) 'illegal',
        if (d.dropChance < 1) pct < 1 ? 'under 1% chance' : '$pct% chance',
      ];
      used.add(d.missionTitle);
      return notes.isEmpty ? d.missionTitle : '${d.missionTitle} (${notes.join(', ')})';
    }

    final shown = [for (final d in ordered.take(kMaxMissionsNamed)) label(d)];
    return ordered.length == 1
        ? shown.single
        : '${ordered.length} missions: ${_withMore(shown, ordered.length)}';
  }

  /// "Crafting takes 9 minutes and needs 0.36 SCU of Agricium and 7
  /// Hadanite", or null when the blueprint lists neither.
  String? _crafting(BlueprintInfo b, List<String> used) {
    final time = b.craftSeconds == null ? null : _duration(b.craftSeconds!);
    final needs = [
      for (final i in b.ingredients)
        i.quantityScu != null
            ? '${formatMeasureNumber((i.quantityScu! * 1000).round() / 1000)} SCU of ${i.name}'
            : '${i.quantity} ${i.name}',
    ];
    used.addAll(needs);
    if (time == null && needs.isEmpty) return null;
    if (needs.isEmpty) return 'Crafting takes $time.';
    return 'Crafting ${time == null ? '' : 'takes $time and '}needs ${naturalJoin(needs)}.';
  }

  /// "45 seconds", "9 minutes", "2 minutes 30 seconds", "1 hour 5 minutes".
  static String _duration(int seconds) {
    String unit(int n, String one) => '$n $one${n == 1 ? '' : 's'}';
    final h = seconds ~/ 3600, m = seconds % 3600 ~/ 60, s = seconds % 60;
    return [
      if (h > 0) unit(h, 'hour'),
      if (m > 0) unit(m, 'minute'),
      if (s > 0 || seconds == 0) unit(s, 'second'),
    ].join(' ');
  }

  /// Closes a gap in prices or places when that half of the game data isn't
  /// installed: "I don't have shop data for the Arrow yet: …".
  static String _yet(LoreContext ctx) =>
      ctx.onlineData ? '' : ' yet: prices and mining spots aren\'t installed';

  // ---- ranked: "fastest light fighter", "best place to mine iron" --------

  /// The ranked list the repository already ordered, top [kMaxRanked],
  /// under a heading built from the pilot's own superlative ("Fastest light
  /// fighters: …"). Null when a place ranking has nothing to rank (an item
  /// has no mine sites) — the plain answer covers it.
  _Body? _ranked(LoreContext ctx, Ranking r) {
    final used = <String>[];
    final subject = ctx.candidates.firstOrNull;
    switch (r.byPlace ? r.attribute : null) {
      case LoreAttribute.location:
        if (subject == null || ctx.mineSites.isEmpty) return null;
        if (r.level == PlaceLevel.system) return _systemsToMine(ctx.mineSites, subject, r, used);
        final shown = [for (final m in ctx.mineSites.take(kMaxRanked)) _minePlace(m, used)];
        final heading = r.order == RankOrder.highest ? 'Best places' : 'Lowest-yield places';
        return (
          text: '$heading to mine ${subject.ref.name}: ${naturalJoin(shown)}.',
          hedged: false,
          used: used,
        );
      case LoreAttribute.price:
        if (subject == null) return null;
        final side = r.side!;
        if (ctx.listings.isEmpty) {
          return (
            text: "I don't have ${side.name} prices for ${_objectName(subject)}${_yet(ctx)}.",
            hedged: true,
            used: used,
          );
        }
        final bySystem = r.level == PlaceLevel.system;
        final shown = bySystem
            ? [
                // Listings come best price first, one per place: a system's
                // first is its best.
                for (final (system, best) in _firstPerSystem(ctx.listings, (l) => l.path).take(kMaxRanked))
                  _used(used,
                      '$system (${_aUec(best.priceOn(side)!)} at ${best.path.place?.name ?? best.shopName})'),
              ]
            : [
                for (final l in ctx.listings.take(kMaxRanked))
                  '${_shopPlace(l, used)} (${_aUec(l.priceOn(side)!)})',
              ];
        final places = bySystem ? 'systems' : 'places';
        final heading = switch ((side, r.order)) {
          (PriceSide.buy, RankOrder.lowest) => 'Cheapest $places to buy',
          (PriceSide.buy, RankOrder.highest) => 'Priciest $places to buy',
          (PriceSide.sell, RankOrder.highest) => 'Best $places to sell',
          (PriceSide.sell, RankOrder.lowest) => 'Worst $places to sell',
          (PriceSide.rent, RankOrder.lowest) => 'Cheapest $places to rent',
          (PriceSide.rent, RankOrder.highest) => 'Priciest $places to rent',
        };
        return (text: '$heading ${subject.ref.name}: ${naturalJoin(shown)}.', hedged: false, used: used);
      default:
        // A ranking of things has its stat: named, or filled in by the
        // repository.
        final attribute = r.attribute!;
        final label = attribute == LoreAttribute.price ? '${r.side!.name} price' : attribute.label;
        final note =
            ctx.unmatched.isEmpty ? '' : 'I don\'t know "${ctx.unmatched.join(' ')}". ';
        final scope = ctx.rankScope;
        if (ctx.candidates.isEmpty) {
          return (
            text: "${note}I don't have $label data${scope == null ? '' : ' for $scope'}.",
            hedged: true,
            used: used,
          );
        }
        final shown = [
          for (final c in ctx.candidates)
            c.rankValue == null ? c.ref.name : '${c.ref.name} (${c.rankValue})',
        ];
        used.addAll(ctx.candidates.map((c) => c.rankValue).whereType<String>());
        final word = switch (r.word) {
          'best' || 'strongest' || 'most powerful' => 'highest',
          'worst' || 'weakest' => 'lowest',
          final w => w,
        };
        final heading = r.assumed
            // The stat wasn't said, so it's named: "Biggest ships by length".
            ? '${_capitalize(r.word)} ${scope ?? 'matches'} by $label'
            : r.implied
                ? '${_capitalize(r.word)} ${scope ?? 'matches'}'
                : '${_capitalize(scope ?? 'top matches')} with the $word $label';
        return (text: '$note$heading: ${naturalJoin(shown)}.', hedged: note.isNotEmpty, used: used);
    }
  }

  /// "Best systems to mine Aluminum: Stanton (up to ~44% at Hurston, 11
  /// sites), Nyx (~21% at Keeger Belt) and Pyro (~15% at Terminus Belt)." —
  /// each system by its best site (the sites come in ranking order, so a
  /// system's first is its best), ties broken by how many sites it has.
  _Body _systemsToMine(List<MineSite> sites, LoreCandidate subject, Ranking r, List<String> used) {
    final lowest = r.order == RankOrder.lowest;
    final count = <String, int>{};
    for (final m in sites) {
      if (m.path.system case final s?) count[s.name] = (count[s.name] ?? 0) + 1;
    }
    final systems = _firstPerSystem(sites, (m) => m.path).toList();
    final yieldOrder = [for (final (_, m) in systems) m.relativeYield ?? -1];
    final order = [for (var i = 0; i < systems.length; i++) i]..sort((a, b) {
        final byYield = lowest
            ? yieldOrder[a].compareTo(yieldOrder[b])
            : yieldOrder[b].compareTo(yieldOrder[a]);
        return byYield != 0 ? byYield : count[systems[b].$1]!.compareTo(count[systems[a].$1]!);
      });
    String describe((String, MineSite) entry) {
      final (system, top) = entry;
      final n = count[system]!;
      final where = top.path.place?.name ?? top.note;
      final pct = top.relativeYield;
      final value = pct == null
          ? 'at $where'
          : '${n > 1 ? (lowest ? 'down to ' : 'up to ') : ''}~${pct.toStringAsFixed(0)}% at $where';
      return n > 1 ? '$system ($value, $n sites)' : '$system ($value)';
    }

    final shown = [for (final i in order.take(kMaxRanked)) _used(used, describe(systems[i]))];
    final heading = lowest ? 'Lowest-yield systems' : 'Best systems';
    return (text: '$heading to mine ${subject.ref.name}: ${naturalJoin(shown)}.', hedged: false, used: used);
  }

  /// The first of [items] in each star system, in order, with the system's
  /// name; items with no known system are left out.
  Iterable<(String, T)> _firstPerSystem<T>(List<T> items, PlacePath Function(T) pathOf) sync* {
    final seen = <String>{};
    for (final item in items) {
      final system = pathOf(item).system;
      if (system != null && seen.add(system.id)) yield (system.name, item);
    }
  }

  String _used(List<String> used, String fact) {
    used.add(fact);
    return fact;
  }

  /// "Bloom in Pyro (~35%)" — the site, its system, and its yield share.
  String _minePlace(MineSite m, List<String> used) {
    final chain = m.path.names;
    final place = chain.isEmpty
        ? m.note
        : chain.length > 1
            ? '${chain.first} in ${chain.last}'
            : chain.first;
    used.add(place);
    return _withYield(place, m);
  }

  String _withYield(String place, MineSite m) {
    final pct = m.relativeYield;
    return pct == null ? place : '$place (~${pct.toStringAsFixed(0)}%)';
  }

  /// A place named relative to the pilot: itself when it's where they are,
  /// "Magda near Hurston" / "HUR-L2 Faithful Dream Station near Hurston" in
  /// the same system (its planet or moon, not the L-point in between),
  /// "Adir in Pyro" beyond it. Null for a place with no path.
  String? _placeFrom(PlacePath path, Nearness tier) {
    final nodes = path.nodes;
    if (nodes.isEmpty) return null;
    if (tier == Nearness.elsewhere) {
      return nodes.length > 1 ? '${nodes.first.name} in ${nodes.last.name}' : nodes.first.name;
    }
    if (tier == Nearness.here) return nodes.first.name;
    final body = nodes.skip(1).where((n) => n.kind == 'planet' || n.kind == 'moon').firstOrNull ??
        (nodes.length > 2 ? nodes[1] : null);
    return body == null ? nodes.first.name : '${nodes.first.name} near ${body.name}';
  }

  String _siteFrom(MineSite m, Nearness tier, List<String> used) {
    final place = _placeFrom(m.path, tier) ?? m.note;
    used.add(place);
    return _withYield(place, m);
  }

  /// [items] (already in their own best-first order) closest to [origin]
  /// first, [_kMaxNearest] of them, as sentences: "Closest to Lorville: A
  /// and B. Elsewhere in Stanton: C." — or "Nothing near Lorville. In
  /// Stanton: …". Beyond the pilot's system there's no distance to go on, so
  /// nothing there is ever "closest"; the other systems get a sentence each
  /// ("In Pyro: A and B. In Stanton: C.") and each is named before any gets
  /// a second place, so a tie can't hide a whole system (found live:
  /// tungsten from Nyx listed three Pyro sites at ~29% and left out
  /// Stanton's, also ~29%). They fill whatever the pilot's own system
  /// leaves (found live: aluminium from Pyro IV named only Terminus Belt,
  /// ~15%, not Hurston, ~44%). [lead] words the first sentence's opening
  /// ("Closest to Lorville" + ", you can buy it at " for terminals, + ": "
  /// for mine sites).
  List<String> _nearestFirst<T>(
    List<T> items,
    PlacePath origin,
    PlacePath Function(T) pathOf,
    String Function(T item, Nearness tier) label, {
    required String Function(String opening) lead,
  }) {
    final ranked = [
      for (final item in byNearness(items, origin, pathOf)) (item: item, tier: nearness(origin, pathOf(item))),
    ];
    final here = origin.place!.name;
    final system = origin.system!.name;
    String join(Iterable<({T item, Nearness tier})> rs) =>
        naturalJoin([for (final r in rs) label(r.item, r.tier)]);
    // Only places whose system is known: a terminal with no location has
    // no system to be named under.
    final others = [
      for (final r in ranked)
        if (r.tier == Nearness.elsewhere && pathOf(r.item).system != null) r.item,
    ];
    List<String> otherSystems(int slots, {bool leads = false}) =>
        _perSystem(others, slots, pathOf, (item) => label(item, Nearness.sameSystem),
            lead: leads ? lead : null);
    List<String> noneInSystem() {
      final elsewhere = otherSystems(_kMaxNearest, leads: true);
      return elsewhere.isEmpty
          ? ['None in $system. ${lead('Elsewhere')}${join(ranked.take(_kMaxNearest))}.']
          : ['None in $system.', ...elsewhere];
    }

    // The pilot named only the system: nothing in it is nearer than the
    // rest, so it's "In Stanton: …", never "Nothing near Stanton. In
    // Stanton: …" (found live).
    if (origin.place!.id == origin.system!.id) {
      final inSystem = ranked.where((r) => r.tier == Nearness.sameSystem).take(_kMaxNearest).toList();
      if (inSystem.isEmpty) return noneInSystem();
      return ['${lead('In $system')}${join(inSystem)}.', ...otherSystems(_kMaxNearest - inSystem.length)];
    }
    final close = ranked.where((r) => r.tier.index <= Nearness.nearby.index).take(_kMaxNearest).toList();
    final inSystem =
        ranked.where((r) => r.tier == Nearness.sameSystem).take(_kMaxNearest - close.length).toList();
    final slots = _kMaxNearest - close.length - inSystem.length;
    if (close.isNotEmpty) {
      return [
        '${lead('Closest to $here')}${join(close)}.',
        if (inSystem.isNotEmpty) 'Elsewhere in $system: ${join(inSystem)}.',
        ...otherSystems(slots),
      ];
    }
    if (inSystem.isNotEmpty) {
      return ['Nothing near $here. ${lead('In $system')}${join(inSystem)}.', ...otherSystems(slots)];
    }
    return noneInSystem();
  }

  /// [items] (best first, every one with a known system), [slots] of them
  /// as one sentence per system: "In Pyro: A and B. In Stanton: C." Each
  /// system's best is picked before any system's second, so no system that
  /// has one is left out while slots last; systems come in the order of
  /// their best. [lead], when given, words the first sentence's opening.
  List<String> _perSystem<T>(
    List<T> items,
    int slots,
    PlacePath Function(T) pathOf,
    String Function(T item) label, {
    String Function(String opening)? lead,
  }) {
    if (slots <= 0 || items.isEmpty) return const [];
    final bySystem = <String, List<T>>{};
    final names = <String, String>{};
    for (final item in _oneEachFirst(items, slots, (i) => pathOf(i).system!.id)) {
      final s = pathOf(item).system!;
      names[s.id] = s.name;
      (bySystem[s.id] ??= []).add(item);
    }
    final sentences = <String>[];
    for (final MapEntry(key: id, value: shown) in bySystem.entries) {
      final opening = 'In ${names[id]}';
      final head = sentences.isEmpty && lead != null ? lead(opening) : '$opening: ';
      sentences.add('$head${naturalJoin([for (final i in shown) label(i)])}.');
    }
    return sentences;
  }

  /// [items] (best first) cut to [slots]: the best of each system first,
  /// then the next best of any, kept in their original order. Systems
  /// appear in the order of their best.
  List<T> _oneEachFirst<T>(List<T> items, int slots, String Function(T) systemOf) {
    final seen = <String>{};
    final picked = <int>{
      for (var i = 0; i < items.length; i++)
        if (seen.add(systemOf(items[i]))) i,
    }.take(slots).toSet();
    for (var i = 0; i < items.length && picked.length < slots; i++) {
      picked.add(i);
    }
    return [for (final i in picked.toList()..sort()) items[i]];
  }

  /// "Stanton Gateway in Nyx" — where the terminal is, which reads better
  /// than its raw terminal name ("Admin - Stanton Gateway (Nyx)"); the name
  /// only when the terminal has no location.
  String _shopPlace(ShopListing l, List<String> used) {
    final chain = l.path.names;
    final place = chain.isEmpty
        ? l.shopName
        : chain.length > 1
            ? '${chain.first} in ${chain.last}'
            : chain.first;
    used.add(place);
    return place;
  }

  // ---- focused: one candidate, asked about specific attributes ----------

  _Body _focusedOne(LoreContext ctx, LoreCandidate c, Set<LoreAttribute> asked) {
    final used = <String>[c.ref.name];
    final predicates = <String>[];
    final answered = <LoreAttribute>{};
    final missing = <LoreAttribute>[];
    for (final attr in LoreAttribute.values) {
      if (!asked.contains(attr) || !attr.isFact) continue;
      final value = attr.valueIn(c.facts);
      if (value == null) {
        missing.add(attr);
      } else {
        predicates.add(_predicate(attr, value));
        answered.add(attr);
        used.add(value);
      }
    }

    final sentences = <String>[
      if (predicates.isNotEmpty) '${_subject(c)} ${naturalJoin(predicates)}.',
    ];
    final missingLabels = [
      for (final a in _reportable(missing, answered, c)) a.label,
    ];

    // A price question ("where can I buy X") leads with the terminals; where
    // else it turns up (mine sites, stock on ships) follows.
    if (asked.contains(LoreAttribute.price)) {
      final lines = _priceLines(ctx, used);
      if (lines.isNotEmpty) {
        sentences.addAll(lines);
      } else {
        missingLabels.add('shop');
      }
    }
    if (asked.contains(LoreAttribute.location)) {
      final line = _whereLine(ctx, c, used,
          includeShops: !asked.contains(LoreAttribute.price));
      if (line != null) {
        sentences.add(line);
      } else if (!asked.contains(LoreAttribute.price)) {
        missingLabels.add('location');
      }
    }

    final hedged = sentences.isEmpty;
    if (missingLabels.isNotEmpty) {
      final online = missingLabels.any(const {'shop', 'price', 'location'}.contains);
      final gap = "I don't have ${naturalJoin(missingLabels)} data for ${_objectName(c)}"
          "${online ? _yet(ctx) : ''}.";
      hedged ? sentences.insert(0, gap) : sentences.add(gap);
    }
    // Answered: the asked fact only, the full name already says which one.
    // Nothing answered: "what it is" is all there is to say.
    if (hedged) {
      final identity = _identity(c, asked);
      if (identity != null) sentences.add(identity);
    }
    return (text: sentences.join(' '), hedged: hedged, used: used);
  }

  /// "Iron can be mined at Bloom in Pyro (~35%), …, plus 22 more." — richest
  /// sites first (the repository sorts them). Items: shops, then ships
  /// carrying it as stock.
  String? _whereLine(LoreContext ctx, LoreCandidate c, List<String> used,
      {required bool includeShops}) {
    if (ctx.mineSites.isNotEmpty) {
      if (ctx.frame.onlyIn case final place?) return _onlyInLine(ctx.mineSites, place, c, used);
      if (ctx.origin case final origin? when !origin.isEmpty) {
        return _nearestSites(ctx.mineSites, origin, used);
      }
      if (ctx.mineSites.length > _kMaxPlaces) return _siteOverview(ctx.mineSites, c, used);
      final shown = [for (final m in ctx.mineSites.take(_kMaxPlaces)) _minePlace(m, used)];
      return '${c.ref.name} can be ${_methodVerb(ctx.mineSites)} at '
          '${_withMore(shown, ctx.mineSites.length)}.';
    }
    final parts = <String>[
      if (includeShops) ..._priceLines(ctx, used),
      if (ctx.stockOnShips.isNotEmpty)
        'It comes standard on '
            '${_withMore(ctx.stockOnShips.take(_kMaxPlaces).toList(), ctx.stockOnShips.length)}.',
    ];
    return parts.isEmpty ? null : parts.join(' ');
  }

  /// "Can I only mine it in Pyro?": yes when every site is inside [place];
  /// otherwise "No, … also …" with the sites outside it (each system named
  /// before a second place from any), then the ones inside. Found live:
  /// "This means I can only mine it in pyro?" answered "I don't have
  /// location data for Pyro".
  String _onlyInLine(List<MineSite> sites, EntityRef place, LoreCandidate c, List<String> used) {
    final verb = _methodVerb(sites);
    final within = [for (final m in sites) if (m.path.ids.contains(place.id)) m];
    final outside = [for (final m in sites) if (!m.path.ids.contains(place.id)) m];
    final shownWithin = [
      for (final m in within.take(_kMaxNearest)) _siteFrom(m, Nearness.sameSystem, used),
    ];
    if (outside.isEmpty) {
      return 'Yes, ${c.ref.name} is only $verb in ${place.name}: '
          '${_withMore(shownWithin, within.length)}.';
    }
    final shownOutside = [
      for (final m in _oneEachFirst(outside, _kMaxNearest, (m) => m.path.system?.id ?? ''))
        _siteFrom(m, Nearness.elsewhere, used),
    ];
    final also = _withMore(shownOutside, outside.length);
    if (within.isEmpty) return "No, ${c.ref.name} isn't $verb in ${place.name}. It's $verb at $also.";
    return 'No, ${c.ref.name} is also $verb at $also. '
        'In ${place.name}: ${_withMore(shownWithin, within.length)}.';
  }

  /// "Closest to Lorville: Magda near Hurston (~35%). Elsewhere in Stanton:
  /// Lyria near ArcCorp (~35%) and Calliope near MicroTech (~33%)." —
  /// [_kMaxNearest] places, closest tier first, richest first within one.
  /// Beyond the pilot's system there's no distance to go on, so those are
  /// only "elsewhere".
  String _nearestSites(List<MineSite> sites, PlacePath origin, List<String> used) =>
      _nearestFirst(sites, origin, (m) => m.path, (m, tier) => _siteFrom(m, tier, used),
          lead: (opening) => '$opening: ').join(' ');

  /// "Iron is mined by ship in Pyro, Stanton and Nyx, on moons and planets,
  /// in asteroid fields and at Lagrange points. Richest: Adir in Pyro
  /// (~44%)." — what a long site list has in common, instead of its first
  /// five names. Systems by site count, then name.
  String _siteOverview(List<MineSite> sites, LoreCandidate c, List<String> used) {
    final bySystem = <String, int>{};
    for (final m in sites) {
      final system = m.path.system?.name;
      if (system != null) bySystem[system] = (bySystem[system] ?? 0) + 1;
    }
    final systems = bySystem.keys.toList()
      ..sort((a, b) {
        final byCount = bySystem[b]!.compareTo(bySystem[a]!);
        return byCount != 0 ? byCount : a.compareTo(b);
      });
    used.addAll(systems);

    final kinds = {for (final m in sites) m.path.place?.kind ?? ''};
    final bodies = [
      if (kinds.contains('moon')) 'moons',
      if (kinds.contains('planet')) 'planets',
    ];
    final types = [
      if (bodies.isNotEmpty) 'on ${naturalJoin(bodies)}',
      for (final (group, phrase) in _siteKindGroups)
        if (kinds.any(group.contains)) phrase,
    ];
    final where = [
      if (systems.isNotEmpty) 'in ${naturalJoin(systems)}',
      if (types.isNotEmpty) naturalJoin(types),
    ].join(', ');

    final richest = sites.where((m) => m.relativeYield != null).fold<MineSite?>(
        null, (best, m) => best == null || m.relativeYield! > best.relativeYield! ? m : best);
    final lead = '${_subject(c)} is ${_methodVerb(sites)}${where.isEmpty ? '' : ' $where'}.';
    return richest == null ? lead : '$lead Richest: ${_minePlace(richest, used)}.';
  }

  /// "mined by ship", "mined by ship or hand", "harvested", "found" — from
  /// the sites' own methods.
  String _methodVerb(List<MineSite> sites) {
    final methods = {for (final m in sites) ...m.methods};
    const labels = {SiteMethod.ship: 'ship', SiteMethod.roc: 'ROC', SiteMethod.hand: 'hand'};
    final mining = [
      for (final m in SiteMethod.values)
        if (methods.contains(m) && labels[m] != null) labels[m]!,
    ];
    final parts = [
      if (mining.isNotEmpty) 'mined by ${_orJoin(mining)}',
      if (methods.contains(SiteMethod.harvest)) 'harvested',
      if (methods.contains(SiteMethod.remains)) 'found',
    ];
    // No method on record (a hand-built context): sites are mine sites.
    return parts.isEmpty ? 'mined' : _orJoin(parts);
  }

  String _orJoin(List<String> parts) => parts.length <= 1
      ? parts.join()
      : '${parts.sublist(0, parts.length - 1).join(', ')} or ${parts.last}';

  /// Of [missing], only what's worth admitting: an alternative that was
  /// answered ("radar" -> the rock's scanner signal) isn't missing, and a
  /// wholly missing alternative group is named once, by the member that fits
  /// the entity (a ship's radar signature, a rock's scanner signal).
  List<LoreAttribute> _reportable(
      List<LoreAttribute> missing, Set<LoreAttribute> answered, LoreCandidate c) {
    final missile = c.facts['type'] == 'Missile';
    final out = <LoreAttribute>[];
    for (final a in missing) {
      final group = kAlternativeAttributes.where((g) => g.contains(a)).firstOrNull;
      if (group == null) {
        out.add(a);
        continue;
      }
      if (group.any(answered.contains)) continue;
      final preferred = {
        c.ref.kind == EntityKind.commodity ? LoreAttribute.scannerSignal : LoreAttribute.radarSignature,
        missile ? LoreAttribute.missileDamage : LoreAttribute.dps,
        missile ? LoreAttribute.missileSpeed : LoreAttribute.speed,
      };
      final pick = group.where(preferred.contains).firstOrNull ?? group.first;
      if (!out.contains(pick)) out.add(pick);
    }
    return out;
  }

  // ---- comparison: named things side by side --------------------------------

  /// What a general comparison sets side by side, per kind, in this order.
  static const _comparedStats = {
    EntityKind.ship: [
      LoreAttribute.speed, LoreAttribute.dps, LoreAttribute.shield, LoreAttribute.hull, LoreAttribute.cargo,
    ],
    EntityKind.item: [
      LoreAttribute.dps, LoreAttribute.shield, LoreAttribute.powerOutput, LoreAttribute.coolingRate,
      LoreAttribute.quantumSpeed, LoreAttribute.range, LoreAttribute.mass,
    ],
    EntityKind.commodity: [LoreAttribute.instability, LoreAttribute.resistance],
  };

  /// The rows a comparison table shows, per kind, and whether more is
  /// better on each (the best column is lit only then).
  static const _tableRows = {
    EntityKind.ship: [
      (LoreAttribute.role, false), (LoreAttribute.manufacturer, false), (LoreAttribute.speed, true),
      (LoreAttribute.boostSpeed, true), (LoreAttribute.dps, true), (LoreAttribute.shield, true),
      (LoreAttribute.hull, true), (LoreAttribute.armor, true), (LoreAttribute.cargo, true),
      (LoreAttribute.crew, false), (LoreAttribute.quantumRange, true), (LoreAttribute.mass, false),
      (LoreAttribute.length, false),
    ],
    EntityKind.item: [
      (LoreAttribute.role, false), (LoreAttribute.manufacturer, false), (LoreAttribute.size, false),
      (LoreAttribute.grade, false), (LoreAttribute.dps, true), (LoreAttribute.alphaDamage, true),
      (LoreAttribute.rateOfFire, true), (LoreAttribute.range, true), (LoreAttribute.shield, true),
      (LoreAttribute.shieldRegen, true), (LoreAttribute.powerOutput, true), (LoreAttribute.coolingRate, true),
      (LoreAttribute.quantumSpeed, true), (LoreAttribute.mass, false),
    ],
    EntityKind.commodity: [
      (LoreAttribute.instability, false), (LoreAttribute.resistance, false), (LoreAttribute.rarity, false),
    ],
  };

  /// A general comparison ("compare the Gladius and the Hull C") as a
  /// table: every row of [_tableRows] at least one side has. Null for any
  /// other answer, and for a comparison on one stat (its sentence says it).
  LoreTable? _comparisonTable(LoreContext ctx) {
    final cs = ctx.candidates;
    if (ctx.frame.comparison?.attribute != null || ctx.frame.comparison == null || cs.length < 2) {
      return null;
    }
    final rows = <LoreTableRow>[];
    for (final (attr, moreIsBetter) in _tableRows[cs.first.ref.kind] ?? const <(LoreAttribute, bool)>[]) {
      final measured = attr.rankMeasure != null && attr != LoreAttribute.crew;
      final cells = [
        for (final c in cs) measured ? _comparedValue(attr, c) : null,
      ];
      final values = [
        for (final (i, c) in cs.indexed) measured ? cells[i]?.text : _tableText(attr, c),
      ];
      if (values.every((v) => v == null)) continue;
      int? best;
      if (moreIsBetter && cells.every((v) => v != null)) {
        final top = cells.map((v) => v!.number).reduce(max);
        final at = [for (final (i, v) in cells.indexed) if (v!.number == top) i];
        if (at.length == 1) best = at.single;
      }
      rows.add(LoreTableRow(label: _capitalize(attr.label), values: values, best: best));
    }
    return rows.length < 2 ? null : LoreTable(columns: [for (final c in cs) c.ref.name], rows: rows);
  }

  /// A table cell for a stat with no single measure: as the fact reads,
  /// a role or class in lower case ("light fighter").
  String? _tableText(LoreAttribute attr, LoreCandidate c) {
    final v = attr.valueIn(c.facts);
    if (v == null) return null;
    return attr == LoreAttribute.role ? v.toLowerCase() : v;
  }

  /// [c]'s value on [attr]'s sort measure, as a number and as the answer
  /// prints it ("1,236 m/s"); null when it has none.
  ({double number, String text})? _comparedValue(LoreAttribute attr, LoreCandidate c) {
    final measure = attr.rankMeasure;
    if (attr == LoreAttribute.rarity) {
      final text = attr.valueIn(c.facts);
      final rank = text == null ? -1 : kRarityOrder.indexOf(text.toLowerCase());
      return rank < 0 ? null : (number: rank.toDouble(), text: text!.toLowerCase());
    }
    if (measure == null) {
      final n = double.tryParse(attr.valueIn(c.facts) ?? '');
      return n == null ? null : (number: n, text: '${attr.label} ${attr.valueIn(c.facts)}');
    }
    final v = c.measures[measure];
    final n = v?.number;
    if (v == null || n == null) return null;
    return (number: n, text: attr.format({measure: v}) ?? '$v${measure.unit == null ? '' : ' ${measure.unit}'}');
  }

  /// "The Arrow is faster: 1,236 m/s, against 1,193 m/s for the Gladius."
  /// "Is the Arrow faster than the Gladius?" opens on "Yes," or "No,". With
  /// no attribute, the kind's key stats side by side: "Gladius vs Hull C:
  /// speed 1,193 vs 900 m/s, cargo …". A value one side lacks is said, never
  /// guessed past.
  _Body _compared(List<LoreCandidate> cs, Comparison comparison) {
    final used = <String>[];
    var attr = comparison.attribute;
    var comparative = comparison.word;
    // "Which is bigger" of two ships: their length, or their mass in game
    // data that has no lengths.
    if (attr == LoreAttribute.size && cs.first.ref.kind == EntityKind.ship) {
      final long = cs.any((c) => c.measures.containsKey(Measure.length));
      attr = long ? LoreAttribute.length : LoreAttribute.mass;
      if (!long) comparative = null;
    }
    if (attr == null) {
      final parts = <String>[];
      for (final a in _comparedStats[cs.first.ref.kind] ?? const <LoreAttribute>[]) {
        final values = [for (final c in cs) _comparedValue(a, c)];
        if (values.any((v) => v == null)) continue;
        final measure = a.rankMeasure;
        final unit = measure?.unit;
        final numbers = [
          for (final c in cs) unit == null ? values[cs.indexOf(c)]!.text : '${c.measures[measure]}',
        ];
        used.addAll(numbers);
        parts.add('${a.label} ${numbers.join(' vs ')}${unit == null ? '' : ' $unit'}');
      }
      final names = cs.map((c) => c.ref.name).join(' vs ');
      return parts.isEmpty
          ? (text: "I don't have stats to compare the ${naturalJoin(cs.map((c) => c.ref.name).toList())} on.", hedged: true, used: used)
          : (text: '$names: ${parts.take(4).join(', ')}.', hedged: false, used: used);
    }

    final rows = [for (final c in cs) (c: c, v: _comparedValue(attr, c))];
    final missing = [for (final r in rows) if (r.v == null) r.c];
    final known = [for (final r in rows) if (r.v != null) (c: r.c, v: r.v!)];
    if (known.length < 2) {
      final gap = "I don't have ${attr.label} data for ${naturalJoin(missing.map(_objectName).toList())}.";
      final one = known.isEmpty ? null : '${_subject(known.single.c)} ${_predicate(attr, known.single.v.text)}.';
      used.addAll(known.map((k) => k.v.text));
      return (text: [gap, ?one].join(' '), hedged: true, used: used);
    }
    final ordered = [...known]..sort((a, b) => comparison.order == RankOrder.highest
        ? b.v.number.compareTo(a.v.number)
        : a.v.number.compareTo(b.v.number));
    final best = ordered.first;
    final rest = ordered.skip(1).toList();
    used.addAll(ordered.map((k) => k.v.text));
    final String sentence;
    if (rest.every((r) => r.v.number == best.v.number)) {
      sentence = '${comparison.yesNo ? 'No, they' : 'They'} have the same ${attr.label}: ${best.v.text}.';
    } else {
      final against = naturalJoin([for (final r in rest) '${r.v.text} for ${_objectName(r.c)}']);
      final verb = comparative != null && !_superlativeWord(comparative)
          ? 'is $comparative'
          : 'has the ${comparison.order == RankOrder.highest ? 'higher' : 'lower'} ${attr.label}';
      final said = '$verb: ${best.v.text}, against $against.';
      sentence = comparison.yesNo
          ? '${best.c.ref == cs.first.ref ? 'Yes' : 'No'}, ${_objectName(best.c)} $said'
          : '${_subject(best.c)} $said';
    }
    final gap = missing.isEmpty
        ? null
        : "I don't have ${attr.label} data for ${naturalJoin(missing.map(_objectName).toList())}.";
    return (text: [sentence, ?gap].join(' '), hedged: false, used: used);
  }

  /// "fastest" names the winner of a ranking, not a comparative to say back.
  static bool _superlativeWord(String word) => word.endsWith('est') || word.startsWith('most ');

  // ---- comparison: a family, asked about specific attributes ------------

  /// "Laser repeater mass by size: size 1 is 120 kg, size 2 is 160 kg and
  /// size 3 is 200 kg (Klaus & Werner) or 150 kg (Aopoa)." Identical values
  /// collapse; a size whose makers disagree names them.
  _Body _comparison(LoreContext ctx, Set<LoreAttribute> asked) {
    final used = <String>[];
    final sentences = <String>[];
    final missing = <LoreAttribute>[];
    final answered = <LoreAttribute>{};
    final hit = ctx.frame.entityHits.firstOrNull;
    final family = hit != null && hit.family != null && hit.ref.id == hit.family
        ? hit.ref.name
        : null;
    var invite = false;

    for (final attr in LoreAttribute.values) {
      if (!asked.contains(attr) || !attr.isFact) continue;
      final rows = [
        for (final c in ctx.candidates)
          (
            name: c.ref.name,
            maker: c.facts['manufacturer'],
            size: c.facetValues[Facet.size],
            value: attr.valueIn(c.facts),
          ),
      ];
      final known = rows.where((r) => r.value != null).toList();
      if (known.isEmpty) {
        missing.add(attr);
        continue;
      }
      answered.add(attr);
      used.addAll(known.map((r) => r.value!));
      final label = family == null ? attr.label : '$family ${attr.label}';
      final values = known.map((r) => r.value).toSet();
      if (values.length == 1) {
        final who = known.length == ctx.candidates.length
            ? 'all of them'
            : naturalJoin(known.map((r) => r.name).toList());
        sentences.add('${_capitalize(label)} is ${values.single} for $who.');
        continue;
      }

      // Too many values to list (16 Hornets, 16 radar signatures): say the
      // spread, then invite the pilot to name one.
      if (values.length > kMaxComparisonGroups) {
        final groups = [
          for (final c in ctx.candidates)
            if (attr.valueIn(c.facts) != null) c.measures,
        ];
        final range = attr.formatRange(measureExtremes(groups, highest: false),
            measureExtremes(groups, highest: true));
        final variants = '${known.length} ${family == null ? '' : '$family '}variants';
        sentences.add(range == null
            ? '${_capitalize(label)} differs across ${known.length} variants.'
            : 'Across $variants, ${attr.label} runs $range.');
        invite = true;
        continue;
      }

      if (known.every((r) => r.size != null)) {
        final bySize = <String, List<_Row>>{};
        for (final r in known) {
          bySize.putIfAbsent(r.size!, () => []).add(r);
        }
        final sizes = bySize.keys.toList()
          ..sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));
        sentences.add(sizes.length == 1
            ? 'Size ${sizes.single} $label is ${_valuesOf(bySize[sizes.single]!)}.'
            : '${_capitalize(label)} by size: '
                '${naturalJoin([for (final s in sizes) 'size $s is ${_valuesOf(bySize[s]!)}'])}.');
      } else {
        sentences.add('${_capitalize(label)}: ${_valuesOf(known)}.');
      }
    }

    final hedged = sentences.isEmpty;
    final reportable = [
      for (final a in _reportable(missing, answered, ctx.candidates.first)) a.label,
    ];
    if (reportable.isNotEmpty) {
      sentences.add("I don't have ${naturalJoin(reportable)} data for any of them.");
    }
    if (invite) {
      sentences.add('Name one, like ${_objectName(_example(ctx.candidates))}, '
          'for its exact numbers.');
    }
    return (text: sentences.join(' '), hedged: hedged, used: used);
  }

  /// "200 kg" when [group] agrees; otherwise "200 kg (Klaus & Werner) or
  /// 150 kg (Aopoa)" — each value tagged by maker when the makers tell the
  /// values apart, else by item name.
  String _valuesOf(List<_Row> group) {
    final byValue = <String, List<_Row>>{};
    for (final r in group) {
      byValue.putIfAbsent(r.value!, () => []).add(r);
    }
    if (byValue.length == 1) return byValue.keys.single;
    final makerSets = [
      for (final rows in byValue.values) rows.map((r) => r.maker).toSet(),
    ];
    final makersDistinguish = group.every((r) => r.maker != null) &&
        makerSets.expand((s) => s).length == makerSets.expand((s) => s).toSet().length;
    return byValue.entries.map((e) {
      final who = makersDistinguish
          ? naturalJoin(e.value.map((r) => r.maker!).toSet().toList())
          : naturalJoin(e.value.map((r) => r.name).toList());
      return '${e.key} ($who)';
    }).join(' or ');
  }

  // ---- general: "tell me about X" ------------------------------------------

  /// Falls back to the top retrieved passage's own prose when there's no
  /// candidate — a broad question can resolve to [Answer] on passage matches
  /// alone ([LoreContext.isEmpty] counts [LoreContext.passages] too).
  /// "Where can I buy a size 3 laser repeater?" over several variants: each
  /// one a terminal sells, cheapest first, at its cheapest place, then how
  /// many no terminal sells. Null when the question isn't about where to get
  /// or what it costs, or no listing says which variant it sells.
  _Body? _variantsWhereToBuy(LoreContext ctx) {
    final asked = ctx.frame.askedAbout;
    if (ctx.candidates.length < 2 ||
        !(asked.contains(LoreAttribute.location) || asked.contains(LoreAttribute.price)) ||
        asked.any((a) => a.isFact)) {
      return null;
    }
    final side = ctx.frame.priceSide ?? PriceSide.buy;
    final order = ShopListing.byPrice(side, highestFirst: side == PriceSide.sell);
    final cheapest = <String, ShopListing>{};
    final placesOf = <String, Set<String>>{};
    for (final l in ctx.listings) {
      final id = l.itemId;
      final price = l.priceOn(side);
      if (id == null || price == null) continue;
      placesOf.putIfAbsent(id, () => {}).add(l.path.place?.id ?? l.shopName);
      final best = cheapest[id];
      if (best == null || order(l, best) < 0) cheapest[id] = l;
    }
    final sold = [
      for (final c in ctx.candidates)
        if (cheapest[c.ref.id] != null) c,
    ]..sort((a, b) {
        final la = cheapest[a.ref.id]!, lb = cheapest[b.ref.id]!;
        return la.priceOn(side) != lb.priceOn(side) ? order(la, lb) : a.ref.name.compareTo(b.ref.name);
      });
    if (sold.isEmpty) return null;

    final used = <String>[];
    final shown = [
      for (final c in sold.take(_kMaxPlaces))
        () {
          final l = cheapest[c.ref.id]!;
          final more = placesOf[c.ref.id]!.length - 1;
          used.addAll([c.ref.name, _aUec(l.priceOn(side)!)]);
          return '${c.ref.name} at ${_shopPlace(l, used)} (${_aUec(l.priceOn(side)!)}'
              '${more > 0 ? ', ${more == 1 ? '1 more place' : '$more more places'}' : ''})';
        }(),
    ];
    final verb = side.name;
    final unsold = ctx.candidates.length - sold.length;
    final lead = sold.length == ctx.candidates.length
        ? 'You can $verb ${ctx.candidates.length == 2 ? 'both' : 'all ${ctx.candidates.length}'}, '
            '${side == PriceSide.sell ? 'best price' : 'cheapest'} first: '
        : 'You can $verb ${sold.length} of the ${ctx.candidates.length}, '
            '${side == PriceSide.sell ? 'best price' : 'cheapest'} first: ';
    return (
      text: '$lead${_withMore(shown, sold.length)}.'
          '${unsold > 0 && sold.length < ctx.candidates.length ? ' No terminal I know of trades the other ${unsold == 1 ? 'one' : unsold}.' : ''}'
          ' Name one for every place.',
      hedged: false,
      used: used,
    );
  }

  _Body _general(LoreContext ctx) {
    if (_variantsWhereToBuy(ctx) case final body?) return body;
    // "Tell me about the Hornet": sixteen descriptions is not an answer —
    // name the variants and let the pilot pick one. A type family too
    // with more variants than an answer names ("where can I buy a sniper
    // rifle": 38 rifles, all size 3, once read out every one); a few are
    // each answered.
    final hit = ctx.frame.entityHits.firstOrNull;
    if (hit != null &&
        (isGroupId(hit.ref.id)
            ? ctx.candidates.length > 1
            : hit.ref.id == hit.family && ctx.candidates.length > _kMaxPlaces)) {
      // Plainest models first (shortest name), the order _example picks by.
      final names = [for (final c in ctx.candidates) c.ref.name]
        ..sort((a, b) => a.length != b.length ? a.length.compareTo(b.length) : a.compareTo(b));
      return (
        text: 'The ${hit.ref.name} comes in ${names.length} variants: '
            '${_withMore(names.take(_kMaxPlaces).toList(), names.length)}. Name one for details.',
        hedged: false,
        used: names,
      );
    }
    // Asked for stats, everything on file; else one short line each.
    final specs = ctx.frame.kind == QuestionKind.stats;
    final lines = [for (final c in ctx.candidates) specs ? _specsFor(c) : _lineFor(c)];
    if (lines.isEmpty && ctx.passages.isNotEmpty) {
      final passage = ctx.passages.first;
      // Zero candidates for an item/ship/commodity/location-kind passage means
      // entity resolution expected a named match and didn't get one — the
      // passage is only an embedding-similarity guess. Found live: a
      // nonexistent "Tarantula GT-220" silently answered as the real
      // "Tarantula GT-870". A `prose` (galactapedia) passage has no
      // structured table to have missed, so it's a genuine direct answer.
      final isSubstitution = passage.kind != 'prose';
      return (
        text: isSubstitution
            ? "I don't have an exact match for that. Closest thing on file: ${passage.body}"
            : plainProse(passage.body),
        hedged: isSubstitution,
        used: [passage.title],
      );
    }
    final used = [for (final c in ctx.candidates) ...c.facts.values];
    final body = [
      ...lines,
      if (!specs && ctx.candidates.length == 1) ..._shortWhere(ctx, ctx.candidates.single, used),
    ].join(' ');
    // No attribute was recognised, yet the question still had words this
    // description doesn't cover (an attribute the lexicon doesn't know yet)
    // — say so softly rather than pretend the description answers it.
    if (body.isNotEmpty && _unexplainedWords(ctx).isNotEmpty) {
      return (
        text: _nothingListed(ctx, body) ?? "Not sure I have exactly that. Here's what I know: $body",
        hedged: true,
        used: used,
      );
    }
    return (text: body, hedged: false, used: used);
  }

  /// Words of a question about what is at a place ("what do we have there?", "what does
  /// Delamar have?", "what's around here?"): with only these unexplained, the place's own
  /// line and its lists are the whole answer.
  static const _kContentsWords = {
    'have', 'has', 'had', 'there', 'here', 'listed', 'list', 'around', 'near', 'nearby',
    'offer', 'offers', 'available', 'exist', 'exists', 'located', 'inside', 'mean',
    'do', 'does', 'can', 'see', 'find', 'anything', 'something', 'got', 'we', 'us',
    'place', 'planet', 'system', 'moon', 'station', 'city',
  };

  /// A place the data lists nothing at, asked about with words its line doesn't
  /// cover ("what do we have there?"): the question was understood, there is just
  /// no more, so say that and what is missing, not "Not sure I have exactly that".
  /// Null for anything else: a place that lists things, or something that is no place.
  String? _nothingListed(LoreContext ctx, String body) {
    if (ctx.candidates.length != 1) return null;
    final place = ctx.candidates.single;
    if (place.ref.kind != EntityKind.location || place.facts['there'] != null) return null;
    // Only for a question about what is there: "who ordered Tiber II bombed?" is
    // about something else, and "that's all I have" would be untrue of it.
    if (!_unexplainedWords(ctx).every(_kContentsWords.contains)) return null;
    final missing = switch (place.facts['kind']) {
      'system' => 'planets, belts or shops',
      'planet' => 'cities, moons, ores or shops',
      'moon' => 'outposts, ores or shops',
      _ => 'ores or shops',
    };
    return "That's all I have on ${place.ref.name}: $body No $missing are listed.";
  }

  /// Content words from the question that neither named an entity nor
  /// matched a fact key/value on any candidate being described.
  List<String> _unexplainedWords(LoreContext ctx) {
    // Asking for the stats is what a description answers, not a word it missed.
    final explained = <String>{'stat', 'stats', 'spec', 'specs'};
    for (final hit in ctx.frame.entityHits) {
      explained.addAll(_tokens(hit.matchedText));
    }
    for (final c in ctx.candidates) {
      explained.addAll(_tokens(c.ref.name));
      for (final entry in c.facts.entries) {
        explained.addAll(_tokens(entry.key));
        explained.addAll(_tokens(entry.value));
      }
    }
    return [
      for (final d in ctx.frame.descriptors) if (!explained.contains(d)) d,
    ];
  }

  List<String> _tokens(String s) =>
      normalizeName(s).split(' ').where((t) => t.isNotEmpty).toList();

  // ---- shared phrasing -----------------------------------------------------

  /// Sentence-initial name: "The CF-337 Panther Repeater", but "Iron".
  String _subject(LoreCandidate c) => switch (c.ref.kind) {
        EntityKind.item || EntityKind.ship => 'The ${c.ref.name}',
        EntityKind.commodity || EntityKind.location => c.ref.name,
        EntityKind.blueprint => 'The ${c.ref.name} blueprint',
      };

  /// Mid-sentence name: "the CF-337 Panther Repeater", "Iron".
  String _objectName(LoreCandidate c) => switch (c.ref.kind) {
        EntityKind.item || EntityKind.ship => 'the ${c.ref.name}',
        EntityKind.commodity || EntityKind.location => c.ref.name,
        EntityKind.blueprint => 'the ${c.ref.name} blueprint',
      };

  /// One short "what is it" line after a hedged focused answer — skips what
  /// the answer itself already said (asked size / manufacturer).
  String? _identity(LoreCandidate c, Set<LoreAttribute> asked) {
    final f = c.facts;
    final maker = f['manufacturer'] != null && !asked.contains(LoreAttribute.manufacturer)
        ? ' from ${f['manufacturer']}'
        : '';
    switch (c.ref.kind) {
      case EntityKind.item:
        final cls = f['class'] ?? (f['type'] == null ? 'item' : itemTypeNoun(f['type']!));
        final size = f['size'] != null && !asked.contains(LoreAttribute.size)
            ? 'size ${f['size']} '
            : '';
        final phrase = '$size$cls';
        return "It's ${_article(phrase)} $phrase$maker.";
      case EntityKind.ship:
        final role = f['role'];
        if (role == null) return null;
        return "It's ${_article(role)} ${role.toLowerCase()}$maker.";
      case EntityKind.commodity:
        final kind = f['kind'];
        return kind == null ? null : "It's ${_article(kind)} $kind commodity.";
      case EntityKind.location:
        final kind = f['kind']?.replaceAll('_', ' ').replaceAll('landingzone', 'landing zone');
        return kind == null ? null : "It's ${_article(kind)} $kind.";
      case EntityKind.blueprint:
        final type = f['type'];
        return type == null ? null : "It's a blueprint for ${_article(type)} ${type.toLowerCase()}.";
    }
  }

  /// The member to name as an example of a group: the shortest name (the
  /// plainest model), ties alphabetical.
  LoreCandidate _example(List<LoreCandidate> candidates) => ([...candidates]
        ..sort((a, b) {
          final byLength = a.ref.name.length.compareTo(b.ref.name.length);
          return byLength != 0 ? byLength : a.ref.name.compareTo(b.ref.name);
        }))
      .first;

  String _withMore(List<String> shown, int total) => total > shown.length
      ? '${shown.join(', ')}, plus ${total - shown.length} more'
      : naturalJoin(shown);

  String _askBody(Facet facet, List<String> options) {
    final label = switch (facet) {
      Facet.size => 'size',
      Facet.grade => 'grade',
      Facet.variant => 'variant',
      Facet.ship => 'ship',
    };
    return 'Which $label: ${naturalJoin(options)}?';
  }

  String _specsFor(LoreCandidate c) => switch (c.ref.kind) {
        EntityKind.item => _itemSpecs(c),
        EntityKind.ship => _shipSpecs(c),
        EntityKind.commodity => _commoditySpecs(c),
        EntityKind.location || EntityKind.blueprint => _lineFor(c),
      };

  String _lineFor(LoreCandidate c) => switch (c.ref.kind) {
        EntityKind.item => _itemLine(c),
        EntityKind.ship => _shipLine(c),
        EntityKind.commodity => _commodityLine(c),
        EntityKind.location => _locationLine(c),
        EntityKind.blueprint => _blueprintLine(c),
      };

  /// A blueprint named alongside something else: what it makes. Its drops
  /// and ingredients are [_blueprintAnswer]'s.
  String _blueprintLine(LoreCandidate c) {
    final type = c.facts['type'];
    return type == null
        ? '${_subject(c)} is a crafting blueprint.'
        : '${_subject(c)} crafts ${_article(type)} ${type.toLowerCase()}.';
  }

  // ---- "tell me about it": one short line ---------------------------------
  //
  // What it is, who makes it, what it stands out for. Every other stat is a
  // follow-up away ("how much does it weigh?").

  String _itemLine(LoreCandidate c) {
    final f = c.facts;
    final type = f['class'] ?? (f['type'] == null ? 'item' : itemTypeNoun(f['type']!));
    final phrase = [
      if (f['size'] != null) 'size ${f['size']}',
      if (f['grade'] != null) 'grade ${f['grade']}',
      type,
    ].join(' ');
    final maker = f['manufacturer'] != null ? ' from ${f['manufacturer']}' : '';
    return _withStat('${c.ref.name} is ${_article(phrase)} $phrase$maker', _itemStat(f));
  }

  /// The one stat a part is picked for; each kind of part has its own.
  String? _itemStat(Map<String, String> f) {
    // "545.6 DPS (278.9 sustained)": the burst is enough here.
    if (f['dps']?.split(' (').first case final dps?) {
      return dps.endsWith('DPS') ? dps : '$dps DPS';
    }
    if (f['missile damage'] case final v?) return '$v damage';
    if (f['shield'] case final v?) return '$v of shields';
    if (f['power output'] case final v?) return 'power output $v';
    if (f['cooling rate'] case final v?) return 'cooling rate $v';
    if (f['quantum speed'] case final v?) return '$v quantum speed';
    if (f['damage reduction'] case final v?) return '$v damage reduction';
    return null;
  }

  String _withStat(String sentence, String? stat) =>
      stat == null ? '$sentence.' : '$sentence: $stat.';

  static final _haulingRole = RegExp('freight|cargo|haul|transport|mining|salvage');

  /// A role that already names a kind of craft ("light fighter"); the others
  /// ("heavy freight", "racing") read with "ship" after them.
  static final _roleIsNoun =
      RegExp(r'(fighter|bomber|frigate|destroyer|corvette|ship|tank|carrier|interceptor|pathfinder)$');

  String _shipLine(LoreCandidate c) {
    final f = c.facts;
    final role = f['role']?.toLowerCase();
    final noun = role == null || _roleIsNoun.hasMatch(role)
        ? role
        : '$role ${role.startsWith('anti-') ? 'vehicle' : 'ship'}';
    final roleText = noun != null ? '${_article(noun)} $noun' : 'a ship';
    final maker = f['manufacturer'] != null ? ' from ${f['manufacturer']}' : '';
    final cargo = f['cargo'] == null || f['cargo']!.startsWith('0 ') ? null : '${f['cargo']} of cargo';
    final dps = f['dps']?.split(' (').first;
    final guns = dps == null ? null : (dps.endsWith('DPS') ? dps : '$dps DPS');
    final speed = f['speed'] == null ? null : 'speed ${f['speed']}';
    final crew = f['crew'] == null ? null : 'a crew of ${f['crew']}';
    final stat = role != null && _haulingRole.hasMatch(role)
        ? cargo ?? crew
        : role != null && role.contains('racing')
            ? speed ?? crew
            : guns ?? cargo ?? crew;
    return _withStat('${c.ref.name} is $roleText$maker', stat);
  }

  String _commodityLine(LoreCandidate c) {
    final f = c.facts;
    final what = [?f['rarity']?.toLowerCase(), ?f['kind']].join(' ');
    return what.isEmpty
        ? '${c.ref.name} is a commodity.'
        : '${c.ref.name} is ${_article(what)} $what commodity.';
  }

  String _locationLine(LoreCandidate c) {
    final kind = c.facts['kind']?.replaceAll('_', ' ').replaceAll('landingzone', 'landing zone');
    final about = c.facts['about'] ??
        (kind != null ? '${c.ref.name} is ${_article(kind)} $kind.' : '${c.ref.name} is a place.');
    final there = c.facts['there'];
    return there == null ? about : '$about $there';
  }

  // ---- "what are its stats?": everything on file ---------------------------

  String _itemSpecs(LoreCandidate c) {
    final f = c.facts;
    final type = f['class'] ?? (f['type'] == null ? 'item' : itemTypeNoun(f['type']!));
    final specs = [
      if (f['size'] != null) 'size ${f['size']}',
      if (f['grade'] != null) 'grade ${f['grade']}',
    ];
    final spec = specs.isEmpty ? '' : ' (${specs.join(', ')})';
    final maker = f['manufacturer'] != null ? ' from ${f['manufacturer']}' : '';
    final sentence = StringBuffer('${c.ref.name} is ${_article(type)} $type$spec$maker.');
    // "545.6 DPS (278.9 sustained)" already says DPS; a bare burst doesn't.
    if (f['dps'] case final dps?) {
      sentence.write(dps.endsWith(')') ? ' It deals $dps.' : ' It deals $dps DPS.');
    }
    if (f['rate of fire'] != null) sentence.write(' Rate of fire: ${f['rate of fire']}.');
    if (f['range'] != null) sentence.write(' Range: ${f['range']}.');
    if (f['mass'] != null) sentence.write(' Mass: ${f['mass']}.');
    if (f['rarity'] != null) sentence.write(' Rarity: ${f['rarity']}.');
    // Each component kind's headline stat — an entity only has its own.
    if (f['alpha damage'] != null) sentence.write(' Alpha damage: ${f['alpha damage']}.');
    if (f['ammo'] != null) sentence.write(' Ammo: ${f['ammo']}.');
    if (f['shield'] != null) {
      final regen = f['shield regen'];
      sentence.write(' Shield: ${f['shield']}${regen == null ? '' : ', regenerating $regen'}.');
    }
    if (f['power output'] != null) sentence.write(' Power output: ${f['power output']}.');
    if (f['temperature'] != null) sentence.write(' Temperature range: ${f['temperature']}.');
    if (f['cooling rate'] != null) sentence.write(' Cooling rate: ${f['cooling rate']}.');
    if (f['quantum speed'] != null) {
      final spool = f['spool time'];
      sentence.write(' Quantum speed: ${f['quantum speed']}${spool == null ? '' : ', spooling in $spool'}.');
    }
    if (f['missile damage'] != null) sentence.write(' Damage: ${f['missile damage']}.');
    if (f['lock time'] != null) sentence.write(' Lock time: ${f['lock time']}.');
    if (f['tracking'] != null) sentence.write(' Tracks ${f['tracking']} signatures.');
    return sentence.toString();
  }

  String _shipSpecs(LoreCandidate c) {
    final f = c.facts;
    final role = f['role'];
    final roleText = role != null ? '${_article(role)} ${role.toLowerCase()}' : 'a ship';
    final maker = f['manufacturer'] != null ? ' from ${f['manufacturer']}' : '';
    final crewCargo = [
      if (f['crew'] != null) 'a crew of ${f['crew']}',
      if (f['cargo'] != null) '${f['cargo']} of cargo',
    ];
    final tail = crewCargo.isEmpty ? '' : ' with ${naturalJoin(crewCargo)}';
    final sentence = StringBuffer('${c.ref.name} is $roleText$maker$tail.');
    if (f['hardpoints'] != null) sentence.write(' Hardpoints: ${f['hardpoints']}.');
    if (f['loadout'] != null) sentence.write(' Loadout: ${f['loadout']}.');
    if (f['speed'] != null) sentence.write(' Speed: ${f['speed']}.');
    if (f['shield'] != null) sentence.write(' Shield: ${f['shield']}.');
    if (f['hull health'] != null) sentence.write(' Hull: ${f['hull health']}.');
    if (f['quantum speed'] != null) sentence.write(' Quantum speed: ${f['quantum speed']}.');
    if (f['radar signature'] != null) {
      sentence.write(' Radar signature: ${f['radar signature']}.');
    }
    if (f['radar cross-section'] != null) {
      sentence.write(' Radar cross-section: ${f['radar cross-section']}.');
    }
    if (f['mass'] != null) sentence.write(' Mass: ${f['mass']}.');
    return sentence.toString();
  }

  String _commoditySpecs(LoreCandidate c) {
    final f = c.facts;
    final kind = f['kind'];
    final sentence = StringBuffer(kind != null
        ? '${c.ref.name} is ${_article(kind)} $kind commodity.'
        : '${c.ref.name} is a commodity.');
    if (f['scanner signal'] != null) {
      sentence.write(' Scanner signal: ${f['scanner signal']}.');
    }
    if (f['mining instability'] != null) {
      sentence.write(' Instability: ${f['mining instability']}.');
    }
    if (f['mining resistance'] != null) {
      sentence.write(' Resistance: ${f['mining resistance']}.');
    }
    if (f['rarity'] != null) sentence.write(' Rarity: ${f['rarity']}.');
    return sentence.toString();
  }

  /// Where to get the one thing just described: the cheapest terminal, what
  /// a commodity fetches and where it is mined, or else how one comes by it.
  List<String> _shortWhere(LoreContext ctx, LoreCandidate c, List<String> used) {
    ShopListing? best(PriceSide side) => ([
          for (final l in ctx.listings)
            if (l.priceOn(side) != null) l,
        ]..sort(ShopListing.byPrice(side, highestFirst: side == PriceSide.sell)))
        .firstOrNull;
    String at(ShopListing l, PriceSide side) =>
        'at ${_shopPlace(l, used)} for ${_aUec(l.priceOn(side)!)}';

    final buy = best(PriceSide.buy);
    switch (c.ref.kind) {
      case EntityKind.item:
        if (buy != null) return ['Sold ${at(buy, PriceSide.buy)}.'];
        if (ctx.blueprints.isNotEmpty) return const ['You can craft it from a blueprint.'];
        return [
          if (ctx.stockOnShips.isNotEmpty) 'It comes standard on ${ctx.stockOnShips.first}.',
        ];
      case EntityKind.ship:
        if (buy != null) return ['Sold ${at(buy, PriceSide.buy)}.'];
        final rent = best(PriceSide.rent);
        return [if (rent != null) 'Rent it ${at(rent, PriceSide.rent)}.'];
      case EntityKind.commodity:
        final sell = best(PriceSide.sell);
        final site = ctx.mineSites.firstOrNull;
        final mine = site == null ? null : _siteFrom(site, Nearness.sameSystem, used);
        return [
          if (sell != null)
            'Sells for up to ${_aUec(sell.priceOn(PriceSide.sell)!)} at ${_shopPlace(sell, used)}.'
          else if (buy != null)
            'Sold ${at(buy, PriceSide.buy)}.',
          if (mine != null) 'Best found at $mine.',
        ];
      case EntityKind.location || EntityKind.blueprint:
        return const [];
    }
  }

  /// "You can buy it at Teasa Spaceport in Lorville (4,650,340 aUEC)." — one
  /// sentence per price side that has terminals, at most two, the asked side
  /// ([QuestionFrame.priceSide], else buy) first. Buying and renting list
  /// the cheapest place first, selling the best-paying; one entry per place,
  /// [_kMaxListed] shown. The old line quoted raw terminal names and read
  /// "You can buy it at … (sells 150,000 aUEC)" for a terminal that only
  /// buys from the pilot.
  List<String> _priceLines(LoreContext ctx, List<String> used) {
    final asked = ctx.frame.priceSide ?? PriceSide.buy;
    final origin = ctx.origin;
    final lines = <String>[];
    for (final side in [asked, ...PriceSide.values.where((s) => s != asked)]) {
      final priced = [
        for (final l in ctx.listings)
          if (l.priceOn(side) != null) l,
      ]..sort(ShopListing.byPrice(side, highestFirst: side == PriceSide.sell));
      final places = <String>{};
      final perPlace = [
        for (final l in priced)
          if (places.add(l.path.place?.id ?? l.shopName)) l,
      ];
      if (perPlace.isEmpty) continue;
      // With a reference place, the asked side is closest first (best price
      // within a tier) and names where the pilot is.
      if (origin != null && !origin.isEmpty && lines.isEmpty) {
        String label(ShopListing l, Nearness tier) {
          final place = _placeFrom(l.path, tier) ?? l.shopName;
          used.add(place);
          return '$place (${_aUec(l.priceOn(side)!)})';
        }

        lines.add(_nearestFirst(perPlace, origin, (l) => l.path, label,
            lead: (opening) => '$opening, you can ${side.name} it at ').join(' '));
        continue;
      }
      final shown = [
        for (final l in perPlace.take(_kMaxListed))
          '${_shopPlace(l, used)} (${_aUec(l.priceOn(side)!)})',
      ];
      lines.add('You can ${side.name} it at ${_withMore(shown, perPlace.length)}.');
      if (lines.length == 2) break;
    }
    return lines;
  }

  /// Who to credit for what this reply used: the one passage it quoted, or
  /// the game data plus, for a place answer, where its sites (Strata) and
  /// terminal prices (UEX) came from.
  List<String> _sources(LoreDecision decision) {
    final ctx = switch (decision) {
      Answer(:final context) => context,
      Ask(:final context) => context,
      AskLocation(:final context) => context,
      Teach(:final context) => context,
      NotFound() || Noted() => null,
    };
    if (ctx == null) return const [];
    if (ctx.list case final list?) {
      final q = list.query;
      return [
        kGameDataCredit,
        if ((q.sortKey?.startsWith('yield@') ?? false) || q.filters.containsKey(ListFacet.place) &&
            q.kind == ListKind.commodity)
          kStrataAttribution,
        if (q.sortKey == kSortSellPrice ||
            q.filters.containsKey(ListFacet.soldAt) ||
            q.filters.containsKey(ListFacet.boughtAt))
          kUexCredit,
      ];
    }
    // Nothing structured matched: the answer is the top passage alone.
    if (ctx.candidates.isEmpty && ctx.passages.isNotEmpty) {
      return [passageCredit(ctx.passages.first)];
    }
    final ranked = ctx.frame.ranking?.attribute;
    // A description of one thing names its best terminal and mine site too.
    final described = ctx.candidates.length == 1 && ctx.frame.askedAbout.isEmpty;
    final places = described ||
        ctx.frame.asksAboutPlaces ||
        ranked == LoreAttribute.location ||
        ranked == LoreAttribute.price;
    return [
      kGameDataCredit,
      if (places && ctx.mineSites.isNotEmpty) kStrataAttribution,
      if (places && ctx.listings.isNotEmpty) kUexCredit,
    ];
  }
}

/// The credit for text quoted from [p]: a Galactapedia article, an in-game
/// description, or A.V.A's own line built from game data.
String passageCredit(LorePassage p) => p.sourceRef.startsWith('galactapedia')
    ? kGalactapediaCredit
    : p.license == kLicenseCigText || p.sourceRef == 'wiki'
        ? kGameTextCredit
        : kGameDataCredit;
