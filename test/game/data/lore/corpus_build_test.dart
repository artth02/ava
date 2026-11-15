import 'dart:convert';

import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:flutter_test/flutter_test.dart';

CorpusBuildManifest _manifest({String gameVersion = '4.10.1-LIVE.12660092', String sha = ''}) =>
    CorpusBuildManifest(
      corpusVersion: 10,
      schemaVersion: 9,
      gameVersion: gameVersion,
      sourceBuiltAt: DateTime.utc(2026, 10, 25, 9),
      dbBuiltAt: DateTime.utc(2026, 10, 25, 9, 30),
      embeddingModel: 'abc',
      counts: const {'ships': 299, 'items': 8148},
      bytes: 62177280,
      sha256: sha.isEmpty ? 'a' * 64 : sha,
      chunksEmbedded: 120,
      chunksReused: 2900,
    );

void main() {
  group('gameVersionOf', () {
    test('the build most records name', () {
      expect(
          gameVersionOf([
            {'version': '4.10.1-LIVE.12660092'},
            {'version': '4.10.1-LIVE.12660092'},
            {'version': '4.10.0-LIVE.12500001'},
          ]),
          '4.10.1-LIVE.12660092');
    });

    test('ignores the deprecated game_version and anything not a version', () {
      expect(
          gameVersionOf([
            {'game_version': 'Use version instead. Will be removed in a future release.'},
            {'version': 'Use version instead.'},
            {'version': 42},
          ]),
          isNull);
    });
  });

  test('the embedding key changes with the text, not with anything else', () {
    expect(embeddingKey('Gladius', 'A light fighter.'), embeddingKey('Gladius', 'A light fighter.'));
    expect(embeddingKey('Gladius', 'A light fighter.'), isNot(embeddingKey('Gladius', 'A medium fighter.')));
    expect(embeddingKey('Gladius', 'A light fighter.'), hasLength(64));
  });

  group('CorpusBuildManifest', () {
    test('round-trips through corpus.json', () {
      final back = CorpusBuildManifest.fromJson(jsonDecode(_manifest().encode()) as Map<String, dynamic>);
      expect(back.toJson(), _manifest().toJson());
      expect(back.patch, '4.10.1');
    });

    test('refuses what it could not have written', () {
      expect(() => _manifest(gameVersion: 'latest'), throwsArgumentError);
      expect(() => _manifest(sha: 'not-a-hash'), throwsArgumentError);
      final json = _manifest().toJson()..remove('sha256');
      expect(() => CorpusBuildManifest.fromJson(json), throwsFormatException);
      expect(() => CorpusBuildManifest.fromJson(_manifest().toJson()..['gameVersion'] = 'soon'),
          throwsFormatException);
    });
  });
}
