import 'dart:math';
import 'dart:typed_data';

import 'package:ava/core/ml/text_embedder.dart';
import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/domain/usecases/ask_lore.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class _NullEmbedder implements TextEmbedder {
  @override
  Future<Float32List> embed(String text) async => Float32List(TextEmbedder.dimensions);
  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async =>
      [for (final _ in texts) Float32List(TextEmbedder.dimensions)];
  @override
  Future<void> dispose() async {}
}

void main() {
  late UniverseDatabase db;
  late AskLore askLore;

  setUp(() async {
    db = UniverseDatabase(NativeDatabase.memory());

    const family = 'KLWE:WeaponGun:LaserRepeater';
    for (final size in [1, 3]) {
      await db.into(db.items).insert(ItemsCompanion.insert(
            id: 'klwe_laserrepeater_s$size',
            name: 'Repeater S$size',
            nameNorm: 'repeater s$size',
            family: family,
            kind: ItemKind.weaponGun.name,
            type: 'LaserRepeater',
            size: Value(size),
            description: 'A size $size laser repeater.',
          ));
    }

    final repo = DriftLoreRepository(db, embedder: _NullEmbedder());
    askLore = AskLore(
      repository: repo,
      session: LoreSession(),
      synthesizer: TemplateLoreSynthesizer(random: Random(1)),
    );
  });

  tearDown(() => db.close());

  test('an ambiguous family question asks for the missing facet', () async {
    final reply =
        await askLore.ask('where do i buy a laser repeater', languageTag: 'en-US');
    expect(reply.outcome, LoreOutcome.asked);
  });

  test('answering the follow-up resolves to a single candidate', () async {
    await askLore.ask('where do i buy a laser repeater', languageTag: 'en-US');
    expect(askLore.session.isPending, isTrue);

    final reply = await askLore.continueSession('size three', languageTag: 'en-US');
    expect(reply, isNotNull);
    expect(reply!.outcome, LoreOutcome.answered);
    expect(reply.answer, contains('Repeater S3'));
    expect(askLore.session.isPending, isFalse);
  });

  test('cancelling a pending session ends it without an answer', () async {
    await askLore.ask('where do i buy a laser repeater', languageTag: 'en-US');
    final reply = await askLore.continueSession('never mind', languageTag: 'en-US');
    expect(reply!.outcome, LoreOutcome.cancelled);
    expect(askLore.session.isPending, isFalse);
  });

  test('a question about nothing in the corpus is not found', () async {
    final reply = await askLore.ask('tell me about the javelin', languageTag: 'en-US');
    expect(reply.outcome, LoreOutcome.notFound);
  });

  group('time by stage', () {
    test('every turn records its stages in order, and the latency is the whole turn', () async {
      final reply = await askLore.ask('where do i buy a size 3 laser repeater', languageTag: 'en-US');
      final labels = [for (final s in reply.stages) s.label];
      expect(labels, containsAllInOrder(
          ['Resolve names', 'Understand', 'Candidates', 'Embed question', 'Vector search', 'Places', 'Decide', 'Draft']));
      final recorded = reply.stages.fold<int>(0, (sum, s) => sum + (s.durationMs ?? 0));
      expect(reply.latency.inMilliseconds, greaterThanOrEqualTo(recorded));
    });

    test('names the caller already resolved are not resolved again; its timing is kept', () async {
      final routing = TraceRecorder()..add('Resolve names', TraceStepStatus.ok, durationMs: 7);
      final reply = await askLore.ask('tell me about the javelin',
          languageTag: 'en-US', hits: const [], trace: routing);
      expect([for (final s in reply.stages) s.label].where((l) => l == 'Resolve names'), hasLength(1));
      expect(reply.stages.first.durationMs, 7);
      expect(reply.latency.inMilliseconds, greaterThanOrEqualTo(7));
    });
  });

  test('"I am on stanton close to crusader" after the offer: answered from Crusader, the most '
      'specific place, from the context already retrieved (found live: it took Stanton and '
      'said "Nothing near Stanton. In Stanton: …")', () async {
    final repo = _PlacesRepo();
    final lore = AskLore(
        repository: repo,
        session: LoreSession(),
        synthesizer: TemplateLoreSynthesizer(random: Random(1), withOpeners: false));

    final overview = await lore.ask('where is iron located?', languageTag: 'en-US');
    expect(overview.followUp, isNotNull);
    expect(repo.retrieves, 1);

    final reply = await lore.continueSession('I am on stanton close to crusader', languageTag: 'en-US');
    expect(reply!.answer,
        'Closest to Crusader: Yela Belt near Yela (~21%). Elsewhere in Stanton: Magda near Hurston (~35%). '
        'In Pyro: Bloom (~35%).');
    expect(repo.retrieves, 1, reason: 'only the reference place changed');
    expect(lore.session.pilotLocation?.name, 'Crusader');
    expect([for (final s in reply.stages) s.label], isNot(contains('Candidates')));
  });

  group('a question that names nothing is about the last subject', () {
    AskLore lore() => AskLore(
        repository: _PlacesRepo(),
        session: LoreSession(),
        synthesizer: TemplateLoreSynthesizer(random: Random(1), withOpeners: false));

    test('"What\'s the best system then?" after an iron answer ranks iron by system '
        '(found live: it answered with a wiki passage about the word "system")', () async {
      final ask = lore();
      await ask.ask('where is iron located?', languageTag: 'en-US');

      final reply = await ask.ask("What's the best system then?", languageTag: 'en-US');

      expect(reply.answer, startsWith('Best systems to mine Iron: Pyro (up to ~35% at Bloom, 4 sites)'));
      expect(reply.understood, contains('· carried: Iron (from earlier)'));
      expect(reply.stages.firstWhere((s) => s.label == 'Understand').detail, contains('Iron (carried)'));
    });

    test('with nothing said before, nothing is carried', () async {
      final reply = await lore().ask("What's the best system then?", languageTag: 'en-US');
      expect(reply.understood, isNot(contains('carried')));
    });

    test('"there" and "this planet" carry the place just answered about, not the subject '
        '(found live after an answer about Nyx I: "Can\'t find that one")', () async {
      final ask = lore();
      await ask.ask('where is iron located?', languageTag: 'en-US');
      await ask.continueSession('I am on stanton close to crusader', languageTag: 'en-US');

      for (final q in ['What do we have there?', 'I mean, what does this planet have?']) {
        final reply = await ask.ask(q, languageTag: 'en-US');
        expect(reply.understood, contains('carried: Crusader (from earlier)'), reason: q);
      }
    });

    test('a place pointer with no place answered yet carries nothing', () async {
      final reply = await lore().ask('What do we have there?', languageTag: 'en-US');
      expect(reply.understood, isNot(contains('carried')));
    });
  });
}

/// Iron with more sites than an answer names (so the closing offer is made),
/// under a small Stanton tree; counts [retrieve] calls.
class _PlacesRepo implements LoreRepository {
  int retrieves = 0;

  static const _nodes = {
    'STANTON': PlaceNode(id: 'STANTON', name: 'Stanton', kind: 'system'),
    'PYRO': PlaceNode(id: 'PYRO', name: 'Pyro', kind: 'system'),
    'cru': PlaceNode(id: 'cru', name: 'Crusader', kind: 'planet'),
    'yel': PlaceNode(id: 'yel', name: 'Yela', kind: 'moon'),
    'yelb': PlaceNode(id: 'yelb', name: 'Yela Belt', kind: 'ring'),
    'hur': PlaceNode(id: 'hur', name: 'Hurston', kind: 'planet'),
    'mag': PlaceNode(id: 'mag', name: 'Magda', kind: 'moon'),
    'blo': PlaceNode(id: 'blo', name: 'Bloom', kind: 'planet'),
    'py1': PlaceNode(id: 'py1', name: 'Pyro I', kind: 'planet'),
    'mon': PlaceNode(id: 'mon', name: 'Monox', kind: 'planet'),
    'py4': PlaceNode(id: 'py4', name: 'Pyro IV', kind: 'planet'),
  };
  static const _parents = {
    'cru': 'STANTON', 'yel': 'cru', 'yelb': 'yel', 'hur': 'STANTON', 'mag': 'hur',
    'blo': 'PYRO', 'py1': 'PYRO', 'mon': 'PYRO', 'py4': 'PYRO',
  };

  static const _iron = EntityRef(kind: EntityKind.commodity, id: 'Iron', name: 'Iron');

  @override
  Future<void> warmUp() async {}

  @override
  Future<Map<String, String>> corpusMeta() async => const {};

  @override
  List<EntityHit> resolveEntities(String text, {int limit = 5}) {
    final words = text.toLowerCase().split(RegExp(r'[^a-z]+'));
    return [
      if (words.contains('iron')) const EntityHit(ref: _iron, score: 1, matchedText: 'iron'),
      for (final (word, id) in [('stanton', 'STANTON'), ('crusader', 'cru')])
        if (words.contains(word))
          EntityHit(
              ref: EntityRef(kind: EntityKind.location, id: id, name: _nodes[id]!.name),
              score: 1,
              matchedText: word),
    ];
  }

  @override
  PlacePath placeOf(String locationId) {
    final nodes = <PlaceNode>[];
    String? id = locationId;
    while (id != null && _nodes[id] != null) {
      nodes.add(_nodes[id]!);
      id = _parents[id];
    }
    return PlacePath(nodes);
  }

  @override
  Future<LoreContext> retrieve(QuestionFrame frame, {TraceRecorder? trace}) async {
    retrieves++;
    MineSite site(String id, double pct) =>
        MineSite(path: placeOf(id), note: '', relativeYield: pct, method: SiteMethod.ship);
    return LoreContext(
      frame: frame,
      candidates: const [LoreCandidate(ref: _iron)],
      mineSites: [
        site('blo', 35.0),
        site('mag', 34.8),
        site('py1', 32.7),
        site('mon', 32.6),
        site('py4', 25.7),
        site('yelb', 20.5),
      ],
      origin: frame.near == null ? null : placeOf(frame.near!.id),
    );
  }
}
