import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The lore reference matrix has no runtime consumer yet (RAG increment), so
/// this just guards the bundled asset against paste corruption.
void main() {
  test('sc_ship_matrix.json is well-formed', () {
    final root = jsonDecode(
      File('assets/game/data/sc_ship_matrix.json').readAsStringSync(),
    ) as Map<String, dynamic>;

    final mfrs = root['manufacturers'] as Map<String, dynamic>;
    expect(mfrs, isNotEmpty);

    for (final m in mfrs.values) {
      final ships = (m as Map)['ships'] as List;
      expect(ships, isNotEmpty);
      for (final s in ships.cast<Map>()) {
        expect((s['model'] as String), isNotEmpty);
        expect((s['role'] as String), isNotEmpty);
        expect(s['crew_min'], isA<int>());
        expect(s['crew_max'] as int, greaterThanOrEqualTo(s['crew_min'] as int));
        expect((s['status'] as String), isNotEmpty);
      }
    }
  });
}
