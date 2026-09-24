import 'dart:math';
import 'dart:typed_data';

import 'package:ava/core/ml/text_embedder.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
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
            specsJson: '{}',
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
}
