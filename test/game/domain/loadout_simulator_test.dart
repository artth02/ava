import 'package:ava/game/domain/loadout/loadout.dart';
import 'package:ava/game/domain/loadout/loadout_simulator.dart';
import 'package:ava/game/domain/lore/measure.dart';
import 'package:flutter_test/flutter_test.dart';

/// A stock Gladius, part by part, with the values the API sends for each
/// (2026-09-28). The expected totals are the API's own for the ship.
final _parts = <String, (String type, int? size, Map<Measure, num>)>{
  'armor': ('Armor', 1, {Measure.signalEm: 1.13, Measure.signalIr: 1.13}),
  'regulus': ('PowerPlant', 1, {
    Measure.powerGeneration: 16, Measure.powerDraw: 16, Measure.coolantDraw: 16,
    Measure.emissionEmMax: 7920, Measure.emissionEmIdle: 0,
  }),
  'bracer': ('Cooler', 1, {
    Measure.powerDraw: 3, Measure.powerDrawMin: 1, Measure.coolantDraw: 3, Measure.coolantDrawMin: 0.7,
    Measure.coolantGeneration: 34, Measure.emissionEmMax: 1490, Measure.emissionEmIdle: 348,
    Measure.emissionIr: 7260,
  }),
  'allstop': ('Shield', 1, {
    Measure.powerDraw: 3, Measure.powerDrawMin: 1, Measure.coolantDraw: 3, Measure.coolantDrawMin: 0.7,
    Measure.emissionEmMax: 1240, Measure.emissionEmIdle: 289, Measure.shieldHp: 3960,
    Measure.shieldRegen: 600,
  }),
  'ecouter': ('Radar', 1, {
    Measure.powerDraw: 5, Measure.powerDrawMin: 2, Measure.coolantDraw: 5, Measure.coolantDrawMin: 2,
    Measure.emissionEmMax: 1800, Measure.emissionEmIdle: 720,
  }),
  'blade': ('FlightController', 1, {Measure.powerDraw: 4, Measure.powerDrawMin: 1}),
  'comfortair': ('LifeSupportGenerator', 1, {
    Measure.powerDraw: 1, Measure.coolantDraw: 1, Measure.emissionEmMax: 313,
  }),
  'beacon': ('QuantumDrive', 1, {
    Measure.powerDraw: 3, Measure.coolantDraw: 3, Measure.coolantDrawMin: 0,
    Measure.emissionEmMax: 18800, Measure.quantumSpeed: 283000000,
  }),
  'panther': ('WeaponGun', 3, {
    Measure.powerDraw: 1, Measure.powerDrawMin: 0, Measure.coolantDraw: 1, Measure.emissionEmMax: 0,
    Measure.dps: 545.6, Measure.dpsSustained: 278.9, Measure.alphaDamage: 43.7,
  }),
  'gatling': ('WeaponGun', 3, {
    Measure.powerDraw: 0.1, Measure.coolantDraw: 0.1, Measure.emissionEmMax: 36,
    Measure.dps: 853.3, Measure.dpsSustained: 629.1, Measure.alphaDamage: 32,
  }),
  'arrester': ('Missile', 3, {Measure.missileDamage: 3280}),
  'ignite': ('Missile', 2, {Measure.missileDamage: 1400}),
};

final _specs = {
  for (final e in _parts.entries)
    e.key: ItemSpec(id: e.key, name: e.key, type: e.value.$1, size: e.value.$2),
};
/// How a shield and a cooler run on fewer segments (their `power_ranges`).
const _ranges = {'allstop': '1:0.7 2:0.85 3:1', 'bracer': '1:0.7 2:0.85 3:1'};

final _stats = {
  for (final e in _parts.entries)
    e.key: {
      for (final m in e.value.$3.entries) m.key: MeasureValue.number(m.value.toDouble()),
      if (_ranges[e.key] case final r?) Measure.powerRanges: MeasureValue.text(r),
    },
};

LoadoutSlot _slot(String path, String item, [String? category]) => LoadoutSlot(
      port: PortSpec(path: path, name: path.split('/').last, editable: true),
      category: category,
      itemId: item,
    );

final _gladius = [
  _slot('hardpoint_armor', 'armor', 'Armor'),
  _slot('hardpoint_power_plant', 'regulus', 'Power Plants'),
  _slot('cooler_left', 'bracer', 'Coolers'),
  _slot('cooler_right', 'bracer', 'Coolers'),
  _slot('shield_left', 'allstop', 'Shields'),
  _slot('shield_right', 'allstop', 'Shields'),
  _slot('radar', 'ecouter', 'Radars'),
  _slot('controller_flight', 'blade', 'Flight Controller'),
  _slot('life_support', 'comfortair', 'Life Support'),
  _slot('quantum_drive', 'beacon', 'Quantum Drives'),
  _slot('gun_left/class_2', 'panther', 'Turrets'),
  _slot('gun_right/class_2', 'panther', 'Turrets'),
  _slot('gun_nose/class_2', 'gatling', 'Turrets'),
  _slot('rack_left_inner/missile_01', 'arrester', 'Missile & Bomb Racks'),
  _slot('rack_right_inner/missile_01', 'arrester', 'Missile & Bomb Racks'),
  for (final side in ['left', 'right'])
    for (final n in [1, 2]) _slot('rack_${side}_outer/missile_0$n', 'ignite', 'Missile & Bomb Racks'),
];

final _ship = {Measure.weaponPool: MeasureValue.number(4), Measure.shieldsMax: MeasureValue.number(2)};

LoadoutStats _sim(List<LoadoutSlot> slots,
        {PowerMode mode = PowerMode.shields,
        Map<String, double> allocation = const {},
        Map<Measure, MeasureValue>? ship,
        Map<String, ItemSpec>? specs,
        Map<String, Map<Measure, MeasureValue>>? stats}) =>
    simulateLoadout(
      slots: slots,
      specs: specs ?? _specs,
      stats: stats ?? _stats,
      ship: ship ?? _ship,
      mode: mode,
      allocation: allocation,
    );

void main() {
  group('a stock Gladius adds up to the API\'s totals', () {
    test('shields up', () {
      final s = _sim(_gladius);
      expect(s.powerGenerated, 16);
      expect(s.powerUsed, closeTo(24.1, 1e-9));
      expect(s.coolingGenerated, 68);
      expect(s.coolingUsed, closeTo(36.1, 1e-9));
      expect(s.em, 22078);
      expect(s.ir, 8711);
      expect(s.dps, closeTo(1944.5, 1e-9));
      expect(s.dpsSustained, closeTo(1186.9, 1e-9));
      expect(s.alpha, closeTo(119.4, 1e-9));
      expect((s.missiles, s.missileDamage), (6, 12160));
      expect((s.shieldHp, s.shieldRegen), (7920, 1200));
      expect(s.quantumSpeed, 283000000);
      expect(s.overPower, isTrue, reason: '24.1 of 16: the Gladius is built to run over, on pips');
    });

    test('quantum travel: shields off, the drive counted as heat', () {
      final s = _sim(_gladius, mode: PowerMode.quantum);
      expect(s.powerUsed, closeTo(18.1, 1e-9));
      expect(s.coolingUsed, closeTo(30.1, 1e-9));
      expect(s.ir, 7263);
      expect(s.shieldHp, 0);
      // The API prices the plant's EM at shields-mode power (40,520); here
      // it's the power drawn in quantum.
      final shields = _sim(_gladius);
      expect(s.em - s.emPowerPlant + shields.emPowerPlant, 40520);
      expect(s.emPowerPlant, (495 * 18.1 * 1.13).roundToDouble());
    });
  });

  group('pips', () {
    test('a shield on one of its three segments: less power, EM and coolant, 70% regen', () {
      final full = _sim(_gladius);
      final s = _sim(_gladius, allocation: {'shield_left': 1});
      expect(s.powerUsed, closeTo(22.1, 1e-9));
      expect(s.shieldRegen, 600 * 0.7 + 600);
      expect(s.shieldHp, full.shieldHp, reason: 'the pool is the same, it just refills slower');
      expect(s.coolingUsed, closeTo(full.coolingUsed - 2 - 2.3, 1e-9),
          reason: '2 less power to cool, 2.3 less shield coolant');
      expect(s.em, lessThan(full.em));
      final shield = s.consumers.firstWhere((c) => c.path == 'shield_left');
      expect((shield.min, shield.max, shield.allocated, shield.adjustable), (1.0, 3.0, 1.0, true));
    });

    test('a cooler on fewer segments cools less; a pip can\'t go past a part\'s range', () {
      final s = _sim(_gladius, allocation: {'cooler_left': 2, 'radar': 99});
      expect(s.coolingGenerated, 34 * 0.85 + 34);
      expect(s.consumers.firstWhere((c) => c.path == 'radar').allocated, 5);
    });

    test('under its least a part is off: no draw, no output; its column stays, empty', () {
      final full = _sim(_gladius);
      final s = _sim(_gladius, allocation: {'shield_left': 0, 'cooler_left': 0.5});
      expect(s.powerUsed, closeTo(full.powerUsed - 3 - 3, 1e-9), reason: 'both draws gone');
      expect((s.shieldHp, s.shieldRegen), (3960, 600), reason: 'one generator left');
      expect(s.coolingGenerated, 34);
      final shield = s.consumers.firstWhere((c) => c.path == 'shield_left');
      expect((shield.allocated, shield.off, shield.adjustable), (0.0, true, true));
      expect(s.consumers.firstWhere((c) => c.path == 'cooler_left').off, isTrue);
    });

    test('every cooler off: no cooling made, the full capacity still known', () {
      final s = _sim(_gladius, allocation: {'cooler_left': 0, 'cooler_right': 0});
      expect(s.coolingGenerated, 0);
      expect(s.coolingCapacity, 68, reason: 'what both make with every pip on');
      expect(s.overCooling, isTrue);
      expect(_sim(_gladius).coolingCapacity, 68);
    });

    test('the guns share one pool entry', () {
      final s = _sim(_gladius, allocation: {kWeaponPoolPath: 1});
      final pool = s.consumers.where((c) => c.type == 'WeaponGun').single;
      expect(pool.path, kWeaponPoolPath);
      expect(pool.max, 4, reason: 'the ship weapon pool in whole pips, not the 2.1 the guns draw');
      expect(pool.allocated, 1);
      expect(s.powerUsed, closeTo(23, 1e-9));
      final stock = _sim(_gladius).consumers.where((c) => c.type == 'WeaponGun').single;
      expect(stock.allocated, closeTo(2.1, 1e-9), reason: 'unset: what the stock totals count');
      final full = _sim(_gladius, allocation: {kWeaponPoolPath: 4});
      expect(full.consumers.where((c) => c.type == 'WeaponGun').single.allocated, 4);
      final drawn = _sim(_gladius, allocation: {kWeaponPoolPath: 2.1});
      expect(full.powerUsed, closeTo(drawn.powerUsed + 1.9, 1e-9), reason: 'idle pips are on the budget');
      expect((full.em, full.coolingUsed), (drawn.em, drawn.coolingUsed),
          reason: 'but past the 2.1 the guns draw they heat and emit nothing');
    });
  });

  group('ship rules', () {
    LoadoutSlot plant(String path, String id) => _slot(path, id, 'Power Plants');
    Map<String, ItemSpec> plants(int size) => {
          'p': ItemSpec(id: 'p', name: 'p', type: 'PowerPlant', size: size),
        };

    test('several plants: each its share, plus the plants\' sizes per extra plant', () {
      final sabre = _sim([plant('a', 'p'), plant('b', 'p')],
          specs: plants(1), stats: {'p': {Measure.powerGeneration: MeasureValue.number(13)}});
      expect(sabre.powerGenerated, 16, reason: 'round(6.5) twice, plus 1 x (1 + 1)');
      final nova = _sim([plant('a', 'p'), plant('b', 'p'), plant('c', 'p')],
          specs: plants(0), stats: {'p': {Measure.powerGeneration: MeasureValue.number(10)}});
      expect(nova.powerGenerated, 9, reason: 'round(3.33) three times, sizes 0');
    });

    test('the weapon pool caps the guns\' draw and scales their EM', () {
      final guns = [for (var i = 0; i < 5; i++) _slot('gun_$i', 'g', 'Turrets')];
      final s = _sim(guns,
          specs: {'g': const ItemSpec(id: 'g', name: 'g', type: 'WeaponGun')},
          stats: {
            'g': {Measure.powerDraw: MeasureValue.number(1), Measure.emissionEmMax: MeasureValue.number(100)},
          });
      expect(s.powerUsed, 4);
      expect(s.em, 400, reason: '500 EM x 4/5');
    });

    test('shields past the pool stay off; no shield pool, no shields', () {
      final three = [for (final side in ['a', 'b', 'c']) _slot('shield_$side', 'allstop', 'Shields')];
      expect(_sim(three).shieldHp, 7920);
      expect(_sim(three, ship: const {}).shieldHp, 0);
    });

    test('crew turrets aren\'t the pilot\'s, unless the pilot can slave them', () {
      final slots = [
        _slot('hardpoint_remote_turret/gun', 'panther', 'Remote Turrets'),
        _slot('hardpoint_manned_turret/gun', 'panther', 'Manned Turrets'),
      ];
      final crew = _sim(slots);
      expect(crew.dps, 0);
      expect(crew.crewDps, closeTo(545.6 * 2, 1e-9), reason: 'the crew guns: a total of their own');
      expect(crew.pilotGuns, isEmpty);
      expect(crew.crewGuns, ['panther', 'panther']);
      final slaved = _sim(slots, ship: {..._ship, Measure.pilotTurrets: MeasureValue.text('hardpoint_remote_turret')});
      expect(slaved.dps, closeTo(545.6, 1e-9));
      expect(slaved.crewDps, closeTo(545.6, 1e-9));
      expect(slaved.bombs, 0);
      expect(slaved.bombDamage, isNull);
    });

    test('no armor part: the ship\'s own record of its armor (a ground vehicle)', () {
      final radar = [_slot('radar', 'ecouter')];
      expect(_sim(radar, ship: {..._ship, Measure.signalEm: MeasureValue.number(0.3)}).em, 540);
    });

    test('a part the corpus doesn\'t have is reported, not guessed', () {
      final s = _sim([_slot('x', 'mystery_part')]);
      expect(s.unknownParts, ['mystery_part']);
    });
  });

  test('power ranges: the modifier of the last range reached', () {
    expect(rangeModifier('1:0.7 2:0.85 3:1', 1), 0.7);
    expect(rangeModifier('1:0.7 2:0.85 3:1', 2.5), 0.85);
    expect(rangeModifier('1:0.7 2:0.85 3:1', 3), 1);
    expect(rangeModifier('1:0.7 2:0.85 3:1', 0), 1, reason: 'below every range: nothing to scale by');
    expect(rangeModifier(null, 1), 1);
    expect(() => rangeModifier('1-0.7', 1), throwsFormatException);
  });

  group('quality, aim assist, cross-section', () {
    test('a crafted part scales its own stats, by port: one shield at x1.1', () {
      final s = _sim(_gladius, ship: _ship);
      final crafted = simulateLoadout(
        slots: _gladius,
        specs: _specs,
        stats: _stats,
        ship: _ship,
        partFactors: {
          'shield_left': {Measure.shieldHp: 1.1},
        },
      );
      expect(crafted.shieldHp, closeTo(s.shieldHp + 396, 1e-9), reason: 'only the left shield: 3,960 x 1.1');
    });

    test('the strongest radar\'s aim assist, and the ship\'s largest cross-section', () {
      final stats = {
        ..._stats,
        'ecouter': {
          ..._stats['ecouter']!,
          Measure.aimAssistMin: MeasureValue.number(845),
          Measure.aimAssistMax: MeasureValue.number(1105),
        },
      };
      final s = _sim(_gladius, stats: stats, ship: {
        ..._ship,
        Measure.crossSectionLength: MeasureValue.number(9800),
        Measure.crossSectionWidth: MeasureValue.number(12450),
        Measure.crossSectionHeight: MeasureValue.number(7000),
      });
      expect((s.aimAssistMin, s.aimAssistMax), (845, 1105));
      // Fewer pips, less reach: from its least toward its most in step
      // with the pips (half of the radar's 5 here).
      final half = _sim(_gladius, stats: stats, allocation: {'radar': 2.5});
      expect(half.aimAssistMax, closeTo(845 + 260 * 0.5, 1e-9));
      expect(s.crossSection, 12450);
      expect(_sim(_gladius).crossSection, isNull, reason: 'no cross-section on record');
    });
  });
}
