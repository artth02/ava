/// Terminal prices from [UEX](https://uexcorp.space)'s own bulk feeds: what
/// every terminal buys, sells and rents, in six requests (the wiki passed the
/// same prices on one entity at a time). Build time only, never called by
/// the running app.
///
/// [UexClient] fetches; [matchUexPrices] is plain data in, rows out. A UEX
/// row finds our item or ship by the game's uuid and its exact (normalized)
/// name ([UexTargets]). Never by a fuzzy guess: a row that doesn't match is
/// counted and named in the build report.
library;

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../../core/text/normalize.dart';
import 'corpus_manifest.dart';
import 'draft_rows.dart';

const String kUexApiBase = 'https://api.uexcorp.space/2.0';

String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

/// The feeds as UEX serves them (`data` of each).
class UexFeeds {
  const UexFeeds({
    required this.terminals,
    required this.vehicles,
    required this.commodityPrices,
    required this.itemPrices,
    required this.vehiclePurchases,
    required this.vehicleRentals,
  });

  final List<Map<String, dynamic>> terminals;

  /// UEX's ships: its price rows name one by `id_vehicle`.
  final List<Map<String, dynamic>> vehicles;
  final List<Map<String, dynamic>> commodityPrices;
  final List<Map<String, dynamic>> itemPrices;
  final List<Map<String, dynamic>> vehiclePurchases;
  final List<Map<String, dynamic>> vehicleRentals;
}

class UexClient {
  UexClient({http.Client? client, String base = kUexApiBase, this.cacheDir})
      : _client = client ?? http.Client(),
        _base = base;

  final http.Client _client;
  final String _base;

  /// Saves each feed and reads it back next time (parser work only: a
  /// cached price is an old price).
  final Directory? cacheDir;

  Future<UexFeeds> fetchAll() async => UexFeeds(
        terminals: await _feed('terminals'),
        vehicles: await _feed('vehicles'),
        commodityPrices: await _feed('commodities_prices_all'),
        itemPrices: await _feed('items_prices_all'),
        vehiclePurchases: await _feed('vehicles_purchases_prices_all'),
        vehicleRentals: await _feed('vehicles_rentals_prices_all'),
      );

  Future<List<Map<String, dynamic>>> _feed(String name) async {
    final cached = cacheDir == null ? null : File('${cacheDir!.path}/uex_$name.json');
    final String body;
    if (cached != null && cached.existsSync()) {
      body = cached.readAsStringSync();
    } else {
      final uri = Uri.parse('$_base/$name');
      final res = await _client
          .get(uri, headers: const {'Accept': 'application/json', 'User-Agent': kScWikiUserAgent});
      if (res.statusCode != 200) throw HttpException('${res.statusCode} fetching $uri');
      body = res.body;
      if (cached != null) {
        cached.parent.createSync(recursive: true);
        cached.writeAsStringSync(body);
      }
    }
    final json = jsonDecode(body);
    if (json is! Map || json['status'] != 'ok' || json['data'] is! List) {
      throw FormatException('UEX $name: not an ok answer with a data list');
    }
    final rows = (json['data'] as List).cast<Map<String, dynamic>>();
    if (rows.isEmpty) throw FormatException('UEX $name is empty');
    return rows;
  }

  void close() => _client.close();
}

/// What [matchUexPrices] made of the feeds.
class UexMatch {
  const UexMatch({
    required this.shops,
    required this.inventory,
    required this.newLocations,
    required this.itemRows,
    required this.itemRowsMatched,
    required this.unmatched,
    required this.unplacedShops,
    required this.badPrices,
    required this.newestPrice,
  });

  final List<ShopDraft> shops;
  final List<ShopInventoryDraft> inventory;

  /// Places only UEX names, for terminals nothing else could place.
  final List<LocationDraft> newLocations;

  /// Item price rows, and how many found an item (the gate's 80% rule).
  final int itemRows;
  final int itemRowsMatched;

  /// Rows that matched nothing, by "item Emod Stabilizer 1", with how many.
  final Map<String, int> unmatched;

  /// Terminals with prices but no place.
  final List<String> unplacedShops;

  /// Rows with a negative price: the feed is broken, the gate stops on any.
  final List<String> badPrices;

  /// The latest price report in the feeds.
  final DateTime? newestPrice;
}

/// One of our rows, as the match needs it.
typedef UexTarget = ({String id, String nameNorm});

/// UEX's name for a place the game calls something else.
const Map<String, String> _kPlaceNames = {'Green Imperial Housing Exchange': 'GrimHEX'};

/// UEX's name for a ship the game calls something else.
const Map<String, String> _kShipNames = {'nova tank': 'nova'};

/// The rows our side brings to the match: the game half's names and uuids.
class UexTargets {
  UexTargets({
    required Iterable<UexTarget> items,
    required Iterable<UexTarget> ships,
    required Iterable<UexTarget> commodities,
    required this.itemIdByUuid,
    required this.shipIdByUuid,
    Iterable<String> makerNames = const [],
    Map<String, String> pricedAs = const {},
  })  : _nameOf = {for (final r in [...items, ...ships]) r.id: r.nameNorm},
        _items = _byName(items, pricedAs),
        _ships = _byName(ships, const {}),
        _commodities = _byName(commodities, const {}),
        _shipsWithoutMaker = _byName([
          for (final s in ships) (id: s.id, nameNorm: _withoutMaker(s.nameNorm, makerNames)),
        ], const {});

  final Map<String, String> itemIdByUuid;
  final Map<String, String> shipIdByUuid;
  final Map<String, String> _nameOf;
  final Map<String, String> _items;
  final Map<String, String> _ships;
  final Map<String, String> _shipsWithoutMaker;
  final Map<String, String> _commodities;

  /// The row each name means. Several sharing one is the one the wiki put the
  /// prices on ([pricedAs]: three fuel pods are called "Gargant", one is
  /// sold), else the one the others are versions of ("X" of "X", "X_Display"),
  /// else none: never a pick between equals.
  static Map<String, String> _byName(Iterable<UexTarget> rows, Map<String, String> pricedAs) {
    final ids = <String, List<String>>{};
    for (final r in rows) {
      (ids[r.nameNorm] ??= []).add(r.id);
    }
    return {
      for (final MapEntry(key: name, value: same) in ids.entries)
        name: ?same.length == 1
            ? same.single
            : same.where((id) => id == pricedAs[name]).firstOrNull ??
                same.where((id) => same.every((other) => other.startsWith(id))).firstOrNull,
    };
  }

  /// "origin m50" is "m50" when a maker is called Origin Jumpworks.
  static String _withoutMaker(String name, Iterable<String> makers) {
    final space = name.indexOf(' ');
    if (space < 0) return name;
    final first = name.substring(0, space);
    return makers.any((m) => normalizeName(m).split(' ').first == first || normalizeName(m) == first)
        ? name.substring(space + 1)
        : name;
  }

  /// A row's own name wins over its uuid when they name two things: UEX has
  /// the wrong uuid on some (20 on 2026-12-18: its "J-5 Helmet" carries the
  /// Exo-8's, its "Guardian MX" the Guardian QI's).
  String? item(String? uuid, String? name) {
    final byUuid = itemIdByUuid[uuid];
    if (name == null) return byUuid;
    final norm = normalizeName(name);
    if (byUuid != null && _nameOf[byUuid] == norm) return byUuid;
    return _items[norm] ?? byUuid;
  }

  String? commodity(String? name) => name == null ? null : _commodities[normalizeName(name)];

  String? ship(String? uuid, Iterable<String?> names) {
    final byUuid = shipIdByUuid[uuid];
    final norms = [
      for (final n in names)
        if (n != null) _kShipNames[normalizeName(n)] ?? normalizeName(n),
    ];
    if (byUuid != null && norms.contains(_nameOf[byUuid])) return byUuid;
    return norms.map((n) => _ships[n]).nonNulls.firstOrNull ??
        norms.map((n) => _shipsWithoutMaker[n]).nonNulls.firstOrNull ??
        byUuid;
  }
}

/// Turns the feeds into shops and prices. [terminalPlaces] is where each
/// terminal is (UEX terminal id to our location), as the wiki has it and the
/// game build saved it; a terminal it doesn't know is placed by the city,
/// station, outpost or moon UEX names, against [locations].
UexMatch matchUexPrices(
  UexFeeds feeds, {
  required UexTargets targets,
  required Map<int, String> terminalPlaces,
  required List<LocationDraft> locations,
}) {
  final vehicles = {for (final v in feeds.vehicles) v['id']: v};
  final prices = <(int, String), ({double? buy, double? sell, double? rent})>{};
  final unmatched = <String, int>{};
  final bad = <String>[];
  var newest = 0;

  double? price(Map<String, dynamic> row, String key, String what) {
    final v = row[key];
    if (v is! num || v == 0) return null; // 0: this terminal doesn't do it
    if (v < 0) {
      bad.add('$what at terminal ${row['id_terminal']}: $key $v');
      return null;
    }
    return v.toDouble();
  }

  void take(Map<String, dynamic> row, String what, String? id) {
    final terminal = row['id_terminal'];
    if (terminal is! int) return;
    final buy = price(row, 'price_buy', what);
    final sell = price(row, 'price_sell', what);
    final rent = price(row, 'price_rent', what);
    if (buy == null && sell == null && rent == null) return;
    if (id == null) {
      unmatched[what] = (unmatched[what] ?? 0) + 1;
      return;
    }
    if (row['date_modified'] case final int at when at > newest) newest = at;
    final kept = prices[(terminal, id)];
    prices[(terminal, id)] =
        (buy: kept?.buy ?? buy, sell: kept?.sell ?? sell, rent: kept?.rent ?? rent);
  }

  for (final r in feeds.commodityPrices) {
    final name = _text(r['commodity_name']);
    take(r, 'commodity $name', targets.commodity(name));
  }
  var itemsMatched = 0;
  for (final r in feeds.itemPrices) {
    final name = _text(r['item_name']);
    final id = targets.item(_text(r['item_uuid']), name);
    if (id != null) itemsMatched++;
    take(r, 'item $name', id);
  }
  for (final r in [...feeds.vehiclePurchases, ...feeds.vehicleRentals]) {
    final v = vehicles[r['id_vehicle']];
    final name = _text(r['vehicle_name']);
    take(r, 'ship $name', targets.ship(_text(v?['uuid']), [_text(v?['name_full']), name, _text(v?['name'])]));
  }

  final terminals = {for (final t in feeds.terminals) t['id']: t};
  final places = _TerminalPlaces(locations);
  final shops = <ShopDraft>[];
  final unplaced = <String>[];
  for (final id in ({for (final k in prices.keys) k.$1}.toList()..sort())) {
    final t = terminals[id];
    final name = _text(t?['name']) ?? 'Terminal $id';
    final at = terminalPlaces[id] ?? (t == null ? null : places.idFor(t));
    if (at == null) unplaced.add(name);
    shops.add(ShopDraft(id: 'terminal-$id', name: name, locationId: at));
  }
  return UexMatch(
    shops: shops,
    inventory: [
      for (final MapEntry(key: (terminal, id), value: p) in prices.entries)
        ShopInventoryDraft(
            shopId: 'terminal-$terminal', itemId: id, priceBuy: p.buy, priceSell: p.sell, priceRent: p.rent),
    ],
    newLocations: places.added,
    itemRows: feeds.itemPrices.length,
    itemRowsMatched: itemsMatched,
    unmatched: unmatched,
    unplacedShops: unplaced,
    badPrices: bad,
    newestPrice: newest == 0 ? null : DateTime.fromMillisecondsSinceEpoch(newest * 1000, isUtc: true),
  );
}

/// Places a terminal by the names UEX gives it. Its spellings differ a
/// little ("Area 18", "Checkmate Station", "Pyro Gateway (Stanton)"), so
/// spaces, a closing "Station" and the system in brackets are set aside, and
/// the place must be in the terminal's own star system.
class _TerminalPlaces {
  _TerminalPlaces(List<LocationDraft> locations) : _byId = {for (final l in locations) l.id: l} {
    for (final l in locations) {
      (_byKey[_key(l.name)] ??= []).add(l.id);
    }
  }

  final Map<String, LocationDraft> _byId;
  final _byKey = <String, List<String>>{};
  final _added = <String, LocationDraft>{};

  List<LocationDraft> get added => _added.values.toList();

  static final _brackets = RegExp(r'\s*\([^)]*\)\s*$');

  static String _key(String name) => normalizeName(name.replaceFirst(_brackets, ''))
      .replaceFirst(RegExp(r' station$'), '')
      .replaceAll(' ', '');

  String? _systemOf(String id) {
    for (LocationDraft? l = _byId[id]; l != null; l = _byId[l.parentId]) {
      if (l.kind == 'system') return l.id;
    }
    return null;
  }

  String? _find(String? name, String? systemId) {
    if (name == null) return null;
    final ids = [
      for (final id in _byKey[_key(name)] ?? const <String>[])
        if (systemId == null || _systemOf(id) == systemId) id,
    ];
    // The exact name first: "Ruin Station" and the place "Ruin" are two.
    final exact = [for (final id in ids) if (_byId[id]!.nameNorm == normalizeName(name)) id];
    if (exact.length == 1) return exact.single;
    return ids.length == 1 ? ids.single : null;
  }

  String? idFor(Map<String, dynamic> t) {
    final system = [
      for (final id in _byKey[_key(_text(t['star_system_name']) ?? '')] ?? const <String>[])
        if (_byId[id]?.kind == 'system') id,
    ].firstOrNull;
    final kinds = {
      'city_name': 'landingzone',
      'space_station_name': 'station',
      'outpost_name': 'outpost',
    };
    for (final MapEntry(key: field, value: kind) in kinds.entries) {
      final given = _text(t[field]);
      if (given == null) continue;
      final name = _kPlaceNames[given] ?? given;
      final known = _find(name, system);
      if (known != null) return known;
      final shown = name.replaceFirst(_brackets, '');
      final id = 'uex_${normalizeName(name).replaceAll(' ', '-')}';
      final row = _added.putIfAbsent(
          id,
          () => LocationDraft(
                id: id,
                name: shown,
                nameNorm: normalizeName(shown),
                kind: kind,
                parentId: _find(_text(t['moon_name']), system) ?? _find(_text(t['planet_name']), system) ?? system,
              ));
      _byId[id] = row;
      return id;
    }
    return _find(_text(t['moon_name']), system) ?? _find(_text(t['planet_name']), system);
  }
}
