import 'package:ava/game/data/lore/ingest/corpus_manifest.dart';
import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/data/lore/ingest/prose_split.dart';
import 'package:flutter_test/flutter_test.dart';

ChunkDraft prose(String body, {String kind = 'prose', String sourceRef = 'galactapedia:7'}) => ChunkDraft(
      kind: kind,
      title: 'Siege of Tiber',
      body: body,
      sourceRef: sourceRef,
      license: kLicenseCigText,
    );

/// [n] sentences of [each] words, numbered so an order can be checked.
String sentences(int n, int each) => [
      for (var i = 1; i <= n; i++) 'Sentence$i ${List.filled(each - 1, 'word').join(' ')}.',
    ].join(' ');

int words(String s) => s.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;

void main() {
  test('a short article is one chunk, untouched', () {
    final c = prose(sentences(4, 20)); // 80 words
    final out = splitProse(c);
    expect(out, hasLength(1));
    expect(identical(out.single, c), isTrue);
  });

  test('a long article is cut into pieces of similar length, none over the budget', () {
    final out = splitProse(prose(sentences(90, 7))); // 630 words
    expect(out.length, greaterThan(1));
    for (final p in out) {
      expect(words(p.body), lessThanOrEqualTo(kMaxPieceWords));
      expect(words(p.body), greaterThanOrEqualTo(kMinLastPieceWords));
    }
    final sizes = [for (final p in out) words(p.body)];
    expect(sizes.reduce((a, b) => a > b ? a : b) - sizes.reduce((a, b) => a < b ? a : b), lessThanOrEqualTo(20));
  });

  test('nothing is lost or reordered, and every piece keeps title, kind and licence', () {
    final body = sentences(30, 20);
    final out = splitProse(prose(body));
    expect(out.map((p) => p.body).join(' '), body);
    for (final p in out) {
      expect(p.title, 'Siege of Tiber');
      expect(p.kind, 'prose');
      expect(p.license, kLicenseCigText);
    }
  });

  test('pieces are cut at the end of a sentence', () {
    for (final p in splitProse(prose(sentences(30, 20)))) {
      expect(p.body, startsWith('Sentence'));
      expect(p.body, endsWith('.'));
    }
  });

  test('the first piece keeps the source reference, the others number theirs', () {
    final out = splitProse(prose(sentences(30, 20)));
    expect(out.first.sourceRef, 'galactapedia:7');
    expect(out[1].sourceRef, 'galactapedia:7#2');
    expect(out.last.sourceRef, 'galactapedia:7#${out.length}');
    expect(out.every((p) => p.sourceRef.startsWith('galactapedia')), isTrue);
  });

  test('a heading stays with the text under it', () {
    final body = '# BACKGROUND\n${sentences(3, 20)}\n\n# THE SIEGE\n${sentences(3, 20)}\n\n# AFTERMATH\n${sentences(3, 20)}';
    final out = splitProse(prose(body));
    expect(out.length, greaterThan(1));
    for (final p in out) {
      expect(p.body.trimRight().split('\n').last, isNot(startsWith('#')));
    }
    expect(out.map((p) => p.body).join('\n\n').replaceAll(RegExp(r'\s+'), ' '),
        body.replaceAll(RegExp(r'\s+'), ' '));
  });

  test('a scrap at the end goes back on the piece before it', () {
    // 17 sentences of 10 words: 170 words, a last piece of two sentences would be 20; make it 8.
    final out = splitProse(prose('${sentences(16, 10)} Tail end here now.'));
    expect(out.last.body, contains('Tail end here now.'));
    for (final p in out) {
      expect(words(p.body), greaterThanOrEqualTo(kMinLastPieceWords));
    }
  });

  test('only prose is cut', () {
    final long = sentences(30, 20);
    final out = splitLongProse([
      prose(long, kind: 'item'),
      prose('Short one.'),
      prose(long),
    ]);
    expect(out.first.body, long);
    expect(out[1].body, 'Short one.');
    expect(out.length, greaterThan(3));
  });

  test('a paragraph break survives inside a piece', () {
    final body = '${sentences(2, 20)}\n\n${sentences(2, 20)}\n\n${sentences(2, 20)}\n\n${sentences(2, 20)}';
    final out = splitProse(prose(body));
    expect(out.any((p) => p.body.contains('\n\n')), isTrue);
  });
}
