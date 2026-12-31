import 'dart:convert';
import 'dart:io';

import 'package:ava/game/data/lore/ingest/corpus_manifest.dart';
import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/data/lore/ingest/field_log.dart';
import 'package:ava/game/data/lore/ingest/star_citizen_wiki_source.dart';
import 'package:ava/game/domain/lore/lore_attribute.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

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
      ImageDraft? image,
      List<PortDraft> ports,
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

    test('outer dimensions in metres; a zero is the API having none', () {
      final sized = _measures(parseVehicle({
        ..._fixture('gladius_vehicle.json'),
        'dimension': {'length': 21, 'width': 17.5, 'height': 0},
      }).attributes);
      expect(sized[Measure.length], MeasureValue.number(21));
      expect(sized[Measure.width], MeasureValue.number(17.5));
      expect(sized[Measure.height], isNull);
    });

    test('ports: every port with its path, parent, sizes, what fits and what it holds', () {
      final byPath = {for (final p in parsed.ports) p.path: p};
      final mount = byPath['hardpoint_gun_left_wing']!;
      expect(mount.ownerKind, EntityKind.ship);
      expect(mount.ownerId, 'AEGS_Gladius');
      expect(mount.parentPath, isNull);
      expect((mount.minSize, mount.maxSize), (3, 3));
      expect(mount.editable, isTrue);
      expect(mount.stockItemId, 'Mount_Gimbal_S3');
      expect(mount.types.map((t) => '${t.type}.${t.subType}'),
          ['Turret.Gun', 'Turret.GunTurret', 'WeaponGun.Gun']);
      final gun = byPath['hardpoint_gun_left_wing/hardpoint_class_2']!;
      expect(gun.parentPath, 'hardpoint_gun_left_wing');
      expect(gun.stockItemId, 'KLWE_LaserRepeater_S3');
    });

    test('stock totals the API computes for the pilot (live Gladius values)', () {
      final s = _measures(parseVehicle({
        ..._fixture('gladius_vehicle.json'),
        'weaponry': {'pilot_dps': 1944.5, 'pilot_sustained_dps': 1186.9, 'pilot_alpha': 119.4},
        'power': {
          'generation_segments': 16,
          'used_segments_shields': 24.1,
          'used_segments_quantum': 18.1,
        },
        'cooling': {
          'generation_segments': 68,
          'used_segments_shields': 36.1,
          'used_segments_quantum': 30.1,
        },
        'signature': {'em_shields': 22078, 'em_quantum': 40520, 'ir_shields': 8711, 'ir_quantum': 7263},
        'power_pools': {
          'Shield': {'type': null, 'item_type': 'Shield', 'size': 2},
          'WeaponGun': {'type': null, 'item_type': 'WeaponGun', 'size': 4},
          'TowingBeam': {'type': null, 'item_type': 'TowingBeam', 'size': -1},
        },
      }).attributes);
      expect(s[Measure.weaponPool], MeasureValue.number(4));
      expect(s[Measure.shieldsMax], MeasureValue.number(2));
      expect(LoreAttribute.dps.format(s), '1,944.5 DPS (1,186.9 sustained)');
      expect(s[Measure.alphaDamage], MeasureValue.number(119.4));
      expect(s[Measure.powerSegments], MeasureValue.number(16));
      expect(s[Measure.powerUsedShields], MeasureValue.number(24.1));
      expect(s[Measure.coolingUsedQuantum], MeasureValue.number(30.1));
      expect(s[Measure.emShields], MeasureValue.number(22078));
      expect(s[Measure.irQuantum], MeasureValue.number(7263));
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
    late ({dynamic commodity, dynamic shops, dynamic inventory, ImageDraft? image}) parsed;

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
      expect(chunk.license, kLicenseCigText);
    });

    test('a "pending review" stub is skipped', () {
      expect(parseGalactapediaEntry(entries[1]), isNull);
    });
  });

  group('images', () {
    // The live `images` shape (api.star-citizen.wiki, checked 2026-09-26).
    Map<String, dynamic> image(String file, {String scheme = 'https'}) => {
          'source': 'starcitizen.tools',
          'original_url': '$scheme://media.starcitizen.tools/a/ac/$file?5r4r2',
          'thumbnail_url':
              '$scheme://media.starcitizen.tools/thumb/a/ac/$file/600px-$file.webp?5r4r2',
          'original_width': 2800,
          'original_height': 1575,
          'thumbnail_width': 600,
          'thumbnail_height': 338,
        };

    test('an item keeps its first picture: link, thumbnail, size and host', () {
      final parsed = parseItem({
        ..._fixture('panther_repeater_item.json'),
        'images': [image('Panther.png'), image('Second.png')],
      }, kind: 'weaponGun')!;

      final i = parsed.image!;
      expect(i.entityKind, EntityKind.item);
      expect(i.entityId, parsed.item.id);
      expect(i.url, 'https://media.starcitizen.tools/a/ac/Panther.png?5r4r2');
      expect(i.thumbnailUrl, contains('600px-Panther.png.webp'));
      expect((i.width, i.height), (2800, 1575));
      expect(i.source, 'starcitizen.tools');
    });

    test('a ship and a commodity keep theirs too', () {
      final ship = parseVehicle(
          {..._fixture('gladius_vehicle.json'), 'images': [image('Gladius.jpg')]});
      expect(ship.image!.entityKind, EntityKind.ship);
      expect(ship.image!.entityId, ship.ship.id);

      final commodity = parseCommodity(
          {..._fixture('agricium_commodity.json'), 'images': [image('Agricium.jpg')]});
      expect(commodity.image!.entityKind, EntityKind.commodity);
      expect(commodity.image!.entityId, 'Agricium');
    });

    test('no images, an empty list, or only non-https links: no picture', () {
      final base = _fixture('panther_repeater_item.json');
      expect(parseItem(base, kind: 'weaponGun')!.image, isNull);
      expect(parseItem({...base, 'images': []}, kind: 'weaponGun')!.image, isNull);
      expect(
          parseItem({...base, 'images': [image('x.png', scheme: 'http')]}, kind: 'weaponGun')!
              .image,
          isNull);
      // A bad first entry doesn't hide a good second one.
      expect(
          parseItem({
            ...base,
            'images': [image('x.png', scheme: 'http'), image('y.png')],
          }, kind: 'weaponGun')!
              .image!
              .url,
          contains('y.png'));
    });

    test('ImageDraft refuses a link that is not absolute https', () {
      ImageDraft draft(String url, {String? thumbnail}) => ImageDraft(
          entityKind: EntityKind.item, entityId: 'x', url: url,
          thumbnailUrl: thumbnail, source: 'starcitizen.tools');
      expect(() => draft('http://media.starcitizen.tools/a.png'), throwsArgumentError);
      expect(() => draft('/a/ac/a.png'), throwsArgumentError);
      expect(() => draft('https://media.starcitizen.tools/a.png', thumbnail: 'thumb.webp'),
          throwsArgumentError);
      expect(draft('https://media.starcitizen.tools/a.png').url, startsWith('https://'));
    });
  });

  group('blueprints', () {
    test('a blueprint row: what it makes, craft time, start availability, ingredients', () {
      final parsed = parseBlueprint(_fixture('killshot_blueprint.json'));
      final b = parsed.blueprint;
      expect(b.id, 'e3097998-28ef-48ad-a220-2ddaa1a85ce3');
      expect(b.name, 'Killshot Rifle');
      expect(b.nameNorm, 'killshot rifle');
      expect(b.outputClass, 'none_rifle_multi_01');
      expect(b.outputType, 'FPS Weapon');
      expect(b.grade, '1');
      expect(b.craftSeconds, 150);
      expect(b.defaultAvailable, isFalse);
      expect(b.outputItemId, isNull); // joined later
      final iron = parsed.ingredients.firstWhere((i) => i.name == 'Iron');
      expect((iron.kind, iron.quantityScu, iron.quantity), ('resource', 0.06, null));
      expect(parsed.ingredients.every((i) => i.blueprintId == b.id), isTrue);
    });

    test('a row with no output name is named by its key', () {
      final json = {..._fixture('killshot_blueprint.json'), 'output_name': null};
      expect(parseBlueprint(json).blueprint.name, 'BP_CRAFT_none_rifle_multi_01');
    });

    test('an ingredient is SCU of a resource or a count of an item, never both', () {
      expect(
          () => BlueprintIngredientDraft(
              blueprintId: 'b', name: 'Iron', kind: 'resource', quantity: 1, quantityScu: 0.1),
          throwsArgumentError);
      expect(() => BlueprintIngredientDraft(blueprintId: 'b', name: 'Iron', kind: 'resource'),
          throwsArgumentError);
    });

    test('a mission detail: the mission and a drop per blueprint of each reward pool', () {
      final parsed = parseMissionDrops(_fixture('challenging_contract_mission.json'));
      expect(parsed.mission.title, 'A Challenging Contract');
      expect(parsed.mission.giver, 'Vaughn');
      expect(parsed.mission.illegal, isTrue);
      expect(parsed.drops, hasLength(12));
      // Named by the blueprint's own uuid (the link's tail), not the item's.
      final killshot =
          parsed.drops.singleWhere((d) => d.blueprintId == 'e3097998-28ef-48ad-a220-2ddaa1a85ce3');
      expect(killshot.missionId, parsed.mission.id);
      expect(killshot.dropChance, 1.0);
      expect(killshot.poolSize, 12);
      expect(killshot.poolId, '67a07f1a-ca8c-400d-984a-6088ecd3b482');
    });

    test('what the game fills in later is said in words, and is never a giver', () {
      final log = FieldLog();
      MissionDraft mission(String title, [String? giver]) =>
          parseMissionDrops({'uuid': 'm', 'title': title, 'mission_giver': giver}, fields: log).mission;
      expect(mission('Guard [Location] From Rivals').title, 'Guard a location From Rivals');
      expect(mission('[TargetName|Last] needs stomping').title, 'A target needs stomping');
      expect(mission('REFUEL REQUEST: [Ship]').title, 'REFUEL REQUEST: a ship');
      expect(mission('[Contractor|RecoverItemTitle]').title, 'Untitled contract');
      expect(mission('[EVENT] Jumptown').title, '[EVENT] Jumptown', reason: 'not every bracket is a blank');
      expect(mission('A Challenging Contract', 'Vaughn').giver, 'Vaughn');
      expect(log.unreadable, isEmpty);
      expect(mission('Salvage', '~mission(Contractor|SalvageContractorFrom)').giver, isNull);
      expect(log.unreadable.keys, ['mission.mission_giver']);
    });

    test('a blueprint points at the item it makes, by class name, any case', () {
      final draft = CorpusDraft(
        items: const [
          ItemDraft(
            id: 'AMRS_LaserCannon_S1', name: 'Omnisky III Cannon', nameNorm: 'omnisky iii cannon',
            family: 'AMRS:WeaponGun:LaserCannon', kind: 'weaponGun', type: 'WeaponGun',
            description: 'A cannon.',
          ),
        ],
        blueprints: const [
          BlueprintDraft(
              id: 'b1', name: 'Omnisky III Cannon', nameNorm: 'omnisky iii cannon',
              outputClass: 'amrs_lasercannon_s1', outputType: 'Weapon Gun', defaultAvailable: false),
          BlueprintDraft(
              id: 'b2', name: 'Killshot Rifle', nameNorm: 'killshot rifle',
              outputClass: 'none_rifle_multi_01', outputType: 'FPS Weapon', defaultAvailable: false),
        ],
      );
      final join = joinBlueprintOutputs(draft);
      expect((join.joined, join.standAlone), (1, 1));
      expect(draft.blueprints.map((b) => b.outputItemId), ['AMRS_LaserCannon_S1', null]);
    });
  });

  group('client', () {
    test('a busy API (503, 429) is retried, then answers', () async {
      var calls = 0;
      final waits = <(int, Duration?)>[];
      final client = StarCitizenWikiClient(
        pacing: Duration.zero,
        onBusy: (_, status, wait) => waits.add((status, wait)),
        client: MockClient((_) async {
          calls++;
          return calls < 3
              ? http.Response('busy', calls == 1 ? 503 : 429)
              : http.Response(jsonEncode({'data': {'uuid': 'm1'}}), 200);
        }),
        retryDelays: const [Duration.zero, Duration.zero, Duration.zero],
      );
      expect((await client.fetchVehicleDetail('m1'))['uuid'], 'm1');
      expect(calls, 3);
      expect(client.requests, 3);
      expect(waits, [(503, Duration.zero), (429, Duration.zero)]);
    });

    test('every request names the game version it was pinned to, but for what has none; items page in a '
        'fixed order', () async {
      final asked = <String, Map<String, String>>{};
      final client = StarCitizenWikiClient(
        pacing: Duration.zero,
        gameVersion: '4.10.3-LIVE.1',
        client: MockClient((req) async {
          asked[req.url.pathSegments.sublist(1).join('/')] = req.url.queryParameters;
          return http.Response(jsonEncode({'data': req.url.path.endsWith('gladius') ? <String, dynamic>{} : <Object>[]}), 200);
        }),
      );
      await client.fetchAllItems();
      await client.fetchVehicleDetail('gladius');
      await client.fetchLocations();
      await client.fetchStarSystems();
      await client.fetchGalactapedia();
      for (final path in ['items', 'vehicles/gladius', 'locations']) {
        expect(asked[path]!['version'], '4.10.3-LIVE.1', reason: path);
      }
      for (final path in ['starsystems', 'galactapedia']) {
        expect(asked[path]!.containsKey('version'), isFalse, reason: path);
      }
      expect(asked['items']!['sort'], 'class_name', reason: 'the default order skips items that share a name');
    });

    group('a list whose rows shift between pages', () {
      (StarCitizenWikiClient, FieldLog, List<String>) wiki(List<List<String>> Function(String size) pages, {int? total}) {
        final asked = <String>[];
        final fields = FieldLog();
        final client = StarCitizenWikiClient(
          pacing: Duration.zero,
          fields: fields,
          client: MockClient((req) async {
            final q = req.url.queryParameters;
            asked.add('${q['page[size]']}/${q['page[number]']}');
            final all = pages(q['page[size]']!);
            return http.Response(
                jsonEncode({
                  'data': [for (final id in all[int.parse(q['page[number]']!) - 1]) {'uuid': id, 'title': 'Guard'}],
                  'meta': {'last_page': all.length, 'total': ?total},
                }),
                200);
          }),
        );
        return (client, fields, asked);
      }

      test('is read again in pages of another size until it is whole, each row once', () async {
        final (client, fields, asked) = wiki(
            (size) => size == '200' ? [['a', 'b'], ['b', 'd']] : [['a', 'b', 'c'], ['d']], total: 4);
        final rows = await client.fetchBlueprintMissions();
        expect([for (final r in rows) r['uuid']]..sort(), ['a', 'b', 'c', 'd']);
        expect(asked, ['200/1', '200/2', '170/1', '170/2']);
        expect(fields.unreadable, isEmpty);
      });

      test('that stays short keeps what came and says how many never did', () async {
        final (client, fields, asked) = wiki((_) => [['a', 'b'], ['b', 'd']], total: 4);
        expect(await client.fetchBlueprintMissions(), hasLength(3));
        expect(asked, hasLength(6), reason: 'three readings, then it goes on');
        final short = fields.unreadable['list.missions']!;
        expect((short.read, short.unreadable, short.examples.single), (3, 1, '1 never came'));
      });

      test('that is whole is asked for once, as is one with no total', () async {
        final (whole, _, asked) = wiki((_) => [['a', 'b'], ['c']], total: 3);
        expect(await whole.fetchBlueprintMissions(), hasLength(3));
        expect(asked, ['200/1', '200/2']);
        final (untold, fields, askedToo) = wiki((_) => [['a'], ['a']]);
        expect(await untold.fetchBlueprintMissions(), hasLength(1));
        expect(askedToo, ['200/1', '200/2']);
        expect(fields.unreadable, isEmpty);
      });
    });

    test('never faster than its pace, whatever is asked; a cache hit costs no wait', () async {
      final dir = Directory.systemTemp.createTempSync('ava_wiki_pace');
      addTearDown(() => dir.deleteSync(recursive: true));
      final clock = Stopwatch()..start();
      final at = <Duration>[];
      final client = StarCitizenWikiClient(
        pacing: const Duration(milliseconds: 60),
        cacheDir: dir,
        client: MockClient((req) async {
          at.add(clock.elapsed);
          return http.Response(jsonEncode({'data': {'uuid': req.url.pathSegments.last}}), 200);
        }),
      );
      await client.fetchVehicleDetail('a');
      await client.fetchVehicleDetail('b');
      await client.fetchVehicleDetail('c');
      for (var i = 1; i < at.length; i++) {
        expect((at[i] - at[i - 1]).inMilliseconds, greaterThanOrEqualTo(55));
      }
      for (var i = 0; i < 50; i++) {
        await client.fetchVehicleDetail('a');
      }
      expect(client.requests, 3);
      expect(dir.listSync().where((f) => f.path.endsWith('.part')), isEmpty);
    });

    test('still busy after every retry, or any other error: the build fails loud', () async {
      var calls = 0;
      Duration? lastWait = const Duration(days: 1);
      final busy = StarCitizenWikiClient(
        pacing: Duration.zero,
        onBusy: (_, _, wait) => lastWait = wait,
        client: MockClient((_) async {
          calls++;
          return http.Response('busy', 503);
        }),
        retryDelays: const [Duration.zero, Duration.zero],
      );
      await expectLater(busy.fetchVehicleDetail('m1'), throwsA(isA<HttpException>()));
      expect(calls, 3);
      expect(lastWait, isNull, reason: 'giving up is said too');

      calls = 0;
      final missing = StarCitizenWikiClient(
        client: MockClient((_) async {
          calls++;
          return http.Response('no', 404);
        }),
        retryDelays: const [Duration.zero],
      );
      await expectLater(missing.fetchVehicleDetail('m1'), throwsA(isA<HttpException>()));
      expect(calls, 1); // not retried
    });

    test('with a cache folder, a request made before is read back from disk', () async {
      final dir = Directory.systemTemp.createTempSync('ava_wiki_cache');
      addTearDown(() => dir.deleteSync(recursive: true));
      var calls = 0;
      StarCitizenWikiClient cached() => StarCitizenWikiClient(
            client: MockClient((_) async {
              calls++;
              return http.Response(jsonEncode({'data': {'uuid': 'm1'}}), 200);
            }),
            cacheDir: dir,
          );
      expect((await cached().fetchVehicleDetail('m1'))['uuid'], 'm1');
      expect((await cached().fetchVehicleDetail('m1'))['uuid'], 'm1');
      expect(calls, 1);
    });
  });

  group('every item type (the full /items list, 2026-09-28)', () {
    Map<String, dynamic> row(Map<String, dynamic> extra) => {
          'uuid': 'u-${extra['class_name']}',
          'name': extra['class_name'],
          'description': {'en_EN': 'Real flavor text.'},
          'is_base_variant': true,
          ...extra,
        };

    test('each API type has a kind; Char_* and Flair_* by prefix; unknown ones none', () {
      expect(itemKindOf('WeaponPersonal'), 'fpsWeapon');
      expect(itemKindOf('Char_Armor_Helmet'), 'armor');
      expect(itemKindOf('Char_Clothing_Torso_1'), 'clothing');
      expect(itemKindOf('Flair_Cockpit'), 'flair');
      expect(itemKindOf('FlightController'), 'component');
      expect(itemKindOf('Paints'), 'paint');
      expect(itemKindOf('Food'), 'consumable');
      expect(itemKindOf('SomethingNew'), isNull);
      expect(kSkippedItemTypes, contains('Cargo'));
    });

    test('a personal weapon: its line names the family, its first mode the DPS '
        '(live A03 Akuma Sniper Rifle)', () {
      final rifle = parseItem(
          row({
            'class_name': 'gmni_sniper_ballistic_01',
            'name': 'A03 Akuma Sniper Rifle',
            'type': 'WeaponPersonal',
            'sub_type': 'Medium',
            'manufacturer': {'code': 'GMNI', 'name': 'Gemini'},
            'personal_weapon': {
              'type': 'Sniper Rifle',
              'capacity': 15,
              'range': 1600,
              'damage_per_shot': 42.5,
              'rpm': 225,
              'modes': [
                {'damage_per_second': 159.4},
              ],
            },
          }),
          kind: 'fpsWeapon')!;
      expect(rifle.item.family, 'GMNI:WeaponPersonal:SniperRifle');
      final s = _measures(rifle.attributes);
      expect(s[Measure.dps], MeasureValue.number(159.4));
      expect(s[Measure.rateOfFire], MeasureValue.number(225));
      expect(s[Measure.range], MeasureValue.number(1600));
      expect(s[Measure.alphaDamage], MeasureValue.number(42.5));
      expect(s[Measure.ammoCapacity], MeasureValue.number(15));
    });

    test('armor: the temperatures it keeps its wearer alive in', () {
      final helmet = parseItem(
          row({
            'class_name': 'helmet_a23',
            'type': 'Char_Armor_Helmet',
            'temperature_resistance': {'min': -30, 'max': 60},
          }),
          kind: 'armor')!;
      expect(LoreAttribute.temperature.format(_measures(helmet.attributes)), '-30 to 60 °C');
    });

    test('a ship part: what it draws, its distortion limit and health (live AbsoluteZero)', () {
      final cooler = parseItem(
          row({
            'class_name': 'COOL_AbsoluteZero',
            'type': 'Cooler',
            'resource_network': {
              'states': [
                {
                  'name': 'Online',
                  'deltas': [
                    {'type': 'Conversion', 'resource': 'Power', 'rate': 3, 'generated_resource': 'Coolant'},
                  ],
                },
              ],
              'usage': {
                'power': {'min': 1, 'max': 3},
                'coolant': {'min': 0.7, 'max': 3},
              },
            },
            'distortion': {'max': 1800},
            'durability': {'health': 210},
          }),
          kind: 'cooler')!;
      final s = _measures(cooler.attributes);
      expect(s[Measure.powerDraw], MeasureValue.number(3));
      expect(s[Measure.powerDrawMin], MeasureValue.number(1));
      expect(s[Measure.coolantDraw], MeasureValue.number(3));
      expect(s[Measure.coolantDrawMin], MeasureValue.number(0.7));
      expect(s[Measure.distortionMax], MeasureValue.number(1800));
      expect(s[Measure.componentHealth], MeasureValue.number(210));
    });

    test('simulator data: a radar\'s draw range, a plant\'s EM per segment, armor signals, '
        'sustained DPS (live Gladius parts)', () {
      Map<Measure, MeasureValue> of(Map<String, dynamic> json, String kind) =>
          _measures(parseItem(row(json), kind: kind)!.attributes);
      final radar = of({
        'class_name': 'RADR_GRNP_S01_Ecouter',
        'type': 'Radar',
        'resource_network': {
          'states': [
            {
              'deltas': [
                {'type': 'Consumption', 'resource': 'Power', 'rate': 5},
                {'type': 'Consumption', 'resource': 'Coolant', 'rate': 0},
              ],
            },
          ],
          'usage': {
            'power': {'min': 2, 'max': 5},
            'coolant': {'min': 2, 'max': 5},
          },
        },
      }, 'radar');
      expect((radar[Measure.powerDraw], radar[Measure.coolantDraw], radar[Measure.coolantDrawMin]),
          (MeasureValue.number(5), MeasureValue.number(5), MeasureValue.number(2)));
      final plant = of({
        'class_name': 'POWR_AEGS_S01_Regulus_SCItem',
        'type': 'PowerPlant',
        'emission': {'ir': 0, 'em_min': 0, 'em_max': 7920, 'em_per_segment': 495},
        'resource_network': {
          'states': [
            {
              'power_ranges': [
                {'start': 0, 'modifier': 1},
              ],
            },
          ],
          'generation': {'power': 16, 'coolant': null},
        },
      }, 'powerPlant');
      expect(plant[Measure.emPerSegment], MeasureValue.number(495));
      expect(plant[Measure.powerGeneration], MeasureValue.number(16));
      expect(plant[Measure.powerRanges], isNull, reason: 'full power whatever the segments');
      final shield = of({
        'class_name': 'SHLD_GODI_S01_AllStop_SCItem',
        'type': 'Shield',
        'resource_network': {
          'states': [
            {
              'power_ranges': [
                {'start': 1, 'modifier': 0.7},
                {'start': 2, 'modifier': 0.85},
                {'start': 3, 'modifier': 1},
              ],
            },
          ],
        },
      }, 'shield');
      expect(shield[Measure.powerRanges], MeasureValue.text('1:0.7 2:0.85 3:1'));
      final armor = of({
        'class_name': 'ARMR_AEGS_Gladius',
        'type': 'Armor',
        'armor': {'signal_infrared': 1.13, 'signal_electromagnetic': 1.13, 'signal_cross_section': 1.13},
      }, 'other');
      expect((armor[Measure.signalEm], armor[Measure.signalIr], armor[Measure.signalCrossSection]),
          (MeasureValue.number(1.13), MeasureValue.number(1.13), MeasureValue.number(1.13)));
      final gun = of({
        'class_name': 'KLWE_LaserRepeater_S3',
        'type': 'WeaponGun',
        'vehicle_weapon': {
          'damage_per_shot': 43.7,
          'modes': [
            {'damage_per_second': 545.6},
          ],
          'damage': {'sustained_60s': 278.9, 'burst': 545.6},
        },
      }, 'weaponGun');
      expect((gun[Measure.dps], gun[Measure.dpsSustained], gun[Measure.alphaDamage]),
          (MeasureValue.number(545.6), MeasureValue.number(278.9), MeasureValue.number(43.7)));
    });

    test('no description: a ship part that draws power is kept unlisted, anything '
        'else is a stub', () {
      final blade = parseItem(
          row({
            'class_name': 'Controller_Flight_AEGS_Gladius',
            'type': 'FlightController',
            'description': null,
            'resource_network': {
              'usage': {
                'power': {'min': 1, 'max': 6},
              },
            },
          }),
          kind: 'component')!;
      expect(blade.item.listed, isFalse);
      expect(blade.image, isNull);
      expect(parseItem(row({'class_name': 'x', 'type': 'Misc', 'description': null}), kind: 'other'),
          isNull);
      expect(
          parseItem(
              row({
                'class_name': 'y',
                'type': 'Usable',
                'description': null,
                'resource_network': <String, dynamic>{},
              }),
              kind: 'other'),
          isNull);
    });

    test('a colour variant is marked; a maker with no code is named by its uuid', () {
      final jacket = parseItem(
          row({
            'class_name': 'jacket_blue',
            'type': 'Char_Clothing_Torso_1',
            'is_base_variant': false,
            'manufacturer': {'uuid': 'm-uuid', 'name': 'Lightning Bolt Co.'},
          }),
          kind: 'clothing')!;
      expect(jacket.item.baseVariant, isFalse);
      expect(jacket.item.manufacturerId, 'm-uuid');
      expect(manufacturerOf({'manufacturer': {'uuid': 'm-uuid', 'name': 'Lightning Bolt Co.'}}),
          (id: 'm-uuid', name: 'Lightning Bolt Co.'));
      expect(manufacturerOf({'manufacturer': {'uuid': 'm-uuid'}}), isNull);
    });

    test('a ship part that holds others brings its ports, naming what they hold by '
        'uuid; resolvePortStock turns the uuid into the item id', () {
      final mount = parseItem(
          row({
            'class_name': 'Mount_Gimbal_S3',
            'type': 'Turret',
            'ports': [
              {
                'name': 'hardpoint_class_2',
                'sizes': {'min': 3, 'max': 3},
                'editable': true,
                'compatible_types': [
                  {'type': 'WeaponGun', 'sub_types': ['Gun']},
                  {'type': 'WeaponGun', 'sub_types': ['Gun']},
                ],
                'equipped_item_uuid': 'u-KLWE_LaserRepeater_S3',
              },
              {'name': 'hardpoint_missing', 'editable': false, 'equipped_item_uuid': 'nobody'},
            ],
          }),
          kind: 'utility')!;
      final gun = parseItem(
          row({'class_name': 'KLWE_LaserRepeater_S3', 'type': 'WeaponGun'}),
          kind: 'weaponGun')!;
      final slot = mount.ports.first;
      expect(slot.ownerKind, EntityKind.item);
      expect(slot.ownerId, 'Mount_Gimbal_S3');
      expect(slot.path, 'hardpoint_class_2');
      expect(slot.maxSize, 3);
      expect(slot.types.map((t) => (t.type, t.subType)), [('WeaponGun', 'Gun')]);

      final draft = CorpusDraft(items: [mount.item, gun.item], ports: mount.ports);
      expect(resolvePortStock(draft), 1);
      expect(draft.ports.first.stockItemId, 'KLWE_LaserRepeater_S3');
      expect(draft.ports.last.stockItemId, isNull);

      // Clothing carries nothing a loadout reads.
      final shirt = parseItem(
          row({
            'class_name': 'shirt',
            'type': 'Char_Clothing_Torso_1',
            'ports': [
              {'name': 'flair', 'editable': true},
            ],
          }),
          kind: 'clothing')!;
      expect(shirt.ports, isEmpty);
    });

    test('personal armor: protection, g-force, radiation, pockets and the slots it carries '
        '(live TrueDef-Pro Core)', () {
      final core = parseItem(
          row({
            'class_name': 'vgl_armor_light_core_01_01_06',
            'type': 'Char_Armor_Torso',
            'sub_type': 'Light',
            'mass': 3,
            'clothing': {
              'damage_resistance_map': {
                'impact': 0.9,
                'physical': 0.8,
                'energy': 0.8,
                'thermal': 0.8,
                'stun': 0.7,
              },
            },
            'inventory': {'scu': 0.005},
            'radiation_resistance': {'maximum_radiation_capacity': 26000, 'radiation_dissipation_rate': 145.8},
            'temperature_resistance': {'min': -35, 'max': 65},
            'gforce_resistance': -0.125,
            'ports': [
              {
                'name': 'wep_stocked_3',
                'display_name': 'Weapon (Primary)',
                'sizes': {'min': 2, 'max': 5},
                'editable': true,
                'compatible_types': [
                  {'type': 'WeaponPersonal', 'sub_types': ['Medium', 'Large']},
                ],
              },
              {
                'name': 'magazine_attach_1',
                'sizes': {'min': 1, 'max': 1},
                'editable': true,
                'compatible_types': [
                  {'type': 'WeaponAttachment', 'sub_types': ['Magazine']},
                ],
              },
            ],
          }),
          kind: 'armor')!;
      final s = _measures(core.attributes);
      expect(s[Measure.damageReduction], MeasureValue.number(20));
      expect(s[Measure.stunReduction], MeasureValue.number(30));
      expect(s[Measure.gforceResistance], MeasureValue.number(-12.5));
      expect(s[Measure.radiationCapacity], MeasureValue.number(26000));
      expect(s[Measure.radiationScrub], MeasureValue.number(145.8));
      expect(s[Measure.carryCapacity], MeasureValue.number(5000));
      expect(core.ports.map((p) => p.path), ['wep_stocked_3', 'magazine_attach_1']);
      expect(core.ports.first.types.map((t) => (t.type, t.subType)),
          [('WeaponPersonal', 'Medium'), ('WeaponPersonal', 'Large')]);
    });

    test("a personal weapon's precision: spread, projectile speed, falloff; its "
        'attachment slots with the stock magazine (live P4-AR)', () {
      final rifle = parseItem(
          row({
            'class_name': 'behr_rifle_ballistic_01',
            'type': 'WeaponPersonal',
            'sub_type': 'Medium',
            'personal_weapon': {
              'type': 'Assault Rifle',
              'rpm': 810,
              'modes': [
                {'damage_per_second': 162},
              ],
              'spread': {'min': 0.18, 'max': 5, 'first_attack': 1.35, 'per_attack': 1.25, 'decay': 6.5},
              'ammunition': {
                'speed': 550,
                'damage_drop_min_distance': {'total': 40},
                'damage_drop_per_meter': {'total': 0.05},
              },
            },
            'ports': [
              {
                'name': 'magazine_attach',
                'sizes': {'min': 1, 'max': 1},
                'editable': true,
                'compatible_types': [
                  {'type': 'WeaponAttachment', 'sub_types': ['Magazine']},
                ],
                'equipped_item_uuid': 'u-behr_rifle_ballistic_01_mag',
              },
              {
                'name': 'optics_attach',
                'sizes': {'min': 1, 'max': 2},
                'editable': true,
                'compatible_types': [
                  {'type': 'WeaponAttachment', 'sub_types': ['IronSight']},
                ],
              },
            ],
          }),
          kind: 'fpsWeapon')!;
      final s = _measures(rifle.attributes);
      expect(s[Measure.spreadMin], MeasureValue.number(0.18));
      expect(s[Measure.spreadMax], MeasureValue.number(5));
      expect(s[Measure.spreadPerShot], MeasureValue.number(1.25));
      expect(s[Measure.spreadRecovery], MeasureValue.number(6.5));
      expect(s[Measure.projectileSpeed], MeasureValue.number(550));
      expect(s[Measure.falloffStart], MeasureValue.number(40));
      expect(rifle.ports.map((p) => p.path), ['magazine_attach', 'optics_attach']);
      expect(rifle.ports.first.stockItemUuid, 'u-behr_rifle_ballistic_01_mag');

      // An energy weapon that never loses damage has no falloff start.
      final laser = parseItem(
          row({
            'class_name': 'klwe_rifle_energy_01',
            'type': 'WeaponPersonal',
            'personal_weapon': {
              'ammunition': {
                'damage_drop_min_distance': {'total': 0},
                'damage_drop_per_meter': {'total': 0},
              },
            },
          }),
          kind: 'fpsWeapon')!;
      expect(_measures(laser.attributes)[Measure.falloffStart], isNull);
    });

    test("an attachment's modifiers, only those that change something; a magazine's "
        'rounds (live Emod Stabilizer1, Tracer Laser Pointer, TS-25 Basara)', () {
      Map<Measure, MeasureValue> of(Map<String, dynamic> json) =>
          _measures(parseItem(row(json), kind: 'attachment')!.attributes);
      final barrel = of({
        'class_name': 'barrel',
        'type': 'WeaponAttachment',
        'sub_type': 'Barrel',
        'weapon_modifier': {
          'recoil': {'multiplier': 0.7},
          'fire_rate_multiplier': 1,
          'damage_multiplier': 1,
          'projectile_speed_multiplier': 1,
        },
      });
      expect(barrel[Measure.recoilMultiplier], MeasureValue.number(0.7));
      expect(barrel[Measure.damageMultiplier], isNull, reason: '1 changes nothing');
      expect(barrel[Measure.zoom], isNull);
      final laser = of({
        'class_name': 'laser',
        'type': 'WeaponAttachment',
        'sub_type': 'BottomAttachment',
        'weapon_modifier': {
          'spread': {'min_multiplier': 0.885, 'max_multiplier': 0.885},
        },
      });
      expect((laser[Measure.spreadMinMultiplier], laser[Measure.spreadMaxMultiplier]),
          (MeasureValue.number(0.885), MeasureValue.number(0.885)));
      final optic = of({
        'class_name': 'optic',
        'type': 'WeaponAttachment',
        'sub_type': 'IronSight',
        'weapon_modifier': {
          'aim': {'zoom_scale': 2, 'second_zoom_scale': 5},
        },
      });
      expect((optic[Measure.zoom], optic[Measure.zoomMax]), (MeasureValue.number(2), MeasureValue.number(5)));
      final sight = of({
        'class_name': 'sight',
        'type': 'WeaponAttachment',
        'sub_type': 'IronSight',
        'weapon_modifier': {
          'aim': {'zoom_scale': 16, 'second_zoom_scale': 1},
        },
      });
      expect((sight[Measure.zoom], sight[Measure.zoomMax]), (MeasureValue.number(16), null));
      final mag = of({
        'class_name': 'mag',
        'type': 'WeaponAttachment',
        'sub_type': 'Magazine',
        'magazine': {'initial_ammo_count': 40, 'max_ammo_count': 40},
      });
      expect(mag[Measure.ammoCapacity], MeasureValue.number(40));
    });
  });

  group('found-at: where a commodity is got by hand, ROC, harvesting or as remains', () {
    Map<String, dynamic> place(String name, String type, String parent, String system,
            List<String> groups) =>
        {
          'uuid': 'u-$name',
          'name': name,
          'type': type,
          'parent_name': parent,
          'system': system,
          'resources': [
            for (final g in groups) {'group_name': g, 'resource_kind': 'x'},
          ],
        };

    test('each group is a method; ship mining is Strata\'s; an unknown group is '
        'reported (live Pitambu, Ranta Dung, Hadanite shapes)', () {
      final unknown = <String>[];
      final found = parseFoundAt({
        'locations': [
          place('Hurston', 'Planet', 'Stanton', 'Stanton System', ['Harvestables']),
          place('Ashland', 'Outpost', 'Ignis', 'Pyro System', ['Remains', 'Remains']),
          place('Aberdeen', 'Moon', 'Hurston', 'Stanton System',
              ['FPS_Mineables', 'GroundVehicle_Mineables', 'SpaceShip_Mineables']),
          place('Monox', 'Planet', 'Pyro', 'Pyro System', ['Plants', 'Mystery']),
        ],
      }, 'X', onUnknownGroup: unknown.add);
      expect(found.map((f) => '${f.place.name}:${f.method.name}'), [
        'Hurston:harvest',
        'Ashland:remains',
        'Aberdeen:hand',
        'Aberdeen:roc',
        'Monox:harvest',
      ]);
      expect(unknown, ['Mystery']);
      expect(found[1].place.parentName, 'Ignis');
    });

    test('placed: a known place is reused, a new one hangs under its named parent '
        'or its system ("Pyro System" is Pyro); Strata\'s row for the same place and '
        'method wins', () {
      final draft = CorpusDraft(
        commodities: const [
          CommodityDraft(id: 'X', name: 'X', nameNorm: 'x', kind: 'mineral'),
        ],
        locations: const [
          LocationDraft(id: 'PYRO', name: 'Pyro', nameNorm: 'pyro', kind: 'system'),
          LocationDraft(id: 'STANTON', name: 'Stanton', nameNorm: 'stanton', kind: 'system'),
          LocationDraft(
              id: 'strata_hur', name: 'Hurston', nameNorm: 'hurston', kind: 'planet',
              parentId: 'STANTON'),
          LocationDraft(
              id: 'strata_abe', name: 'Aberdeen', nameNorm: 'aberdeen', kind: 'moon',
              parentId: 'strata_hur'),
        ],
        mineableSites: const [
          MineableSiteDraft(
              commodityId: 'X', locationId: 'strata_abe', method: SiteMethod.hand,
              yieldPercent: 6, note: 'Hand mining, ~6.0% relative yield.'),
        ],
      );
      final found = parseFoundAt({
        'locations': [
          place('Aberdeen', 'Moon', 'Hurston', 'Stanton System', ['FPS_Mineables']),
          place('Hurston', 'Planet', 'Stanton', 'Stanton System', ['Harvestables']),
          place('Ashland', 'Outpost', 'Ignis', 'Pyro System', ['Remains']),
        ],
      }, 'X');
      final result = resolveFoundAt(draft, found);
      expect((result.added, result.strataHad, result.places), (2, 1, 1));
      final ashland = draft.locations.singleWhere((l) => l.name == 'Ashland');
      expect(ashland.kind, 'outpost');
      expect(ashland.parentId, 'PYRO');
      final sites = {for (final s in draft.mineableSites) '${s.locationId}:${s.method.name}': s};
      expect(sites.keys, unorderedEquals(['strata_abe:hand', 'strata_hur:harvest', '${ashland.id}:remains']));
      expect(sites['strata_abe:hand']!.yieldPercent, 6);
      expect(sites['strata_hur:harvest']!.yieldPercent, isNull);
    });

    test('the API\'s own commodity kind comes first: a plant or remains also says '
        'is_mineable', () {
      CommodityDraft kindOf(Map<String, dynamic> extra) =>
          parseCommodity({'key': 'K', 'name': 'K', ...extra}).commodity;
      expect(kindOf({'kind': 'harvestable', 'is_mineable': true}).kind, 'harvestable');
      expect(kindOf({'kind': 'remains', 'is_mineable': true}).kind, 'remains');
      expect(kindOf({'kind': 'mineable', 'is_mineable': true}).kind, 'mineral');
      expect(kindOf({'is_mineable': false}).kind, 'trade');
    });
  });

  test('a radar row: its aim assist reach (radar.aim_assist)', () {
    final s = _measures(
      parseItem({
        ..._fixture('panther_repeater_item.json'),
        'vehicle_weapon': null,
        'radar': {
          'aim_assist': {'distance_min_assignment': 845, 'distance_max_assignment': 1105},
        },
      }, kind: 'utility')!.attributes,
    );
    expect(s[Measure.aimAssistMin], MeasureValue.number(845));
    expect(s[Measure.aimAssistMax], MeasureValue.number(1105));
  });

  group('parseBlueprintQuality (live 4.10 shapes)', () {
    Map<String, dynamic> group(
      String key,
      List<Map<String, dynamic>> modifiers, [
      List<Object> children = const [],
    ]) => {'key': key, 'kind': 'group', 'modifiers': modifiers, 'children': children};

    test('value segments when given, else the range ends; nested groups too (under tiers[0])', () {
      final draft = parseBlueprintQuality({
        'uuid': 'bp1',
        'tiers': [
          {
            'requirements': {
              'kind': 'root',
              'children': [
                group('COOLANT', [
                  {
                    'key': 'itemresource_coolantgeneration',
                    'quality_range': {'min': 0, 'max': 500},
                    'modifier_range': {'at_min_quality': 0.85, 'at_max_quality': 1},
                    'value_segments': [
                      {'quality_min': 0, 'quality_max': 500, 'modifier_at_start': 0.85, 'modifier_at_end': 1},
                      {
                        'quality_min': 501,
                        'quality_max': 1000,
                        'modifier_at_start': 1,
                        'modifier_at_end': 1.15,
                      },
                    ],
                  },
                ]),
                group('FRAME', [], [
                  group('EMITTER', [
                    {
                      'property_key': 'weapon_damage',
                      'quality_range': {'min': 0, 'max': 1000},
                      'modifier_range': {'at_min_quality': 0.9, 'at_max_quality': 1.1},
                    },
                  ]),
                  {'kind': 'resource', 'name': 'Tungsten'},
                ]),
              ],
            },
          },
        ],
      }, onProperty: (_) {})!;
      expect(draft.entityKind, EntityKind.blueprint);
      expect(draft.entityId, 'bp1');
      expect(draft.measure, Measure.qualityModifiers);
      expect(
        draft.value.text,
        'itemresource_coolantgeneration=0:0.85,500:1,501:1,1000:1.15 weapon_damage=0:0.9,1000:1.1',
      );
    });

    test('nothing that changes with quality: no attribute', () {
      expect(
        parseBlueprintQuality({
          'uuid': 'bp2',
          'tiers': [
            {
              'requirements': {'kind': 'root', 'children': []},
            },
          ],
        }),
        isNull,
      );
    });
  });
}
