import 'dart:convert';
import 'dart:io';

import 'package:ava/game/data/lore/ingest/star_citizen_wiki_source.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _fixture(String name) => jsonDecode(
      File('test/fixtures/lore/$name').readAsStringSync(),
    ) as Map<String, dynamic>;

void main() {
  test('parseItem reads a real Panther Repeater into an ItemDraft', () {
    final item = parseItem(_fixture('panther_repeater_item.json'), kind: 'weaponGun');

    expect(item, isNotNull);
    expect(item!.id, 'KLWE_LaserRepeater_S3');
    expect(item.name, 'CF-337 Panther Repeater');
    expect(item.nameNorm, 'cf 337 panther repeater');
    expect(item.family, 'KLWE:WeaponGun:LaserRepeater');
    expect(item.kind, 'weaponGun');
    expect(item.size, 3);
    expect(item.grade, 'A');
    expect(item.manufacturerId, 'KLWE');
    expect(item.dps, 545.6);
    expect(item.description, contains('fire-and-forget'));
    expect((jsonDecode(item.specsJson) as Map)['rpm'], 750);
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
    late ({dynamic ship, dynamic loadout}) parsed;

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
      expect(ship.crewMin, 1);
      expect(ship.crewMax, 1);
      expect(ship.description, contains('Gladius'));
    });

    test('picks up radar signature/cross-section from the vehicle detail '
        'response into specsJson', () {
      final specs = jsonDecode(parsed.ship.specsJson as String) as Map;
      expect(specs['emission_ir'], 8711);
      expect(specs['emission_em_idle'], 22078);
      expect(specs['emission_em_max'], 40520);
      expect(specs['cross_section_length'], 6923);
      expect(specs['cross_section_width'], 1731);
      expect(specs['cross_section_height'], 8654);
    });

    test('counts the gun hardpoint from category_label, not the equipped '
        'item (a mount, not the gun itself)', () {
      expect(parsed.ship.hardpointSummary, '1x S3 weapon');
    });

    test('resolves the actual gun nested inside the gimbal mount, not the '
        'mount itself', () {
      final loadout = parsed.loadout as List;
      final itemIds = loadout.map((l) => l.itemId).toList();
      expect(itemIds, contains('KLWE_LaserRepeater_S3'));
      expect(itemIds, isNot(contains('Mount_Gimbal_S3')),
          reason: 'the generic mount is not lore-interesting on its own');
      final gun = loadout.firstWhere((l) => l.itemId == 'KLWE_LaserRepeater_S3');
      expect(gun.port, 'hardpoint_gun_left_wing/hardpoint_class_2');
    });

    test('resolves the missiles nested inside the missile rack, and the '
        'rack itself', () {
      final loadout = parsed.loadout as List;
      final itemIds = loadout.map((l) => l.itemId).toList();
      expect(itemIds, contains('MRCK_S03_BEHR_Dual_S02'));
      expect(itemIds.where((id) => id == 'MISL_S02_IR_FSKI_Ignite'), hasLength(2));
    });

    test('a decoy seat-access port contributes nothing', () {
      final loadout = parsed.loadout as List;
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
