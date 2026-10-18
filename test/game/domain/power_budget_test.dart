import 'package:ava/game/domain/loadout/loadout.dart';
import 'package:ava/game/domain/loadout/loadout_simulator.dart';
import 'package:ava/game/domain/loadout/power_budget.dart';
import 'package:flutter_test/flutter_test.dart';

PowerUse _use(String path, double min, double max, [double? allocated]) =>
    PowerUse(path: path, type: 'Cooler', min: min, max: max, allocated: allocated ?? max);

LoadoutStats _stats(List<PowerUse> consumers, {required double generated, double fixed = 0}) => LoadoutStats(
      mode: PowerMode.shields,
      powerGenerated: generated,
      powerUsed: fixed + consumers.fold(0.0, (a, c) => a + c.allocated),
      consumers: consumers,
      coolingGenerated: 0,
      coolingUsed: 0,
      em: 0,
      emPowerPlant: 0,
      ir: 0,
      dps: 0,
      dpsSustained: 0,
      alpha: 0,
      missiles: 0,
      missileDamage: 0,
      shieldHp: 0,
      shieldRegen: 0,
    );

void main() {
  group('fitToPlant', () {
    final draws = [_use('wpn', 1, 4), _use('shd', 1, 3), _use('clr', 1, 3)];

    test('each draw gets its least, then the rest goes round one segment at a time', () {
      final out = fitToPlant(draws, 7, const {});
      expect(out, {'wpn': 3, 'shd': 2, 'clr': 2});
      expect(out.values.reduce((a, b) => a + b), 7);
    });

    test('never past a draw\'s most, and spare segments stay spare', () {
      expect(fitToPlant(draws, 20, const {}), {'wpn': 4, 'shd': 3, 'clr': 3});
    });

    test('a pick under a draw\'s least is off and stays off; its segments go to the others', () {
      expect(fitToPlant(draws, 7, const {'shd': 0}), {'wpn': 4, 'shd': 0, 'clr': 3});
      expect(fitToPlant(draws, 2, const {'shd': 0, 'wpn': 4, 'clr': 1}), {'wpn': 1, 'shd': 0, 'clr': 1},
          reason: 'an overrun takes from the picks, never turns an off one back on');
    });

    test('the pilot\'s picks stand; the others share what is left', () {
      expect(fitToPlant(draws, 7, const {'wpn': 1}), {'wpn': 1, 'shd': 3, 'clr': 3});
    });

    test('picks that overrun the plant give way from the last, down to their least', () {
      expect(fitToPlant(draws, 6, const {'wpn': 4, 'shd': 3, 'clr': 3}), {'wpn': 4, 'shd': 1, 'clr': 1});
    });

    test('a plant short of every least leaves each at its least', () {
      expect(fitToPlant(draws, 2, const {}), {'wpn': 1, 'shd': 1, 'clr': 1});
    });

    test('a fractional draw takes what it can', () {
      expect(fitToPlant([_use('pool', 0, 0.4)], 3, const {}), {'pool': 0.4});
    });
  });

  group('simulateWithinPlant', () {
    test('runs again with the pips fitted into the output, fixed draws first', () {
      final seen = <Map<String, double>>[];
      final stats = simulateWithinPlant((allocation) {
        seen.add(allocation);
        final consumers = [
          for (final c in [_use('wpn', 1, 4), _use('shd', 1, 3)])
            _use(c.path, c.min, c.max, allocation[c.path] ?? c.max),
        ];
        return _stats(consumers, generated: 6, fixed: 2);
      }, const {});
      expect(seen.last, {'wpn': 2, 'shd': 2});
      expect(stats.powerUsed, 6);
      expect(stats.overPower, isFalse);
    });

    test('no plant on record: runs as chosen', () {
      var runs = 0;
      simulateWithinPlant((allocation) {
        runs++;
        return _stats([_use('shd', 1, 3)], generated: 0);
      }, const {});
      expect(runs, 1);
    });
  });

  group('a ship gun takes its mount\'s size only', () {
    const port = PortSpec(
      path: 'gun_nose/class_2',
      parentPath: 'gun_nose',
      name: 'hardpoint_class_2',
      minSize: 1,
      maxSize: 3,
      editable: true,
      fits: [PortFit('WeaponGun')],
    );
    ItemSpec gun(int size) => ItemSpec(id: 'G$size', name: 'Gun S$size', type: 'WeaponGun', size: size);

    test('the S3 mount takes an S3 gun, not an S2 or an S1', () {
      expect(port.accepts(gun(3)), isTrue);
      expect(port.accepts(gun(2)), isFalse);
      expect(port.accepts(gun(1)), isFalse);
    });

    test('other parts keep the port\'s size range', () {
      const rack = PortSpec(
          path: 'rack', name: 'rack', minSize: 1, maxSize: 3, editable: true, fits: [PortFit('Missile')]);
      expect(rack.accepts(const ItemSpec(id: 'M', name: 'M', type: 'Missile', size: 2)), isTrue);
    });
  });
}
