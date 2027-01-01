/// Cuts a long article into pieces the embedder can read whole.
///
/// The sentence model reads 128 word pieces of `"title\n\nbody"` and drops the
/// rest without a word (`tool/lore/chunk_token_check.dart`: 37.9% of the
/// articles are longer, and 29.5% of all article text is never seen), so a
/// question about what lies deep inside a long article could not match it. Each
/// piece here is embedded under the article's own title, so a question that
/// names the article still matches every piece; retrieval keeps the best piece
/// per title (`DriftLoreRepository._retrievePassages`).
///
/// Build-time and plain Dart: the build has no vocabulary to count word pieces
/// with (a price build runs without the model), so the budget is in words.
/// Measured on the real articles, 1.33 word pieces per word on average, 1.46
/// at p90 and 1.67 at p99; with the title that puts 80 words at about 107 of
/// the 126 the window holds, and 99% of the pieces inside it.
library;

import 'draft_rows.dart';

/// The most words one piece holds.
const kMaxPieceWords = 80;

/// An article up to this many words stays one chunk (its text, so its stored
/// embedding, is unchanged); a few more would still fit the window.
const kSplitOverWords = 85;

/// A last piece shorter than this goes back on the one before it: a scrap holding
/// little but the title would be embedded next to the title alone, and come up
/// first for every question that names the article.
const kMinLastPieceWords = 15;

/// [chunks] with every `prose` chunk longer than [kSplitOverWords] cut into
/// pieces of about the same length, at the ends of sentences, a heading kept with
/// what follows it. The first piece keeps the chunk's `sourceRef`, the others add
/// `#2`, `#3`…; everything else about a chunk stays, and every other kind is
/// passed through. Run on an article's text once: it is not meant to cut its own
/// pieces again.
List<ChunkDraft> splitLongProse(List<ChunkDraft> chunks) => [
      for (final c in chunks)
        if (c.kind == 'prose') ...splitProse(c) else c,
    ];

/// One chunk as its pieces, or itself when it is short enough.
List<ChunkDraft> splitProse(ChunkDraft chunk) {
  final units = _units(chunk.body);
  final total = units.fold<int>(0, (n, u) => n + u.words);
  if (total <= kSplitOverWords) return [chunk];

  final pieces = <List<_Unit>>[[]];
  var words = 0;
  // Sentences do not come in the exact size wanted, so plan for pieces a sentence
  // short of the budget: a piece then closes at its share, not at the cap with a
  // sliver left over.
  final slack = (total / units.length).ceil().clamp(1, 25);
  final count = (total / (kMaxPieceWords - slack)).ceil();
  final target = (total / count).ceil();
  for (final u in units) {
    final open = pieces.last;
    // A piece is closed at the end of a sentence once it has its share of the
    // words, or when the next sentence would not fit; never after a heading.
    if (open.isNotEmpty &&
        !open.last.keepWithNext &&
        (words >= target || words + u.words > kMaxPieceWords)) {
      pieces.add([]);
      words = 0;
    }
    pieces.last.add(u);
    words += u.words;
  }
  // A scrap at the end takes sentences from the piece before it, or, when that
  // one has nothing to spare, joins it.
  if (pieces.length > 1) {
    final last = pieces.last, before = pieces[pieces.length - 2];
    while (_wordsOf(last) < kMinLastPieceWords && before.length > 1) {
      last.insert(0, before.removeLast());
    }
    if (_wordsOf(last) < kMinLastPieceWords) before.addAll(pieces.removeLast());
  }

  return [
    for (final (i, piece) in pieces.indexed)
      ChunkDraft(
        kind: chunk.kind,
        entityRef: chunk.entityRef,
        title: chunk.title,
        body: _join(piece),
        sourceRef: i == 0 ? chunk.sourceRef : '${chunk.sourceRef}#${i + 1}',
        license: chunk.license,
      ),
  ];
}

int _wordsOf(List<_Unit> units) => units.fold<int>(0, (n, u) => n + u.words);

String _join(List<_Unit> units) {
  final b = StringBuffer();
  for (final (i, u) in units.indexed) {
    if (i > 0) b.write(u.before);
    b.write(u.text);
  }
  return b.toString().trim();
}

/// A sentence, a heading or a list line, and what stood between it and the one
/// before it.
class _Unit {
  _Unit(this.before, this.text)
      : words = text.split(_space).where((w) => w.isNotEmpty).length,
        keepWithNext = _isHeading(text);

  final String before;
  final String text;
  final int words;
  final bool keepWithNext;
}

final _space = RegExp(r'\s+');

/// "# BACKGROUND": a heading says nothing at the end of a piece.
bool _isHeading(String text) => text.trimLeft().startsWith('#');

/// A line break, or the space after a sentence's end (a closing quote or
/// bracket may follow the stop) when a new sentence starts.
final _boundary = RegExp(r'\n[ \t]*\n+|\n|(?<=[.!?][)"\u2019\u201D*]*)[ \t]+(?=[A-Z0-9"\u201C(*#\u2022])');

List<_Unit> _units(String body) {
  final units = <_Unit>[];
  var start = 0;
  var pending = ''; // what stood between the last unit and the next one
  for (final m in _boundary.allMatches(body)) {
    final text = body.substring(start, m.start);
    if (text.trim().isEmpty) {
      pending += text + m.group(0)!;
    } else {
      units.add(_Unit(pending, text));
      pending = m.group(0)!;
    }
    start = m.end;
  }
  final tail = body.substring(start);
  if (tail.trim().isNotEmpty) units.add(_Unit(pending, tail));
  return units;
}
