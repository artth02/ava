import 'dart:convert';
import 'dart:io';

import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/data/lore/ingest/star_citizen_wiki_source.dart';
import 'package:ava/game/domain/lore/lore_attribute.dart';
import 'package:flutter_test/flutter_test.dart';

Map<Measure, MeasureValue> _measures(List<AttributeDraft> attributes) =>
    {for (final a in attributes) a.measure: a.value};

Map<String, dynamic> _fixture(String name) => jsonDecode(
      File('test/fixtures/lore/$name').readAsStringSync(),
    ) as Map<String, dynamic>;

Map<String, dynamic> _terminal(int id, String name, String place,
        {num? buy, num? rent}) =>
    {
      'price_buy': buy,
      'price_sell': null,
      'price_rent': rent,
      'terminal_id': id,
      'terminal_name': name,
      'starmap_location': {'name': place, 'slug': place.toLowerCase()},
    };

/// The live Avenger Titan's `uex_prices` (4.10), trimmed to what the parser
/// reads: sold at two terminals, rented at three.
final _titanPrices = {
  'purchase': [
    _terminal(791, "Teach's Ship Shop - Levski", 'Levski', buy: 1358280),
    _terminal(149, 'New Deal - Teasa Spaceport - Lorville', 'Lorville', buy: 1290370),
  ],
  'rental': [
    _terminal(789, "Teach's Rentals - Levski", 'Levski', rent: 27166),
    _terminal(151, 'Traveler Rentals - Riker Memorial Spaceport - Area 18', 'Area18', rent: 27166),
    _terminal(150, 'Traveler Rentals - August Dunlow Spaceport - Orison', 'Orison', rent: 27166),
  ],
};

void main() {
  group('parseItem reads each component kind\'s headline stats (live 4.10 values)', () {
    Map<Measure, MeasureValue> statsOf(Map<String, dynamic> extra) => _measures(parseItem({
          ..._fixture('panther_repeater_item.json'),
          'vehicle_weapon': null,
          ...extra,
        }, kind: 'utility')!
            .attributes);

    test('a shield: HP, regen and its own signature', () {
      final s = statsOf({
        'shield': {'max_health': 3000, 'regen_rate': 600},
        'emission': {'ir': 0, 'em_min': 383, 'em_max': 900},
      });
      expect(s[Measure.shieldHp], MeasureValue.number(3000));
      expect(s[Measure.shieldRegen], MeasureValue.number(600));
      expect(LoreAttribute.radarSignature.format(s), 'IR 0, EM 383-900');
    });

    test('a power plant, a cooler and a quantum drive', () {
      expect(statsOf({'power_plant': {'power_segment_generation': 17}})[Measure.powerOutput],
          MeasureValue.number(17));
      expect(statsOf({'cooler': {'coolant_segment_generation': 50}})[Measure.coolingRate],
          MeasureValue.number(50));
      final drive = statsOf({
        'quantum_drive': {
          'standard_jump': {'drive_speed': 161410900, 'spool_up_time': 4.4},
        },
      });
      expect(drive[Measure.quantumSpeed], MeasureValue.number(161410900));
      expect(drive[Measure.quantumSpool], MeasureValue.number(4.4));
    });

    test('a missile: damage, lock, speed, flight range, tracking said aloud', () {
      final m = statsOf({
        'missile': {
          'damage_total': 7400,
          'lock_time': 1.3,
          'lock_range_max': 25000,
          'speed': 686,
          'flight': {'range': 30870},
          'signal_type': 'CrossSection',
        },
      });
      expect(m[Measure.missileDamage], MeasureValue.number(7400));
      expect(m[Measure.lockTime], MeasureValue.number(1.3));
      expect(m[Measure.lockRange], MeasureValue.number(25000));
      expect(m[Measure.missileSpeed], MeasureValue.number(686));
      expect(m[Measure.range], MeasureValue.number(30870));
      expect(m[Measure.missileTracking], MeasureValue.text('cross-section'));
      expect(statsOf({
        'missile': {'signal_type': 'Mystery'},
      })[Measure.missileTracking], isNull, reason: 'an unknown signal is never guessed');
    });

    test('a gun: alpha damage and a magazine — none for a capacitor weapon', () {
      final gatling = statsOf({
        'vehicle_weapon': {'damage_per_shot': 102.5, 'capacity': 5004},
      });
      expect(gatling[Measure.alphaDamage], MeasureValue.number(102.5));
      expect(gatling[Measure.ammoCapacity], MeasureValue.number(5004));
      expect(statsOf({
        'vehicle_weapon': {'damage_per_shot': 36, 'capacity': 0},
      })[Measure.ammoCapacity], isNull);
    });
  });

  test('parseItem turns its row\'s uex_prices into terminals — items had no '
      'listing at all (real Panther rows)', () {
    final panther = parseItem({
      ..._fixture('panther_repeater_item.json'),
      'uex_prices': {
        'purchase': [
          _terminal(772, 'Ship Weapons - Pyro Gateway', 'Pyro Gateway', buy: 42715),
          _terminal(790, "Teach's Item Shop - Levski", 'Levski', buy: 42715),
        ],
      },
    }, kind: 'weaponGun')!;

    expect(panther.shops.map((s) => s.id), ['terminal-772', 'terminal-790']);
    expect(panther.inventory.map((i) => (i.itemId, i.priceBuy)),
        [('KLWE_LaserRepeater_S3', 42715.0), ('KLWE_LaserRepeater_S3', 42715.0)]);
  });

  test('parseItem reads a real Panther Repeater into an ItemDraft plus its '
      'stats', () {
    final parsed = parseItem(_fixture('panther_repeater_item.json'), kind: 'weaponGun');

    expect(parsed, isNotNull);
    final item = parsed!.item;
    expect(item.id, 'KLWE_LaserRepeater_S3');
    expect(item.name, 'CF-337 Panther Repeater');
    expect(item.nameNorm, 'cf 337 panther repeater');
    expect(item.family, 'KLWE:WeaponGun:LaserRepeater');
    expect(item.kind, 'weaponGun');
    expect(item.size, 3);
    expect(item.grade, 'A');
    expect(item.manufacturerId, 'KLWE');
    expect(item.description, contains('fire-and-forget'));
    expect(parsed.attributes.map((a) => a.entityKind).toSet(), {EntityKind.item});
    expect(parsed.attributes.map((a) => a.entityId).toSet(), {'KLWE_LaserRepeater_S3'});
    final stats = _measures(parsed.attributes);
    expect(stats[Measure.dps], MeasureValue.number(545.6));
    expect(stats[Measure.rateOfFire], MeasureValue.number(750));
  });

  test('parseItem returns null for a debug/stub entry with no real '
      'description — the RADR_Default/RADR_S02_Fake pattern found live',
      () {
    expect(
      parseItem({
        'class_name': 'RADR_Default',
        'name': 'Radar',
        'type': 'Radar',
        'sub_type': 'MidRangeRadar',
        'description': '',
      }, kind: 'utility'),
      isNull,
    );
    expect(
      parseItem({
        'class_name': 'RADR_S02_Fake',
        'name': 'Radar',
        'type': 'Radar',
        'description': {'en_EN': '<= PLACEHOLDER =>'},
      }, kind: 'utility'),
      isNull,
    );
  });

  group('parseVehicle', () {
    late ({
      ShipDraft ship,
      List<ShipLoadoutDraft> loadout,
      List<AttributeDraft> attributes,
      List<ShopDraft> shops,
      List<ShopInventoryDraft> inventory,
    }) parsed;

    setUpAll(() {
      parsed = parseVehicle(_fixture('gladius_vehicle.json'));
    });

    test('reads the ship facts', () {
      final ship = parsed.ship;
      expect(ship.id, 'AEGS_Gladius');
      expect(ship.name, 'Gladius');
      expect(ship.nameNorm, 'gladius');
      expect(ship.manufacturerId, 'AEGS');
      expect(ship.role, isNotEmpty);
      final stats = _measures(parsed.attributes);
      expect(stats[Measure.crewMin], MeasureValue.number(1));
      expect(stats[Measure.crewMax], MeasureValue.number(1));
      expect(ship.description, contains('Gladius'));
    });

    test('mass is the ship as flown: mass_total (hull + stock loadout)', () {
      expect(_measures(parsed.attributes)[Measure.mass], MeasureValue.number(55646));
    });

    test('flight and ops: boost, agility, fuel, quantum range and spool, armor, '
        'claim time, shield regen (live Gladius values)', () {
      final base = _fixture('gladius_vehicle.json');
      final gladius = parseVehicle({
        ...base,
        'speed': {...(base['speed'] as Map), 'boost_forward': 520},
        'agility': {'pitch': 68, 'yaw': 52, 'roll': 200},
        'fuel': {'capacity': 1.6},
        'quantum': {
          ...(base['quantum'] as Map? ?? const {}),
          'quantum_fuel_capacity': 0.6,
          'quantum_range': 32223415682,
          'quantum_spool_time': 4.4,
        },
        'armor': {'health': 3300},
        'insurance': {'claim_time': 5.83},
        'shield': {'regeneration': 1204},
      });
      final s = _measures(gladius.attributes);
      expect(s[Measure.speedBoost], MeasureValue.number(520));
      expect(LoreAttribute.agility.format(s), 'pitch 68, yaw 52, roll 200 °/s');
      expect(s[Measure.hydrogenFuel], MeasureValue.number(1.6));
      expect(s[Measure.quantumFuel], MeasureValue.number(0.6));
      expect(LoreAttribute.quantumRange.format(s), '32.2 Gm');
      expect(s[Measure.quantumSpool], MeasureValue.number(4.4));
      expect(s[Measure.armorHp], MeasureValue.number(3300));
      expect(s[Measure.insuranceClaim], MeasureValue.number(5.83));
      expect(s[Measure.shieldRegen], MeasureValue.number(1204));
    });

    test('where it is sold and rented: uex_prices purchase[] and rental[], one '
        'row per terminal (real Avenger Titan rows)', () {
      final titan = parseVehicle({..._fixture('gladius_vehicle.json'), 'uex_prices': _titanPrices});
      final byShop = {for (final i in titan.inventory) i.shopId: i};

      expect(titan.shops.map((s) => s.id).toSet(), byShop.keys.toSet());
      expect(byShop, hasLength(5));
      expect(byShop['terminal-149']!.priceBuy, 1290370.0);
      expect(byShop['terminal-149']!.priceRent, isNull);
      expect(byShop['terminal-789']!.priceRent, 27166.0);
      expect(byShop['terminal-789']!.priceBuy, isNull);
      expect(titan.inventory.every((i) => i.itemId == 'AEGS_Gladius'), isTrue);
      expect(titan.shops.firstWhere((s) => s.id == 'terminal-151').name,
          'Traveler Rentals - Riker Memorial Spaceport - Area 18');
    });

    test('a terminal that both sells and rents it keeps both prices in one row', () {
      final both = parseVehicle({
        ..._fixture('gladius_vehicle.json'),
        'uex_prices': {
          'purchase': [
            {'terminal_id': 791, 'terminal_name': 'Teach\'s', 'price_buy': 1358280},
          ],
          'rental': [
            {'terminal_id': 791, 'terminal_name': 'Teach\'s', 'price_rent': 27166},
          ],
        },
      });
      expect(both.inventory.single.priceBuy, 1358280.0);
      expect(both.inventory.single.priceRent, 27166.0);
      expect(both.shops, hasLength(1));
    });

    test('picks up radar signature/cross-section from the vehicle detail '
        'response as measures', () {
      final stats = _measures(parsed.attributes);
      expect(stats[Measure.emissionIr], MeasureValue.number(8711));
      expect(stats[Measure.emissionEmIdle], MeasureValue.number(22078));
      expect(stats[Measure.emissionEmMax], MeasureValue.number(40520));
      expect(stats[Measure.crossSectionLength], MeasureValue.number(6923));
      expect(stats[Measure.crossSectionWidth], MeasureValue.number(1731));
      expect(stats[Measure.crossSectionHeight], MeasureValue.number(8654));
    });

    test('counts the gun hardpoint from category_label, not the equipped '
        'item (a mount, not the gun itself)', () {
      expect(parsed.ship.hardpointSummary, '1x S3 weapon');
    });

    test('resolves the actual gun nested inside the gimbal mount, not the '
        'mount itself', () {
      final loadout = parsed.loadout;
      final itemIds = loadout.map((l) => l.itemId).toList();
      expect(itemIds, contains('KLWE_LaserRepeater_S3'));
      expect(itemIds, isNot(contains('Mount_Gimbal_S3')),
          reason: 'the generic mount is not lore-interesting on its own');
      final gun = loadout.firstWhere((l) => l.itemId == 'KLWE_LaserRepeater_S3');
      expect(gun.port, 'hardpoint_gun_left_wing/hardpoint_class_2');
    });

    test('resolves the missiles nested inside the missile rack, and the '
        'rack itself', () {
      final loadout = parsed.loadout;
      final itemIds = loadout.map((l) => l.itemId).toList();
      expect(itemIds, contains('MRCK_S03_BEHR_Dual_S02'));
      expect(itemIds.where((id) => id == 'MISL_S02_IR_FSKI_Ignite'), hasLength(2));
    });

    test('a decoy seat-access port contributes nothing', () {
      final loadout = parsed.loadout;
      expect(loadout.any((l) => l.itemId == 'AEGS_Gladius_SCItem_SeatAccess'), isFalse);
    });
  });

  group('parseCommodity', () {
    late ({dynamic commodity, dynamic shops, dynamic inventory}) parsed;

    setUpAll(() {
      parsed = parseCommodity(_fixture('agricium_commodity.json'));
    });

    test('reads the commodity facts', () {
      expect(parsed.commodity.id, 'Agricium');
      expect(parsed.commodity.name, 'Agricium');
      expect(parsed.commodity.kind, 'trade');
      expect(parsed.commodity.description, contains('silvery metal'));
    });

    test('turns uex_prices into shops with buy/sell split, 0 dropped as '
        'null, never both null', () {
      final shops = parsed.shops as List;
      final inventory = parsed.inventory as List;
      expect(shops, hasLength(2));
      expect(inventory, hasLength(2));

      final stantonGateway =
          inventory.firstWhere((i) => i.shopId == 'terminal-802');
      expect(stantonGateway.priceBuy, isNull);
      expect(stantonGateway.priceSell, 9700.0);

      final levski = inventory.firstWhere((i) => i.shopId == 'terminal-778');
      expect(levski.priceBuy, 8379.0);
      expect(levski.priceSell, isNull);
    });
  });

  group('resolveShopLocations', () {
    test('a terminal keeps its starmap place until resolved', () {
      final shop = parseCommodity(_fixture('agricium_commodity.json'))
          .shops
          .firstWhere((s) => s.id == 'terminal-802');
      expect(shop.locationId, isNull);
      expect(shop.place!.name, 'Stanton Gateway');
      expect(shop.place!.parentName, 'Nyx');
    });

    test('reuses a known location by name, else adds a station under its '
        'parent system, one per place', () {
      final parsed = parseCommodity(_fixture('agricium_commodity.json'));
      final draft = CorpusDraft(
        locations: const [
          LocationDraft(id: 'NYX', name: 'Nyx', nameNorm: 'nyx', kind: 'system'),
          LocationDraft(
              id: 'strata_levski', name: 'Levski', nameNorm: 'levski', kind: 'station'),
        ],
        shops: [
          ...parsed.shops,
          // A second terminal at the same station ("Admin" + commodity desk).
          const ShopDraft(
            id: 'terminal-900',
            name: 'Stanton Gateway Cargo',
            place: StarmapPlace(key: 'stanton-gateway', name: 'Stanton Gateway'),
          ),
          const ShopDraft(id: 'terminal-901', name: 'Nowhere'),
        ],
      );

      final result = resolveShopLocations(draft);

      final byId = {for (final s in draft.shops) s.id: s.locationId};
      expect(byId['terminal-778'], 'strata_levski');
      expect(byId['terminal-802'], 'starmap_stanton-gateway');
      expect(byId['terminal-900'], 'starmap_stanton-gateway');
      expect(byId['terminal-901'], isNull);
      final gateway = draft.locations.singleWhere((l) => l.id == 'starmap_stanton-gateway');
      expect(gateway.kind, 'station');
      expect(gateway.parentId, 'NYX');
      expect(result.added, 1);
      expect(result.unplaced, 1);
    });

    test('a Lagrange station hangs under its L-point, not the system the API names', () {
      final draft = CorpusDraft(
        locations: const [
          LocationDraft(id: 'STANTON', name: 'Stanton', nameNorm: 'stanton', kind: 'system'),
          LocationDraft(
              id: 'strata_hur-l1', name: 'HUR-L1', nameNorm: 'hur l1', kind: 'lagrange', parentId: 'strata_hur'),
          LocationDraft(id: 'strata_cru', name: 'Crusader', nameNorm: 'crusader', kind: 'planet', parentId: 'STANTON'),
        ],
        shops: const [
          // Live starmap_location rows (4.10).
          ShopDraft(
            id: 'terminal-1',
            name: 'Admin - HUR-L1',
            place: StarmapPlace(
                key: 'hur-l1-green-glade-station',
                name: 'HUR-L1 Green Glade Station',
                parentName: 'Stanton',
                systemName: 'Stanton'),
          ),
          ShopDraft(
            id: 'terminal-2',
            name: 'Orison',
            place: StarmapPlace(key: 'orison', name: 'Orison', parentName: 'Crusader', systemName: 'Stanton'),
          ),
        ],
      );

      resolveShopLocations(draft);

      final parent = {for (final l in draft.locations) l.name: l.parentId};
      expect(parent['HUR-L1 Green Glade Station'], 'strata_hur-l1');
      expect(parent['Orison'], 'strata_cru', reason: 'a named parent that is a planet stays');
    });
  });

  test('parseStarSystem reads the system facts and its multilingual prose',
      () {
    final loc = parseStarSystem(_fixture('tamsa_starsystem.json'));
    expect(loc.id, 'TAMSA');
    expect(loc.name, 'Tamsa');
    expect(loc.kind, 'system');
    expect(loc.description, contains('black hole'));
  });

  group('parseGalactapediaEntry', () {
    late List<Map<String, dynamic>> entries;

    setUpAll(() {
      entries = (jsonDecode(File('test/fixtures/lore/galactapedia_entries.json')
              .readAsStringSync()) as List)
          .cast<Map<String, dynamic>>();
    });

    test('a real entry becomes a prose chunk with markdown links stripped',
        () {
      final chunk = parseGalactapediaEntry(entries[0]);
      expect(chunk, isNotNull);
      expect(chunk!.kind, 'prose');
      expect(chunk.title, 'Claw Salamanders');
      expect(chunk.body, contains('Nyx system'));
      expect(chunk.body, isNot(contains('](')));
      expect(chunk.license, 'CC-BY-SA-4.0');
    });

    test('a "pending review" stub is skipped', () {
      expect(parseGalactapediaEntry(entries[1]), isNull);
    });
  });
}
