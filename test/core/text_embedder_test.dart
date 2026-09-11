import 'dart:math' show sqrt;
import 'dart:typed_data';

import 'package:ava/core/ml/fake_text_embedder.dart';
import 'package:ava/core/ml/text_embedder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('meanPoolAndNormalize', () {
    test('averages unmasked token vectors then L2-normalizes', () {
      // Two 2-dim "tokens": [1,0] and [3,4], both attended.
      final flat = [1.0, 0.0, 3.0, 4.0];
      final result = meanPoolAndNormalize(flat, 2, [1, 1], dim: 2);

      // mean = [2, 2] -> norm sqrt(8) -> unit vector [1/sqrt2, 1/sqrt2].
      final expected = 1 / sqrt(2);
      expect(result[0], closeTo(expected, 1e-6));
      expect(result[1], closeTo(expected, 1e-6));
    });

    test('excludes masked-out positions from the mean', () {
      final flat = [1.0, 0.0, 999.0, 999.0]; // second token would skew badly
      final result = meanPoolAndNormalize(flat, 2, [1, 0], dim: 2);

      expect(result[0], closeTo(1.0, 1e-6));
      expect(result[1], closeTo(0.0, 1e-6));
    });

    test('throws on a dimension mismatch instead of silently misreading', () {
      expect(
        () => meanPoolAndNormalize([1.0, 2.0, 3.0], 2, [1, 1], dim: 2),
        throwsStateError,
      );
    });

    test('throws when the attention mask is all-zero', () {
      expect(
        () => meanPoolAndNormalize([1.0, 2.0], 1, [0], dim: 2),
        throwsStateError,
      );
    });
  });

  group('FakeTextEmbedder', () {
    test('produces 384-dim unit vectors', () async {
      final embedder = FakeTextEmbedder();
      final v = await embedder.embed('gear up');

      expect(v.length, TextEmbedder.dimensions);
      final norm = sqrt(v.fold<double>(0, (sum, x) => sum + x * x));
      expect(norm, closeTo(1.0, 1e-4));
    });

    test('is deterministic for the same input', () async {
      final embedder = FakeTextEmbedder();
      final a = await embedder.embed('cycle landing gear');
      final b = await embedder.embed('cycle landing gear');
      expect(a, orderedEquals(b));
    });

    test('honors explicit overrides', () async {
      final vector = Float32List.fromList(
          List.generate(TextEmbedder.dimensions, (i) => i == 0 ? 1.0 : 0.0));
      final embedder =
          FakeTextEmbedder(overrides: {'gear up': vector});

      expect(await embedder.embed('gear up'), same(vector));
    });
  });
}
