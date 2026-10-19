import 'package:ava/game/domain/loadout/gear_stats.dart';
import 'package:ava/game/domain/loadout/loadout.dart';
import 'package:ava/game/domain/loadout/personal_loadout.dart';
import 'package:ava/game/domain/lore/measure.dart';
import 'package:flutter_test/flutter_test.dart';

PortSpec _port(String name, List<PortFit> fits, {int? min, int? max, String? stock}) =>
    PortSpec(path: name, name: name, editable: true, minSize: min, maxSize: max, stockItemId: stock, fits: fits);

const _primary = [PortFit('WeaponPersonal', 'Medium'), PortFit('WeaponPersonal', 'Large')];
const _mag = [PortFit('WeaponAttachment', 'Magazine')];

/// Ports as the live 4.10 rows have them (names shared across pieces).
class _Catalog implements LoadoutCatalog {
  @override
  Future<List<PortSpec>> itemPorts(String itemId) async => switch (itemId) {
        'undersuit' => [
            _port('wep_stocked_3', const [PortFit('WeaponPersonal', 'Medium')], min: 2, max: 4),
            _port('magazine_attach_1', _mag),
            _port('wep_sidearm', const [PortFit('WeaponPersonal', 'Small')]),
            _port('medPen_attach_1', const [PortFit('FPS_Consumable')]),
            _port('Armor_Helmet', const [PortFit('Char_Armor_Helmet')], min: 1, max: 1),
            _port('helmethook_attach', const [PortFit('Char_Armor_Helmet')], min: 1, max: 1),
            _port('Armor_Torso', const [PortFit('Char_Armor_Torso')], min: 1, max: 1),
            _port('Armor_Arms', const [PortFit('Char_Armor_Arms')], min: 1, max: 1),
            _port('Armor_Legs', const [PortFit('Char_Armor_Legs')], min: 1, max: 1),
          ],
        // A full suit: its own arms and legs, a mount for a big backpack.
        'heavy_suit' => [
            _port('Armor_Helmet', const [PortFit('Char_Armor_Helmet')], min: 1, max: 1),
            _port('Armor_Arms', const [PortFit('AttachedPart')], min: 1, max: 1),
            _port('Armor_Legs', const [PortFit('AttachedPart')], min: 1, max: 1),
            _port('backpack', const [PortFit('Char_Armor_Backpack')], min: 1, max: 3),
          ],
        'heavy_core' => [
            _port('wep_stocked_2', const [PortFit('WeaponPersonal', 'Medium')], min: 2, max: 4),
            _port('wep_stocked_3', _primary, min: 2, max: 5),
            for (var i = 1; i <= 3; i++) _port('magazine_attach_$i', _mag),
            _port('magazine_attach_10', _mag),
            _port('grenade_attach_1', const [PortFit('WeaponPersonal', 'Grenade')]),
            _port('backpack', const [PortFit('Char_Armor_Backpack')], min: 1, max: 3),
          ],
        'light_core' => [
            _port('backpack', const [PortFit('Char_Armor_Backpack')], min: 1, max: 1),
          ],
        'helmet' => [
            _port('visor_display', const [PortFit('Display')]),
            _port('radar', const [PortFit('FPS_Radar')]),
          ],
        'rifle' => [
            _port('magazine_attach', _mag, stock: 'rifle_mag'),
            _port('optics_attach', const [PortFit('WeaponAttachment', 'IronSight')], min: 1, max: 2),
            _port('underbarrel_attach', const [PortFit('WeaponAttachment', 'BottomAttachment')]),
            const PortSpec(path: 'item_grab', name: 'item_grab', editable: false),
          ],
        _ => const [],
      };

  static const _specs = {
    'big_pack': ItemSpec(id: 'big_pack', name: 'Big Pack', type: 'Char_Armor_Backpack', subType: 'Personal', size: 3),
    'small_pack': ItemSpec(id: 'small_pack', name: 'Small Pack', type: 'Char_Armor_Backpack', subType: 'Personal', size: 1),
    'arms': ItemSpec(id: 'arms', name: 'Arms', type: 'Char_Armor_Arms', subType: 'Light', size: 1),
  };

  @override
  Future<Map<String, ItemSpec>> items(Iterable<String> ids) async =>
      {for (final id in ids) id: ?_specs[id]};

  @override
  Future<List<PortSpec>> shipPorts(String shipId) async => const [];
}

void main() {
  group('resolveGear', () {
    test('six body slots, always, in order', () async {
      final slots = await resolveGear(_Catalog(), const {});
      expect(slots.map((s) => s.port.path), ['undersuit', 'helmet', 'core', 'arms', 'legs', 'backpack']);
      expect(slots.every((s) => s.category == 'armor' && s.itemId == null), isTrue);
      expect(slots[2].port.fits.single.type, 'Char_Armor_Torso');
    });

    test("a worn piece's carry slots, the outer piece's for a shared name; no visor, "
        'no armor hooks', () async {
      final slots = await resolveGear(_Catalog(), const {
        'undersuit': 'undersuit',
        'core': 'heavy_core',
        'helmet': 'helmet',
      });
      final carry = slots.skip(6).toList();
      expect(carry.map((s) => (s.category, s.port.path)), [
        ('weapons', 'wep_stocked_3'),
        ('weapons', 'wep_stocked_2'),
        ('weapons', 'wep_sidearm'),
        ('throwables', 'grenade_attach_1'),
        ('consumables', 'medPen_attach_1'),
        ('magazines', 'magazine_attach_1'),
        ('magazines', 'magazine_attach_2'),
        ('magazines', 'magazine_attach_3'),
        ('magazines', 'magazine_attach_10'),
      ]);
      // The heavy core's primary slot takes Large weapons; the undersuit's didn't.
      expect(carry.first.port.maxSize, 5);
      expect(carry.first.port.fits, _primary);
    });

    test('a weapon brings its attachment slots under it, its own magazine in its', () async {
      final slots = await resolveGear(_Catalog(), const {
        'undersuit': 'undersuit',
        'wep_stocked_3': 'rifle',
        'wep_stocked_3/optics_attach': 'scope',
      });
      final under = slots.where((s) => s.port.path.startsWith('wep_stocked_3/')).toList();
      expect(under.map((s) => (s.port.path, s.itemId, s.fitted, s.depth)), [
        ('wep_stocked_3/magazine_attach', 'rifle_mag', false, 1),
        ('wep_stocked_3/optics_attach', 'scope', true, 1),
        ('wep_stocked_3/underbarrel_attach', null, false, 1),
      ]);
      expect(under.every((s) => s.category == 'weapons'), isTrue);
    });

    group('the body slots follow what is worn', () {
      LoadoutSlot body(List<LoadoutSlot> slots, String path) => slots.firstWhere((s) => s.port.path == path);
      const bigPack = ItemSpec(id: 'big_pack', name: 'Big Pack', type: 'Char_Armor_Backpack', size: 3);

      test('nothing worn: the armor is open, a backpack needs a core', () async {
        final slots = await resolveGear(_Catalog(), const {});
        for (final p in ['undersuit', 'helmet', 'core', 'arms', 'legs']) {
          expect(body(slots, p).blocked, isNull, reason: p);
        }
        expect(body(slots, 'backpack').blocked, SlotBlock.noHolder);
        expect(body(slots, 'backpack').port.fits, isEmpty, reason: 'nothing can be picked');
      });

      test('the core sets the backpack size: a light one takes size 1, a heavy one up to 3', () async {
        final light = body(await resolveGear(_Catalog(), const {'core': 'light_core'}), 'backpack');
        expect((light.blocked, light.port.maxSize), (null, 1));
        expect(light.port.accepts(bigPack), isFalse);
        final heavy = body(await resolveGear(_Catalog(), const {'core': 'heavy_core'}), 'backpack');
        expect(heavy.port.maxSize, 3);
        expect(heavy.port.accepts(bigPack), isTrue);
      });

      test('a full suit covers the core, arms and legs and carries the backpack itself', () async {
        final slots = await resolveGear(_Catalog(), const {'undersuit': 'heavy_suit'});
        for (final p in ['core', 'arms', 'legs']) {
          expect(body(slots, p).blocked, SlotBlock.covered, reason: p);
        }
        expect(body(slots, 'helmet').blocked, isNull, reason: 'its Armor_Helmet, not the hook');
        expect(body(slots, 'backpack').port.maxSize, 3);
      });

      test('a standard undersuit holds every piece but no backpack of its own', () async {
        final slots = await resolveGear(_Catalog(), const {'undersuit': 'undersuit'});
        for (final p in ['helmet', 'core', 'arms', 'legs']) {
          expect(body(slots, p).blocked, isNull, reason: p);
        }
        expect(body(slots, 'core').port.fits.single.type, 'Char_Armor_Torso');
        expect(body(slots, 'backpack').blocked, SlotBlock.noHolder);
      });

      test('gearMisfits: what a change leaves unable to fit', () async {
        expect(await gearMisfits(_Catalog(), const {'core': 'heavy_core', 'backpack': 'big_pack'}), isEmpty);
        expect(await gearMisfits(_Catalog(), const {'core': 'light_core', 'backpack': 'big_pack'}), ['backpack'],
            reason: 'too big for a light core');
        expect(await gearMisfits(_Catalog(), const {'core': 'light_core', 'backpack': 'small_pack'}), isEmpty);
        expect(await gearMisfits(_Catalog(), const {'backpack': 'small_pack'}), ['backpack'], reason: 'no core');
        expect(await gearMisfits(_Catalog(), const {'undersuit': 'heavy_suit', 'arms': 'arms'}), ['arms'],
            reason: 'the suit has its own');
      });
    });

    test('a slot no worn piece offers is kept in the data but not shown', () async {
      final slots = await resolveGear(_Catalog(), const {'wep_stocked_2': 'rifle'});
      expect(slots.any((s) => s.port.path.startsWith('wep_stocked_2')), isFalse);
    });
  });

  group('simulateGear', () {
    LoadoutSlot slot(String path, String? item, {String category = 'armor'}) => LoadoutSlot(
          port: PortSpec(path: path, name: path.split('/').last, editable: true),
          category: category,
          itemId: item,
          fitted: item != null,
        );
    Map<Measure, MeasureValue> m(Map<Measure, double> values) =>
        {for (final e in values.entries) e.key: MeasureValue.number(e.value)};

    // Live 4.10 values: a flight suit and light TrueDef-Pro pieces.
    final stats = {
      'suit': m({
        Measure.damageReduction: 5,
        Measure.stunReduction: 10,
        Measure.gforceResistance: 90,
        Measure.temperatureMin: -30,
        Measure.temperatureMax: 60,
        Measure.radiationCapacity: 15200,
        Measure.mass: 1,
      }),
      'core': m({
        Measure.damageReduction: 20,
        Measure.stunReduction: 30,
        Measure.gforceResistance: -12.5,
        Measure.temperatureMin: -35,
        Measure.temperatureMax: 65,
        Measure.radiationCapacity: 26000,
        Measure.radiationScrub: 145.8,
        Measure.carryCapacity: 5000,
        Measure.mass: 3,
      }),
      'legs': m({
        Measure.damageReduction: 20,
        Measure.gforceResistance: -6.25,
        Measure.temperatureMin: -31,
        Measure.temperatureMax: 61,
        Measure.radiationCapacity: 26000,
        Measure.radiationScrub: 145.8,
        Measure.carryCapacity: 3000,
        Measure.mass: 2,
      }),
      'rifle': m({
        Measure.dps: 162,
        Measure.alphaDamage: 12,
        Measure.rateOfFire: 810,
        Measure.ammoCapacity: 40,
        Measure.spreadMin: 0.18,
        Measure.spreadMax: 5,
        Measure.projectileSpeed: 550,
        Measure.mass: 2.65,
      }),
      'laser': m({Measure.spreadMinMultiplier: 0.885, Measure.spreadMaxMultiplier: 0.885}),
      'barrel': m({Measure.recoilMultiplier: 0.7, Measure.damageMultiplier: 1.1}),
      'scope': m({Measure.zoom: 2, Measure.zoomMax: 5}),
      'bigmag': m({Measure.ammoCapacity: 60}),
    };

    test('protection: the undersuit, then the piece over it; stun apart', () {
      final s = simulateGear(slots: [slot('undersuit', 'suit'), slot('core', 'core')], stats: stats);
      expect(s.protection[BodyArea.torso]!.damage, 24, reason: '1 - 0.95 x 0.8');
      expect(s.protection[BodyArea.torso]!.stun, 37);
      expect(s.protection[BodyArea.head]!.damage, 5, reason: 'the undersuit alone');
    });

    test('nothing worn: no protection, and every stat null rather than 0', () {
      final s = simulateGear(slots: [slot('undersuit', null)], stats: stats);
      expect(s.protection, isEmpty);
      expect((s.gforce, s.temperature, s.radiation, s.carry, s.mass), (null, null, null, null, null));
    });

    test('g-force adds up; pockets and weight too', () {
      final s = simulateGear(
        slots: [slot('undersuit', 'suit'), slot('core', 'core'), slot('legs', 'legs')],
        stats: stats,
      );
      expect(s.gforce, 71.25);
      expect(s.carry, 8000);
      expect(s.mass, 6);
    });

    test('temperature and radiation: what every armor piece covers, and which limit it', () {
      final s = simulateGear(
        slots: [slot('undersuit', 'suit'), slot('core', 'core'), slot('legs', 'legs')],
        stats: stats,
      );
      expect((s.temperature!.min, s.temperature!.max), (-31, 61));
      expect(s.temperature!.limitedBy, ['legs'], reason: 'the undersuit is under the armor');
      expect(s.radiation!.capacity, 26000);
      expect(s.radiation!.limitedBy, isEmpty, reason: 'the pieces agree');

      final suitOnly = simulateGear(slots: [slot('undersuit', 'suit')], stats: stats);
      expect((suitOnly.temperature!.min, suitOnly.temperature!.max), (-30, 60));
      expect(suitOnly.temperature!.limitedBy, isEmpty);
    });

    test('a weapon with its attachments: multipliers multiply, the fitted magazine, the '
        "optic's zoom", () {
      final s = simulateGear(
        slots: [
          slot('wep_stocked_3', 'rifle', category: 'weapons'),
          slot('wep_stocked_3/magazine_attach', 'bigmag', category: 'weapons'),
          slot('wep_stocked_3/underbarrel_attach', 'laser', category: 'weapons'),
          slot('wep_stocked_3/barrel_attach', 'barrel', category: 'weapons'),
          slot('wep_stocked_3/optics_attach', 'scope', category: 'weapons'),
          slot('magazine_attach_1', 'bigmag', category: 'magazines'),
          slot('magazine_attach_2', null, category: 'magazines'),
        ],
        stats: stats,
      );
      final w = s.weapons.single;
      expect(w.itemId, 'rifle');
      expect(w.spreadMin, 0.16);
      expect(w.spreadMax, 4.43);
      expect(w.recoil, 0.7);
      expect(w.dps, 178.2);
      expect(w.alpha, 13.2);
      expect(w.rateOfFire, 810);
      expect(w.magazine, 60);
      expect((w.zoom, w.zoomMax), (2, 5));
      expect(w.projectileSpeed, 550);
      expect(s.spareMagazines, 1);
    });

    test('a bare weapon: its own numbers, no recoil or zoom', () {
      final w = simulateGear(slots: [slot('wep_sidearm', 'rifle', category: 'weapons')], stats: stats)
          .weapons
          .single;
      expect((w.spreadMin, w.spreadMax, w.magazine), (0.18, 5, 40));
      expect((w.recoil, w.zoom), (null, null));
    });
  });

  test('gearGroupOf: by port name, else by what it takes; null for what a pilot does not carry',
      () {
    expect(gearGroupOf(_port('utility_attach_1', const [PortFit('WeaponPersonal', 'Gadget')])),
        GearGroup.utility);
    expect(gearGroupOf(_port('oxyPen_attach_1', const [PortFit('FPS_Consumable')])), GearGroup.consumables);
    expect(gearGroupOf(_port('magAttach_3', const [PortFit('WeaponAttachment', 'Magazine')])), GearGroup.magazines,
        reason: 'a few pieces name their magazine pouches this way');
    expect(gearGroupOf(_port('odd_slot', const [PortFit('WeaponPersonal', 'Medium')])), GearGroup.weapons);
    expect(gearGroupOf(_port('radar', const [PortFit('FPS_Radar')])), isNull);
    expect(gearGroupOf(_port('backpack', const [PortFit('Char_Armor_Backpack')])), isNull);
  });
}
