/// The in-memory brute-force cosine index over [LoreChunks] — the "vector
/// search" in this app's RAG pipeline. No ANN index: at a few thousand
/// chunks, a dot-product loop is well under the retrieval budget
/// (`docs/lore-rag-plan.md` §3, ~10ms for 15k x 384).
library;

import 'dart:typed_data';

import '../db/database.dart' show ChunkVectorRow;

class _ScoredChunk {
  const _ScoredChunk(this.index, this.score);
  final int index;
  final double score;
}

class ChunkVectors {
  ChunkVectors._(this._ids, this._kinds, this._entityRefs, this._matrix, this._dim);

  final List<int> _ids;
  final List<String> _kinds;
  final List<String?> _entityRefs;

  /// Row-major `n x dim`, each row already L2-normalized ([TextEmbedder]
  /// normalizes on write) so cosine similarity is a plain dot product.
  final Float32List _matrix;
  final int _dim;

  int get length => _ids.length;

  static Future<ChunkVectors> load(Stream<ChunkVectorRow> rows, {int dim = 384}) async {
    final ids = <int>[];
    final kinds = <String>[];
    final refs = <String?>[];
    final vectors = <Float32List>[];
    await for (final r in rows) {
      final v = r.embedding.buffer.asFloat32List(
        r.embedding.offsetInBytes, r.embedding.lengthInBytes ~/ 4,
      );
      if (v.length != dim) {
        throw StateError(
            'LoreChunk ${r.id} has a ${v.length}-dim embedding, expected $dim.');
      }
      ids.add(r.id);
      kinds.add(r.kind);
      refs.add(r.entityRef);
      vectors.add(v);
    }

    final matrix = Float32List(ids.length * dim);
    for (var i = 0; i < vectors.length; i++) {
      matrix.setRange(i * dim, i * dim + dim, vectors[i]);
    }
    return ChunkVectors._(ids, kinds, refs, matrix, dim);
  }

  /// Top-[k] chunks by cosine similarity to [query] (must already be
  /// L2-normalized — the caller embeds with the same [TextEmbedder]), below
  /// [floor] dropped. Chunks whose `entityRef` is in [boostRefs] get [boost]
  /// added to their score before ranking, so a passage tied to a candidate
  /// the entity resolver already found outranks an unrelated one of similar
  /// raw similarity.
  List<({int id, String kind, String? entityRef, double score})> topK(
    Float32List query, {
    int k = 5,
    double floor = 0.35,
    Set<String> boostRefs = const {},
    double boost = 0.15,
  }) {
    if (query.length != _dim) {
      throw StateError('Query vector is ${query.length}-dim, expected $_dim.');
    }
    if (_ids.isEmpty) return const [];

    final scored = <_ScoredChunk>[];
    for (var i = 0; i < _ids.length; i++) {
      var dot = 0.0;
      final base = i * _dim;
      for (var d = 0; d < _dim; d++) {
        dot += _matrix[base + d] * query[d];
      }
      final ref = _entityRefs[i];
      if (ref != null && boostRefs.contains(ref)) dot += boost;
      if (dot < floor) continue;
      scored.add(_ScoredChunk(i, dot));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));

    return [
      for (final s in scored.take(k))
        (id: _ids[s.index], kind: _kinds[s.index], entityRef: _entityRefs[s.index], score: s.score),
    ];
  }
}

