import 'package:ava/game/domain/loadout/part_quality.dart';
import 'package:ava/game/domain/lore/measure.dart';
import 'package:flutter_test/flutter_test.dart';

/// A ColdSnap-style cooler's two coolant groups (the API's value_segments)
/// and its shell's integrity.
const _cooler = 'itemresource_coolantgeneration=0:0.85,500:1,501:1,1000:1.15 '
    'itemresource_coolantgeneration=0:0.95,500:1,501:1,1000:1.05 '
    'health_maxhealth=0:0.8,500:1,501:1,1000:1.2';

void main() {
  test('a curve is linear between its points and held at the ends', () {
    final m = QualityModifier('weapon_damage', [(quality: 0, factor: 0.9), (quality: 1000, factor: 1.1)]);
    expect(m.at(0), 0.9);
    expect(m.at(500), closeTo(1, 1e-12));
    expect(m.at(750), closeTo(1.05, 1e-12));
    expect(m.at(2000), 1.1);
  });

  test('encoded and read back the same; a bad entry throws', () {
    final mods = parseQualityModifiers(_cooler);
    expect(mods, hasLength(3));
    expect(encodeQualityModifiers(mods), _cooler);
    expect(() => parseQualityModifiers('weapon_damage=0:0.9'), throwsFormatException);
    expect(() => parseQualityModifiers('weapon_damage'), throwsFormatException);
    expect(() => parseQualityModifiers('weapon_damage=1000:1.1,0:0.9'), throwsFormatException);
  });

  test('groups on one stat multiply; 500 is stock', () {
    final mods = parseQualityModifiers(_cooler);
    expect(propertyFactors(mods, 500).values, everyElement(closeTo(1, 1e-12)));
    expect(propertyFactors(mods, 1)['itemresource_coolantgeneration'], closeTo(0.85 * 0.95, 1e-3));
    expect(propertyFactors(mods, 1000)['itemresource_coolantgeneration'], closeTo(1.15 * 1.05, 1e-12));
  });

  test('as measures: every stat a property moves, the rest untouched', () {
    final f = measureFactors(parseQualityModifiers(_cooler), 1000);
    expect(f[Measure.coolantGeneration], closeTo(1.2075, 1e-12));
    expect(f[Measure.coolingRate], closeTo(1.2075, 1e-12));
    expect(f[Measure.componentHealth], closeTo(1.2, 1e-12));
    final stats = scaleStats({
      Measure.coolantGeneration: MeasureValue.number(20),
      Measure.powerRanges: MeasureValue.text('1:0.7'),
      Measure.powerDraw: MeasureValue.number(3),
    }, f);
    expect(stats[Measure.coolantGeneration]!.number, closeTo(24.15, 1e-9));
    expect(stats[Measure.powerDraw]!.number, 3);
    expect(stats[Measure.powerRanges]!.text, '1:0.7');
  });

  test('a property nothing simulates moves nothing', () {
    expect(measureFactors(parseQualityModifiers('mystery_stat=0:0.5,1000:2'), 1000), isEmpty);
  });
}
