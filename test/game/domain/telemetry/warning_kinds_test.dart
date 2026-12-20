import 'package:ava/game/domain/telemetry/spoken_warnings.dart';
import 'package:ava/game/domain/telemetry/warning_kinds.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every warning the watch can raise has a switch, and only one', () {
    for (final key in WarningKey.values) {
      expect(WarningKind.values.where((kind) => kind.keys.contains(key)), hasLength(1), reason: '$key');
      expect(WarningKind.of(key).keys, contains(key));
    }
  });

  test('every group holds a warning, and the urgent ones are the Now of the plan', () {
    for (final group in WarningGroup.values) {
      expect(WarningKind.inGroup(group), isNotEmpty, reason: '$group');
    }
    expect(
      [for (final kind in WarningKind.values) if (kind.urgent) kind],
      [WarningKind.missile, WarningKind.takingFire, WarningKind.shields, WarningKind.hull, WarningKind.noAir],
    );
  });
}
