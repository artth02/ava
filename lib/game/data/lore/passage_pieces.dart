/// A long article is stored as several chunks, each embedded under the article's
/// title (`lib/game/data/lore/ingest/prose_split.dart`); a question gets the best
/// piece of each article, not several.
library;

import '../db/database.dart';

/// Passages the vector search looks at, before the pieces of one article are
/// collapsed to the best one.
const kPassageSearch = 20;

/// Passages a question keeps.
const kPassagesKept = 5;

/// How much less a first piece may score than a later piece of the same article
/// and still be the one kept. "Tell me about the Siege of Tiber" is answered by
/// the start of the article; the piece deep inside wins only when it is the one
/// the question is about.
const kFirstPieceLead = 0.03;

/// Sentences an answer to "how did it end?" reads.
const kClosingSentences = 2;

/// The kind a prose passage's chunk has.
const _kProse = 'prose';

/// [hits] (best first) with at most one piece of each article: the best scoring,
/// or the article's first when it is within [kFirstPieceLead] of it. A chunk that
/// is not prose, and a prose chunk that is not a piece of a longer article, are
/// never collapsed with another. The order stays that of the best piece's score.
List<({int id, String kind, String? entityRef, double score})> onePiecePerArticle(
  List<({int id, String kind, String? entityRef, double score})> hits,
  Map<int, LoreChunk> byId,
) {
  final kept = <({int id, String kind, String? entityRef, double score})>[];
  final at = <String, int>{}; // article -> index in [kept]
  for (final h in hits) {
    final chunk = byId[h.id];
    if (chunk == null) continue;
    final key = _articleOf(chunk);
    final seen = key == null ? null : at[key];
    if (seen == null) {
      if (key != null) at[key] = kept.length;
      kept.add(h);
      continue;
    }
    // A later, weaker piece of an article already kept: it replaces the best one
    // only when it is the article's first and nearly as good.
    final best = kept[seen];
    final bestChunk = byId[best.id]!;
    if (!_isFirstPiece(bestChunk) && _isFirstPiece(chunk) && best.score - h.score <= kFirstPieceLead) {
      kept[seen] = h;
    }
  }
  return kept;
}

/// The article a prose chunk is a piece of (its title and its source, without
/// the piece number), or null for a chunk that is not prose.
String? _articleOf(LoreChunk c) {
  if (c.kind != _kProse) return null;
  final hash = c.sourceRef.indexOf('#');
  return '${c.title}|${hash < 0 ? c.sourceRef : c.sourceRef.substring(0, hash)}';
}

bool _isFirstPiece(LoreChunk c) => !c.sourceRef.contains('#');
/// Words that ask how something ended.
const _kEndWords = {
  'end', 'ends', 'ended', 'ending', 'conclude', 'concluded', 'conclusion', 'finish', 'finished',
  'outcome',
};

/// Whether the question (its content [words]) asks how something ended.
bool asksHowItEnded(Iterable<String> words) => words.any(_kEndWords.contains);

/// The source reference of the piece after the one at [sourceRef] ("x" is piece 1,
/// "x#3" piece 3), or null for a reference that is no piece.
String? nextPieceRef(String sourceRef) {
  final hash = sourceRef.indexOf('#');
  if (hash < 0) return '$sourceRef#2';
  final n = int.tryParse(sourceRef.substring(hash + 1));
  return n == null ? null : '${sourceRef.substring(0, hash)}#${n + 1}';
}

/// The last [count] sentences of [text], headings left out: what an article says
/// last about something is where it ended.
String closingSentences(String text, int count) {
  final parts = text
      .split(RegExp(r'''(?<=[.!?])["\u2019)*]*\s+(?=[A-Z0-9"\u201C(*#])|\n+'''))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty && !s.startsWith('#'))
      .toList();
  return parts.skip(parts.length > count ? parts.length - count : 0).join(' ');
}
