import 'dart:convert';

import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/data/lore/ingest/uex_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Rows shaped as UEX serves them (sampled 2026-12-18), trimmed.
const _terminals = [
  {'id': 90, 'name': 'Centermass - Area 18', 'star_system_name': 'Stanton', 'planet_name': 'ArcCorp', 'city_name': 'Area 18'},
  {'id': 12, 'name': 'Admin - Ruin Station', 'star_system_name': 'Pyro', 'space_station_name': 'Ruin Station'},
  {'id': 33, 'name': 'Admin - Pyro Gateway (Stanton)', 'star_system_name': 'Stanton', 'space_station_name': 'Pyro Gateway (Stanton)'},
  {'id': 44, 'name': 'Shop - New Post', 'star_system_name': 'Pyro', 'planet_name': 'Bloom', 'outpost_name': 'New Post'},
  {'id': 66, 'name': 'Shop - GrimHEX', 'star_system_name': 'Stanton', 'space_station_name': 'Green Imperial Housing Exchange'},
  {'id': 55, 'name': 'Nowhere'},
];

LocationDraft _place(String id, String name, String kind, [String? parent]) =>
    LocationDraft(id: id, name: name, nameNorm: name.toLowerCase(), kind: kind, parentId: parent);

final _locations = [
  _place('ST', 'Stanton', 'system'),
  _place('PY', 'Pyro', 'system'),
  _place('arccorp', 'ArcCorp', 'planet', 'ST'),
  _place('area18', 'Area18', 'landingzone', 'arccorp'),
  _place('grim', 'Grim HEX', 'station', 'ST'),
  _place('bloom', 'Bloom', 'planet', 'PY'),
  _place('ruin', 'Ruin Station', 'station', 'PY'),
  _place('gw_st', 'Pyro Gateway', 'station', 'ST'),
  _place('gw_ny', 'Pyro Gateway', 'station', 'PY'),
];

final _targets = UexTargets(
  items: const [
    (id: 'GUN_S3', nameNorm: 'panther repeater'),
    (id: 'HELMET_A', nameNorm: 'pale helmet'),
    (id: 'HELMET_B', nameNorm: 'pale helmet'),
    (id: 'POD_A', nameNorm: 'gargant'),
    (id: 'POD_B', nameNorm: 'gargant'),
    (id: 'CAN', nameNorm: 'fire extinguisher'),
    (id: 'CAN_Igniter', nameNorm: 'fire extinguisher'),
  ],
  ships: const [
    (id: 'ORIG_m50', nameNorm: 'origin m50'),
    (id: 'AEGS_Gladius', nameNorm: 'gladius'),
    (id: 'TMBL_Nova', nameNorm: 'nova'),
  ],
  commodities: const [(id: 'iron', nameNorm: 'iron')],
  itemIdByUuid: const {'uuid-b': 'HELMET_B'},
  shipIdByUuid: const {'uuid-gladius': 'AEGS_Gladius'},
  pricedAs: const {'gargant': 'POD_B'},
  makerNames: const ['Origin Jumpworks', 'Aegis Dynamics'],
);

UexMatch _match({
  List<Map<String, dynamic>> items = const [],
  List<Map<String, dynamic>> commodities = const [],
  List<Map<String, dynamic>> purchases = const [],
  List<Map<String, dynamic>> rentals = const [],
  Map<int, String> places = const {},
}) =>
    matchUexPrices(
      UexFeeds(
        terminals: _terminals,
        vehicles: const [
          {'id': 1, 'name': 'M50', 'name_full': 'Origin M50 Interceptor', 'uuid': null},
          {'id': 2, 'name': 'Gladius', 'name_full': 'Aegis Gladius', 'uuid': 'uuid-gladius'},
          {'id': 3, 'name': 'Nova Tank', 'name_full': 'Tumbril Nova Tank', 'uuid': null},
        ],
        commodityPrices: commodities,
        itemPrices: items,
        vehiclePurchases: purchases,
        vehicleRentals: rentals,
      ),
      targets: _targets,
      terminalPlaces: places,
      locations: _locations,
    );

Map<String, dynamic> _item(String name, {int terminal = 90, String? uuid, num buy = 100}) => {
      'id_terminal': terminal, 'item_name': name, 'item_uuid': uuid, 'price_buy': buy, 'price_sell': 0,
      'date_modified': 1766100000,
    };

void main() {
  test('an item is found by uuid first, so a name two items share still lands on the right one', () {
    final m = _match(items: [_item('Pale Helmet', uuid: 'uuid-b')]);
    expect(m.inventory.single.itemId, 'HELMET_B');
    expect(m.inventory.single.shopId, 'terminal-90');
    expect(m.inventory.single.priceBuy, 100);
    expect(m.inventory.single.priceSell, isNull, reason: '0 is "not here", not free');
  });

  test('without a uuid the exact name does; a shared or unknown name matches nothing and is counted', () {
    final m = _match(items: [
      _item('Panther Repeater'),
      _item('Pale Helmet'),
      _item('Panther Repeaters'),
      _item('Panther Repeaters', terminal: 12),
    ]);
    expect(m.inventory.map((i) => i.itemId), ['GUN_S3']);
    expect((m.itemRowsMatched, m.itemRows), (1, 4));
    expect(m.unmatched, {'item Pale Helmet': 1, 'item Panther Repeaters': 2});
    expect(m.shops.map((s) => s.id), ['terminal-90'], reason: 'a terminal with nothing kept is no shop');
  });

  test('a row\'s exact name beats a uuid that names something else: UEX has some wrong', () {
    final m = _match(items: [_item('Panther Repeater', uuid: 'uuid-b')]);
    expect(m.inventory.single.itemId, 'GUN_S3');
    final renamed = _match(items: [_item('Pale Helmet (2955 Edition)', uuid: 'uuid-b')]);
    expect(renamed.inventory.single.itemId, 'HELMET_B', reason: 'no such name of ours: the uuid stands');
  });

  test('of items sharing a name: the one the wiki priced, else the plain one the others are versions of', () {
    expect(_match(items: [_item('Gargant')]).inventory.single.itemId, 'POD_B');
    expect(_match(items: [_item('Fire Extinguisher')]).inventory.single.itemId, 'CAN');
  });

  test("a place UEX calls by another name is the game's own: Green Imperial Housing Exchange is GrimHEX", () {
    final m = _match(items: [_item('Panther Repeater', terminal: 66)]);
    expect(m.shops.singleWhere((s) => s.id == 'terminal-66').locationId, 'grim');
    expect(m.newLocations, isEmpty);
  });

  test('ships go by uuid, then by name with the maker left out; buying and renting meet in one row', () {
    final m = _match(
      purchases: [
        {'id_vehicle': 1, 'id_terminal': 90, 'vehicle_name': 'M50', 'price_buy': 500},
        {'id_vehicle': 2, 'id_terminal': 90, 'vehicle_name': 'Some Other Name', 'price_buy': 900},
        {'id_vehicle': 3, 'id_terminal': 90, 'vehicle_name': 'Nova Tank', 'price_buy': 7},
      ],
      rentals: [
        {'id_vehicle': 2, 'id_terminal': 90, 'vehicle_name': 'Gladius', 'price_rent': 9},
      ],
    );
    final byId = {for (final i in m.inventory) i.itemId: i};
    expect(byId['ORIG_m50']!.priceBuy, 500);
    expect(byId['TMBL_Nova']!.priceBuy, 7, reason: 'UEX says "Nova Tank"');
    expect((byId['AEGS_Gladius']!.priceBuy, byId['AEGS_Gladius']!.priceRent), (900, 9));
  });

  test('a commodity keeps both prices; a negative one is reported, never stored', () {
    final m = _match(commodities: [
      {'id_terminal': 90, 'commodity_name': 'Iron', 'price_buy': 3, 'price_sell': 4},
      {'id_terminal': 12, 'commodity_name': 'Iron', 'price_buy': -3, 'price_sell': 0},
    ]);
    expect(m.inventory.single.shopId, 'terminal-90');
    expect(m.badPrices.single, contains('commodity Iron at terminal 12'));
  });

  group('where a terminal is', () {
    String? at(int terminal, {Map<int, String> places = const {}}) =>
        _match(items: [_item('Panther Repeater', terminal: terminal)], places: places).shops.single.locationId;

    test('the saved place wins, else the names UEX gives it', () {
      expect(at(90, places: {90: 'ruin'}), 'ruin');
      expect(at(90), 'area18', reason: '"Area 18" is our "Area18"');
      expect(at(12), 'ruin');
      expect(at(33), 'gw_st', reason: 'two Pyro Gateways: the one in its own system');
    });

    test('a place only UEX names is added under its planet; a terminal with no names has none', () {
      final m = _match(items: [_item('Panther Repeater', terminal: 44), _item('Panther Repeater', terminal: 55)]);
      expect(m.newLocations.single.name, 'New Post');
      expect((m.newLocations.single.kind, m.newLocations.single.parentId), ('outpost', 'bloom'));
      expect(m.unplacedShops, ['Nowhere']);
    });
  });

  test('the client takes six feeds and refuses an answer that is not a list of rows', () async {
    final asked = <String>[];
    final ok = UexClient(
        base: 'https://uex.test',
        client: MockClient((r) async {
          asked.add(r.url.path);
          return http.Response(jsonEncode({'status': 'ok', 'data': [{'id': 1}]}), 200);
        }));
    await ok.fetchAll();
    expect(asked, hasLength(6));
    for (final body in ['{"status":"error","data":null}', '{"status":"ok","data":[]}']) {
      final bad = UexClient(base: 'https://uex.test', client: MockClient((_) async => http.Response(body, 200)));
      await expectLater(bad.fetchAll(), throwsFormatException);
    }
  });
}
