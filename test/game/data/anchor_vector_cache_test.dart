import 'dart:io';
import 'dart:typed_data';

import 'package:ava/core/ml/fake_text_embedder.dart';
import 'package:ava/game/data/intent/anchor_vector_cache.dart';
import 'package:ava/game/data/intent/embedding_intent_parser.dart';
import 'package:ava/game/domain/intent_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

/// Counts how many phrases the model was asked to embed.
class _CountingEmbedder extends FakeTextEmbedder {
  int embedded = 0;

  @override
  Future<List<Float32List>> embedBatch(List<String> texts) {
    embedded += texts.length;
    return super.embedBatch(texts);
  }
}

const _phrases = ['landing gear', 'gear up', 'shields', 'quantum drive'];

void main() {
  late Directory tmp;
  late File file;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ava_anchor_cache_');
    file = File('${tmp.path}/embedding/anchors.bin');
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  AnchorVectorCache cache({String model = 'model-a:100:1'}) =>
      AnchorVectorCache(file: file, modelFingerprint: model);

  Future<List<Float32List>> vectors() => FakeTextEmbedder().embedBatch(_phrases);

  group('AnchorVectorCache', () {
    test('a saved set comes back bit for bit', () async {
      final v = await vectors();
      await cache().save(_phrases, v);

      final loaded = await cache().load(_phrases);
      expect(loaded, isNotNull);
      expect(loaded!.length, v.length);
      for (var i = 0; i < v.length; i++) {
        expect(loaded[i], orderedEquals(v[i]), reason: 'vector $i');
      }
    });

    test('a miss when nothing was saved yet', () async {
      expect(await cache().load(_phrases), isNull);
    });

    test('a different model is a miss', () async {
      await cache().save(_phrases, await vectors());
      expect(await cache(model: 'model-b:200:2').load(_phrases), isNull);
    });

    test('an edited phrase list is a miss — added, removed or reworded',
        () async {
      await cache().save(_phrases, await vectors());
      expect(await cache().load([..._phrases, 'extra']), isNull);
      expect(await cache().load(_phrases.sublist(1)), isNull);
      expect(await cache().load(['landing gears', ..._phrases.sublist(1)]),
          isNull);
      expect(await cache().load(_phrases.reversed.toList()), isNull);
    });

    test('a truncated or garbage file is a miss, never an error', () async {
      await cache().save(_phrases, await vectors());
      final bytes = file.readAsBytesSync();

      file.writeAsBytesSync(bytes.sublist(0, bytes.length - 7));
      expect(await cache().load(_phrases), isNull);

      file.writeAsBytesSync(Uint8List.fromList(List.filled(300, 7)));
      expect(await cache().load(_phrases), isNull);

      file.writeAsBytesSync(const []);
      expect(await cache().load(_phrases), isNull);
    });

    test('a failed write is swallowed', () async {
      // The parent "directory" is a file, so the write cannot succeed.
      final blocker = File('${tmp.path}/blocker')..writeAsStringSync('x');
      final broken = AnchorVectorCache(
        file: File('${blocker.path}/anchors.bin'),
        modelFingerprint: 'm',
      );
      await broken.save(_phrases, await vectors()); // must not throw
      expect(await broken.load(_phrases), isNull);
    });

    test('leaves no temp file behind', () async {
      await cache().save(_phrases, await vectors());
      expect(File('${file.path}.tmp').existsSync(), isFalse);
      expect(file.existsSync(), isTrue);
    });
  });

  group('EmbeddingIntentParser with a cache', () {
    test('the second launch embeds nothing and classifies identically',
        () async {
      final cold = _CountingEmbedder();
      final first = await EmbeddingIntentParser.create(cold, cache: cache());
      expect(cold.embedded, greaterThan(0));

      final warm = _CountingEmbedder();
      final second = await EmbeddingIntentParser.create(warm, cache: cache());
      expect(warm.embedded, 0, reason: 'anchors must come from the cache');

      // Same classifier: identical verdicts (the query is embedded by the model
      // in both cases; only the anchors were cached).
      for (final text in [
        'landing gear',
        'raise the landing gear',
        'shields',
        'completely unrelated mumbling',
        'quantum drive',
      ]) {
        final a = await first.parse(text);
        final b = await second.parse(text);
        expect(b.action, a.action, reason: text);
        expect(b.confidence, a.confidence, reason: text);
      }
    });

    test('a changed catalogue re-embeds instead of reusing stale vectors',
        () async {
      await EmbeddingIntentParser.create(_CountingEmbedder(), cache: cache());

      final changed = _CountingEmbedder();
      await EmbeddingIntentParser.create(
        changed,
        cache: cache(),
        catalog: [kIntentCatalog.first],
      );
      expect(changed.embedded, greaterThan(0));
    });

    test('without a cache it behaves exactly as before', () async {
      final e = _CountingEmbedder();
      await EmbeddingIntentParser.create(e);
      expect(e.embedded, greaterThan(0));
    });
  });
}
