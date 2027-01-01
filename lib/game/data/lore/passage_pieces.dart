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
