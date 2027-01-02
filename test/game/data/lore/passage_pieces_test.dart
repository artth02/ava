import 'dart:typed_data';

import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/lore/passage_pieces.dart';
import 'package:flutter_test/flutter_test.dart';

typedef Hit = ({int id, String kind, String? entityRef, double score});

LoreChunk chunk(int id, String title, String sourceRef, {String kind = 'prose'}) => LoreChunk(
      id: id,
      kind: kind,
      title: title,
      body: 'body $id',
      sourceRef: sourceRef,
      license: 'cig-text',
      embedding: Uint8List(0),
    );

Hit hit(int id, double score, {String kind = 'prose'}) => (id: id, kind: kind, entityRef: null, score: score);

Map<int, LoreChunk> index(List<LoreChunk> cs) => {for (final c in cs) c.id: c};

void main() {
  final tiber = [
    chunk(1, 'Siege of Tiber', 'galactapedia:7'),
    chunk(2, 'Siege of Tiber', 'galactapedia:7#2'),
    chunk(3, 'Siege of Tiber', 'galactapedia:7#3'),
  ];

  test('a question gets the best piece of an article, once', () {
    final out = onePiecePerArticle([hit(3, 0.62), hit(2, 0.55), hit(1, 0.40)], index(tiber));
    expect(out.map((h) => h.id), [3]);
  });

  test('the first piece wins when it is nearly as good as the best', () {
    final out = onePiecePerArticle([hit(3, 0.62), hit(1, 0.60)], index(tiber));
    expect(out.map((h) => h.id), [1]);
    final far = onePiecePerArticle([hit(3, 0.62), hit(1, 0.50)], index(tiber));
    expect(far.map((h) => h.id), [3]);
  });

  test('other articles are kept, and the order stays the best piece\'s', () {
    final all = [...tiber, chunk(4, 'Hades System', 'galactapedia:9'), chunk(5, 'Hades System', 'galactapedia:9#2')];
    final out = onePiecePerArticle(
        [hit(2, 0.7), hit(4, 0.66), hit(3, 0.6), hit(5, 0.58), hit(1, 0.3)], index(all));
    expect(out.map((h) => h.id), [2, 4]);
  });

  test('two articles with the same title are two passages', () {
    final all = [chunk(1, 'Tiber', 'galactapedia:1'), chunk(2, 'Tiber', 'galactapedia:2')];
    final out = onePiecePerArticle([hit(1, 0.6), hit(2, 0.5)], index(all));
    expect(out.map((h) => h.id), [1, 2]);
  });

  test('chunks that are not prose are never collapsed', () {
    final all = [
      chunk(1, 'Idris-P', 'game-data', kind: 'ship'),
      chunk(2, 'Idris-P', 'game-data', kind: 'item'),
    ];
    final out = onePiecePerArticle([hit(1, 0.5, kind: 'ship'), hit(2, 0.4, kind: 'item')], index(all));
    expect(out.map((h) => h.id), [1, 2]);
  });

  test('a hit whose chunk is gone is dropped', () {
    expect(onePiecePerArticle([hit(99, 0.9)], index(tiber)), isEmpty);
  });
  group('how an article ends', () {
    test('asks about an ending by these words only', () {
      expect(asksHowItEnded(['did', 'siege', 'end']), isTrue);
      expect(asksHowItEnded(['war', 'ended']), isTrue);
      expect(asksHowItEnded(['siege', 'tiber']), isFalse);
      expect(asksHowItEnded(['weekend']), isFalse);
    });

    test('the next piece is the next number, a first piece being piece 1', () {
      expect(nextPieceRef('galactapedia:abc'), 'galactapedia:abc#2');
      expect(nextPieceRef('galactapedia:abc#7'), 'galactapedia:abc#8');
      expect(nextPieceRef('galactapedia:abc#x'), isNull);
    });

    test('the closing sentences leave headings out and keep their order', () {
      expect(closingSentences('One. Two. Three.\n\n# AFTERMATH\nFour. Five.', 2), 'Four. Five.');
      expect(closingSentences('One. Two. Three.\n# HEADING', 2), 'Two. Three.');
      expect(closingSentences('Only one sentence.', 3), 'Only one sentence.');
    });
  });
}
