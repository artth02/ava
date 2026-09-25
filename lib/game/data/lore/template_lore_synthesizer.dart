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
import '../../domain/lore/lore_entities.dart';
import '../../domain/lore/lore_reply.dart';
import '../../domain/lore/lore_session.dart';
import 'entity_index.dart' show isGroupId;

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

/// Raw `items.type` values aren't prose ("WeaponGun", "QuantumDrive") — this
/// is the whole finite set `kItemKindApiTypes` can produce, so a fixed map
/// beats trying to humanize PascalCase generically.
const _kItemTypeNames = {
  'WeaponGun': 'gun',
  'Missile': 'missile',
  'MissileLauncher': 'missile launcher',
  'Shield': 'shield generator',
  'PowerPlant': 'power plant',
  'Cooler': 'cooler',
  'QuantumDrive': 'quantum drive',
  'TractorBeam': 'tractor beam',
  'Turret': 'turret',
  'Radar': 'radar',
};

/// How many mine sites / shop listings / ships a place answer names before
/// summarising the rest as "plus N more".
const _kMaxPlaces = 5;

/// Terminals quoted per price side — spoken, three places is plenty.
const _kMaxListed = 3;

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
      LoreAttribute.dps => 'deals $value DPS',
      LoreAttribute.size => 'is size $value',
      LoreAttribute.grade => 'is grade $value',
      LoreAttribute.manufacturer => 'is made by $value',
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
  }

  final PhraseBank bank;
  final Random _random;
  final bool withOpeners;
  late final _SeededPicker _answer;
  late final _SeededPicker _ask;
  late final _SeededPicker _teach;
  late final _SeededPicker _notFound;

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
    switch (decision) {
      case Answer(:final context):
        final body = _answerBody(context);
        // A "found it" opener right before an admission that it didn't find
        // that detail reads as self-contradictory — skip it when hedging.
        answer = body.hedged || !withOpeners ? body.text : '${_answer.next()} ${body.text}';
        used = body.used;
        hedged = body.hedged;
        outcome = LoreOutcome.answered;
      case Ask(:final facet, :final options):
        answer = '${_ask.next()} ${_askBody(facet, options)}';
        used = options;
        outcome = LoreOutcome.asked;
      case Teach(:final facet):
        answer = '${_teach.next()} ${kFacetExplainers[facet] ?? ''}';
        used = [kFacetExplainers[facet] ?? ''];
        outcome = LoreOutcome.taught;
      case NotFound():
        answer = "${_notFound.next()} I don't have anything on that yet.";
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
    );
  }

  _Body _answerBody(LoreContext ctx) {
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

  // ---- ranked: "fastest light fighter", "best place to mine iron" --------

  /// The ranked list the repository already ordered, top [kMaxRanked],
  /// under a heading built from the pilot's own superlative ("Fastest light
  /// fighters: …"). Null when a place ranking has nothing to rank (an item
  /// has no mine sites) — the plain answer covers it.
  _Body? _ranked(LoreContext ctx, Ranking r) {
    final used = <String>[];
    final subject = ctx.candidates.firstOrNull;
    switch (r.attribute) {
      case LoreAttribute.location:
        if (subject == null || ctx.mineSites.isEmpty) return null;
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
            text: "I don't have ${side.name} prices for ${_objectName(subject)}.",
            hedged: true,
            used: used,
          );
        }
        final shown = [
          for (final l in ctx.listings.take(kMaxRanked))
            '${_shopPlace(l, used)} (${_aUec(l.priceOn(side)!)})',
        ];
        final heading = switch ((side, r.order)) {
          (PriceSide.buy, RankOrder.lowest) => 'Cheapest places to buy',
          (PriceSide.buy, RankOrder.highest) => 'Priciest places to buy',
          (PriceSide.sell, RankOrder.highest) => 'Best places to sell',
          (PriceSide.sell, RankOrder.lowest) => 'Worst places to sell',
          (PriceSide.rent, RankOrder.lowest) => 'Cheapest places to rent',
          (PriceSide.rent, RankOrder.highest) => 'Priciest places to rent',
        };
        return (text: '$heading ${subject.ref.name}: ${naturalJoin(shown)}.', hedged: false, used: used);
      default:
        final scope = ctx.rankScope;
        if (ctx.candidates.isEmpty) {
          return (
            text: "I don't have ${r.attribute.label} data${scope == null ? '' : ' for $scope'}.",
            hedged: true,
            used: used,
          );
        }
        final shown = [
          for (final c in ctx.candidates)
            c.rankValue == null ? c.ref.name : '${c.ref.name} (${c.rankValue})',
        ];
        used.addAll(ctx.candidates.map((c) => c.rankValue).whereType<String>());
        final word = switch (r.word) { 'best' => 'highest', 'worst' => 'lowest', final w => w };
        final heading = r.implied
            ? '${_capitalize(r.word)} ${scope ?? 'matches'}'
            : '${_capitalize(scope ?? 'top matches')} with the $word ${r.attribute.label}';
        return (text: '$heading: ${naturalJoin(shown)}.', hedged: false, used: used);
    }
  }

  /// "Bloom in Pyro (~35%)" — the site, its system, and its yield share.
  String _minePlace(MineSite m, List<String> used) {
    final chain = m.locationChain;
    final place = chain.isEmpty
        ? m.note
        : chain.length > 1
            ? '${chain.first} in ${chain.last}'
            : chain.first;
    used.add(place);
    final pct = m.relativeYield;
    return pct == null ? place : '$place (~${pct.toStringAsFixed(0)}%)';
  }

  /// "Stanton Gateway in Nyx" — where the terminal is, which reads better
  /// than its raw terminal name ("Admin - Stanton Gateway (Nyx)"); the name
  /// only when the terminal has no location.
  String _shopPlace(ShopListing l, List<String> used) {
    final chain = l.locationChain;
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
      final gap = "I don't have ${naturalJoin(missingLabels)} data for ${_objectName(c)}.";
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
      final shown = [for (final m in ctx.mineSites.take(_kMaxPlaces)) _minePlace(m, used)];
      return '${c.ref.name} can be mined at ${_withMore(shown, ctx.mineSites.length)}.';
    }
    final parts = <String>[
      if (includeShops) ..._priceLines(ctx, used),
      if (ctx.stockOnShips.isNotEmpty)
        'It comes standard on '
            '${_withMore(ctx.stockOnShips.take(_kMaxPlaces).toList(), ctx.stockOnShips.length)}.',
    ];
    return parts.isEmpty ? null : parts.join(' ');
  }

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
  _Body _general(LoreContext ctx) {
    // "Tell me about the Hornet": sixteen descriptions is not an answer —
    // name the variants and let the pilot pick one.
    final hit = ctx.frame.entityHits.firstOrNull;
    if (hit != null && isGroupId(hit.ref.id) && ctx.candidates.length > 1) {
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
    final lines = [for (final c in ctx.candidates) _lineFor(c)];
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
            : passage.body,
        hedged: isSubstitution,
        used: [passage.title],
      );
    }
    final used = [for (final c in ctx.candidates) ...c.facts.values];
    final body = lines.join(' ');
    // No attribute was recognised, yet the question still had words this
    // description doesn't cover (an attribute the lexicon doesn't know yet)
    // — say so softly rather than pretend the description answers it.
    if (body.isNotEmpty && _unexplainedWords(ctx).isNotEmpty) {
      return (
        text: "Not sure I have exactly that. Here's what I know: $body",
        hedged: true,
        used: used,
      );
    }
    return (text: body, hedged: false, used: used);
  }

  /// Content words from the question that neither named an entity nor
  /// matched a fact key/value on any candidate being described.
  List<String> _unexplainedWords(LoreContext ctx) {
    final explained = <String>{};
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
      };

  /// Mid-sentence name: "the CF-337 Panther Repeater", "Iron".
  String _objectName(LoreCandidate c) => switch (c.ref.kind) {
        EntityKind.item || EntityKind.ship => 'the ${c.ref.name}',
        EntityKind.commodity || EntityKind.location => c.ref.name,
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
        final cls = f['class'] ?? _kItemTypeNames[f['type']] ?? f['type']?.toLowerCase() ?? 'item';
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
        final kind = f['kind']?.replaceAll('_', ' ');
        return kind == null ? null : "It's ${_article(kind)} $kind.";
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

  String _lineFor(LoreCandidate c) => switch (c.ref.kind) {
        EntityKind.item => _itemLine(c),
        EntityKind.ship => _shipLine(c),
        EntityKind.commodity => _commodityLine(c),
        EntityKind.location => _locationLine(c),
      };

  String _itemLine(LoreCandidate c) {
    final f = c.facts;
    final type = f['class'] ?? _kItemTypeNames[f['type']] ?? f['type']?.toLowerCase() ?? 'item';
    final specs = [
      if (f['size'] != null) 'size ${f['size']}',
      if (f['grade'] != null) 'grade ${f['grade']}',
    ];
    final spec = specs.isEmpty ? '' : ' (${specs.join(', ')})';
    final maker = f['manufacturer'] != null ? ' from ${f['manufacturer']}' : '';
    final sentence = StringBuffer('${c.ref.name} is ${_article(type)} $type$spec$maker.');
    if (f['dps'] != null) sentence.write(' It deals ${f['dps']} DPS.');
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

  String _shipLine(LoreCandidate c) {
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

  String _commodityLine(LoreCandidate c) {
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

  String _locationLine(LoreCandidate c) {
    final kind = c.facts['kind']?.replaceAll('_', ' ');
    return kind != null
        ? '${c.ref.name} is ${_article(kind)} $kind.'
        : '${c.ref.name} is a place.';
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
    final lines = <String>[];
    for (final side in [asked, ...PriceSide.values.where((s) => s != asked)]) {
      final priced = [
        for (final l in ctx.listings)
          if (l.priceOn(side) != null) l,
      ]..sort((a, b) => side == PriceSide.sell
          ? b.priceOn(side)!.compareTo(a.priceOn(side)!)
          : a.priceOn(side)!.compareTo(b.priceOn(side)!));
      final places = <String>{};
      final perPlace = [
        for (final l in priced)
          if (places.add(l.locationChain.firstOrNull ?? l.shopName)) l,
      ];
      if (perPlace.isEmpty) continue;
      final shown = [
        for (final l in perPlace.take(_kMaxListed))
          '${_shopPlace(l, used)} (${_aUec(l.priceOn(side)!)})',
      ];
      lines.add('You can ${side.name} it at ${_withMore(shown, perPlace.length)}.');
      if (lines.length == 2) break;
    }
    return lines;
  }

  List<String> _sources(LoreDecision decision) {
    final ctx = switch (decision) {
      Answer(:final context) => context,
      Ask(:final context) => context,
      Teach(:final context) => context,
      NotFound() => null,
    };
    if (ctx == null) return const [];
    final licenses = ctx.passages.map((p) => p.license).toSet();
    return licenses.isEmpty ? const ['game-data'] : licenses.toList();
  }
}
