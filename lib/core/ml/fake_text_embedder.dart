import 'dart:convert';
import 'dart:math' show sqrt;
import 'dart:typed_data';

import 'text_embedder.dart';

/// Deterministic, dependency-free stand-in for [OnnxTextEmbedder] in tests.
///
/// Default vectors are a hash-seeded pseudo-random unit vector per string —
/// stable across runs, but *not* semantically meaningful (two similar
/// sentences don't get similar vectors). Tests that need to assert on
/// cosine-similarity behavior should pass [overrides] with hand-crafted
/// vectors instead of relying on the hash.
class FakeTextEmbedder implements TextEmbedder {
  FakeTextEmbedder({Map<String, Float32List>? overrides})
      : _overrides = overrides ?? const {};

  final Map<String, Float32List> _overrides;

  @override
  Future<Float32List> embed(String text) async =>
      _overrides[text] ?? _hashVector(text);

  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async =>
      [for (final t in texts) await embed(t)];

  @override
  Future<void> dispose() async {}

  static Float32List _hashVector(String text) {
    var state = _fnv1a(utf8.encode(text));
    final v = Float32List(TextEmbedder.dimensions);
    var sumSq = 0.0;
    for (var i = 0; i < v.length; i++) {
      // xorshift64
      state ^= state << 13;
      state ^= state >> 7;
      state ^= state << 17;
      // map to [-1, 1]
      final value = (state & 0xFFFFFF) / 0xFFFFFF * 2 - 1;
      v[i] = value;
      sumSq += value * value;
    }
    final norm = sumSq > 0 ? sqrt(sumSq) : 1.0;
    for (var i = 0; i < v.length; i++) {
      v[i] /= norm;
    }
    return v;
  }

  static int _fnv1a(List<int> bytes) {
    var hash = 0xcbf29ce484222325;
    for (final b in bytes) {
      hash ^= b;
      hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return hash == 0 ? 1 : hash;
  }
}
