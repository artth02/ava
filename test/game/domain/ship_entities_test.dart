import 'package:ava/game/domain/entities/ship_component.dart';
import 'package:ava/game/domain/entities/ship_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ShipComponent', () {
    test('constructs and round-trips JSON', () {
      const c = ShipComponent(
        slotName: 'hardpoint_power_01',
        type: ComponentType.powerPlant,
        size: 2,
        grade: 'A',
        itemClass: 'Military',
        itemName: 'JS-400',
      );
      expect(c.isEquipped, isTrue);
      expect(ShipComponent.fromJson(c.toJson()), c);
    });

    test('rejects out-of-range size', () {
      expect(
        () => ShipComponent(
          slotName: 's',
          type: ComponentType.cooler,
          size: 99,
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('rejects empty slot name', () {
      expect(
        () => ShipComponent(
          slotName: '',
          type: ComponentType.cooler,
          size: 1,
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('ShipConfig', () {
    ShipConfig build() => const ShipConfig(
          id: 'aegs_gladius',
          name: 'Gladius',
          manufacturer: 'Aegis Dynamics',
          role: 'Light Fighter',
          size: ShipSize.small,
          crewMin: 1,
          crewMax: 1,
          components: [
            ShipComponent(
                slotName: 'wep_1', type: ComponentType.weapon, size: 3),
            ShipComponent(
                slotName: 'wep_2', type: ComponentType.weapon, size: 3),
            ShipComponent(
                slotName: 'shield_1',
                type: ComponentType.shieldGenerator,
                size: 1),
          ],
        );

    test('computed rollups', () {
      final s = build();
      expect(s.weaponCount, 2);
      expect(s.shieldCount, 1);
      expect(s.maxComponentSize, 3);
      expect(s.isMultiCrew, isFalse);
    });

    test('JSON round-trip preserves components', () {
      final s = build();
      expect(ShipConfig.fromJson(s.toJson()), s);
    });

    test('rejects crewMax < crewMin', () {
      expect(
        () => ShipConfig(
          id: 'x',
          name: 'X',
          manufacturer: 'Y',
          crewMin: 4,
          crewMax: 1,
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
