/// `api.star-citizen.wiki` (`StarCitizenWiki/API`) as a corpus-build-time
/// data source. **Never called by the running app** — only from
/// `tool/lore/fetch_sources.dart`. See `corpus_manifest.dart` for the base
/// URL, attribution and item-kind-to-API-type mapping.
///
/// The network client ([StarCitizenWikiClient]) and the parse functions below
/// are split on purpose: the parse functions take a plain decoded JSON `Map`
/// and are unit-testable against fixtures with no network involved.
library;

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../../core/text/normalize.dart';
import 'corpus_manifest.dart';
import 'draft_rows.dart';

/// Hardpoint-worthy item types — a [ShipLoadouts] row is only recorded for a
/// port whose equipped item's API `type` is one of these; a paint, a flair
/// sticker or a seat-access stub is not a "loadout" in the sense the lore
/// answers care about. Deliberately excludes the generic `Turret` gimbal
/// mount type (interchangeable across many ships, not lore-interesting on
/// its own) — [_collectLoadout] still recurses through it to reach the
/// actual gun nested inside.
const Set<String> _kLoadoutItemTypes = {
  'WeaponGun',
  'Missile',
  'MissileLauncher',
  'Shield',
  'PowerPlant',
  'Cooler',
  'QuantumDrive',
};

String? _text(dynamic v) => (v is String && v.isNotEmpty) ? v : null;

num? _num(dynamic v) => v is num ? v : null;

/// `{en_EN: "...", de_DE: "..."}` (items/vehicles/starsystems) or a plain
/// string (commodities) — the API isn't consistent about it.
String? _localized(dynamic v, {String locale = 'en_EN'}) {
  if (v is String) return _text(v);
  if (v is Map) return _text(v[locale] as String?) ?? _text(v['en_EN'] as String?);
  return null;
}

class _Manufacturer {
  const _Manufacturer(this.id, this.name);
  final String? id;
  final String? name;
}

_Manufacturer _manufacturer(dynamic v) {
  if (v is! Map) return const _Manufacturer(null, null);
  final code = _text(v['code'] as String?);
  final uuid = _text(v['uuid'] as String?);
  return _Manufacturer(code ?? uuid, _text(v['name'] as String?));
}

/// `uex_prices.purchase[]` → one [ShopDraft] per distinct terminal touched,
/// one [ShopInventoryDraft] per terminal for [itemId]. The API reports `0`
/// for the direction a terminal doesn't do; that becomes `null` here, never
/// both null (an entry with both zero is dropped, it says nothing).
({List<ShopDraft> shops, List<ShopInventoryDraft> inventory}) _parseUexPrices(
    Map<String, dynamic> json, String itemId) {
  final purchases = (json['uex_prices'] as Map?)?['purchase'] as List? ?? const [];
  final shops = <ShopDraft>[];
  final inventory = <ShopInventoryDraft>[];
  for (final raw in purchases) {
    if (raw is! Map) continue;
    final terminalId = raw['terminal_id'];
    if (terminalId == null) continue;
    final shopId = 'terminal-$terminalId';
    final loc = raw['starmap_location'];
    final locationId = loc is Map ? _text(loc['uuid'] as String?) : null;
    final buy = _num(raw['price_buy'])?.toDouble();
    final sell = _num(raw['price_sell'])?.toDouble();
    final priceBuy = (buy != null && buy > 0) ? buy : null;
    final priceSell = (sell != null && sell > 0) ? sell : null;
    if (priceBuy == null && priceSell == null) continue;
    shops.add(ShopDraft(
      id: shopId,
      name: _text(raw['terminal_name'] as String?) ?? shopId,
      locationId: locationId,
    ));
    inventory.add(ShopInventoryDraft(
      shopId: shopId,
      itemId: itemId,
      priceBuy: priceBuy,
      priceSell: priceSell,
    ));
  }
  return (shops: shops, inventory: inventory);
}

/// One `GET /api/items` row → an [ItemDraft], for a [kind] already known from
/// which `filter[type]` fetched it (`corpus_manifest.dart`'s
/// [kItemKindApiTypes]).
///
/// `sub_type` is too coarse to group weapon *lines* (every manufacturer's gun
/// reports `sub_type: "Gun"` regardless of whether it's a laser repeater or a
/// ballistic cannon) — `vehicle_weapon.type` ("Laser Repeater") is the field
/// that actually distinguishes them, verified against a live Panther Repeater
/// fetch, so it takes priority for weapons; non-weapon kinds fall back to
/// `sub_type`.
///
/// Returns null for a debug/damage-state/unreleased stub — the API mixes
/// those into every `filter[type]=` listing (found live: `RADR_Default` and
/// `RADR_S02_Fake`, generic items literally named after their own type with
/// an empty or `<= PLACEHOLDER =>` description; the same pattern already
/// existed pre-Radar for some `Turret` entries). A real, player-facing item
/// always carries real flavor text in this API — that's the one signal that
/// held across every kind checked, not an ID/manufacturer guess (Vanduul
/// weapons and ship-exclusive components legitimately have no separate
/// manufacturer and must not be filtered out).
ItemDraft? parseItem(Map<String, dynamic> json, {required String kind}) {
  final description = _localized(json['description']) ?? '';
  if (description.isEmpty || description.toUpperCase().contains('PLACEHOLDER')) {
    return null;
  }

  final name = json['name'] as String? ?? json['class_name'] as String? ?? 'Unknown';
  final id = _text(json['class_name'] as String?) ?? json['uuid'] as String;
  final manufacturer = _manufacturer(json['manufacturer']);
  final apiType = _text(json['type'] as String?) ?? kind;
  final subType = _text(json['sub_type'] as String?);
  final weapon = json['vehicle_weapon'];
  final weaponLine = weapon is Map ? _text(weapon['type'] as String?) : null;
  final familyDiscriminator = (weaponLine ?? subType ?? 'Generic').replaceAll(' ', '');
  final family = '${manufacturer.id ?? 'UNK'}:$apiType:$familyDiscriminator';

  double? dps;
  int? rpm;
  if (weapon is Map) {
    final modes = weapon['modes'];
    final firstMode = (modes is List && modes.isNotEmpty) ? modes.first : null;
    dps = _num(firstMode is Map ? firstMode['damage_per_second'] : null)?.toDouble();
    rpm = _num(weapon['rpm'])?.toInt();
  }

  return ItemDraft(
    id: id,
    name: name,
    nameNorm: normalizeName(name),
    family: family,
    kind: kind,
    type: apiType,
    subType: subType,
    size: _num(json['size'])?.toInt(),
    grade: _text(json['grade'] as String?),
    manufacturerId: manufacturer.id,
    dps: dps,
    description: description,
    specsJson: jsonEncode({
      'mass': json['mass'],
      'classification': json['classification'],
      'rarity': json['rarity'],
      'rpm': ?rpm,
      if (weapon is Map) 'range': weapon['range'],
    }),
  );
}

/// A port can itself have child ports (a gimbal mount's own `ports` list
/// holds the actual gun; a missile rack's holds its missiles; a gun's holds
/// its (usually empty) weapon-attachment slots) — sibling to, not nested
/// inside, its `equipped_item`. A generic mount (`Turret`) is not itself
/// recorded (interchangeable across many ships, not lore-interesting on its
/// own) but is always walked; a leaf port with nothing equipped and no
/// children of its own simply stops here.
void _collectLoadout(String shipId, Map<String, dynamic> port,
    {required List<ShipLoadoutDraft> into, String? pathPrefix}) {
  final portName = _text(port['name'] as String?);
  if (portName == null) return;
  final path = pathPrefix == null ? portName : '$pathPrefix/$portName';

  final equipped = port['equipped_item'];
  if (equipped is Map) {
    final itemType = _text(equipped['type'] as String?);
    final itemId =
        _text(equipped['class_name'] as String?) ?? _text(equipped['uuid'] as String?);
    if (itemType != null &&
        itemType != 'Turret' &&
        _kLoadoutItemTypes.contains(itemType) &&
        itemId != null) {
      into.add(ShipLoadoutDraft(shipId: shipId, itemId: itemId, port: path));
    }
  }

  final childPorts = port['ports'];
  if (childPorts is List) {
    for (final child in childPorts.whereType<Map>()) {
      _collectLoadout(shipId, child.cast<String, dynamic>(),
          into: into, pathPrefix: path);
    }
  }
}

/// One `GET /api/vehicles/{slug}` row → a ship plus its stock loadout.
({ShipDraft ship, List<ShipLoadoutDraft> loadout}) parseVehicle(
    Map<String, dynamic> json) {
  final name = json['name'] as String? ?? json['class_name'] as String? ?? 'Unknown';
  final id = _text(json['class_name'] as String?) ?? json['uuid'] as String;
  final manufacturer = _manufacturer(json['manufacturer']);
  final crew = json['crew'];
  final speed = json['speed'];
  final quantum = json['quantum'];
  final emission = json['emission'];
  final crossSection = json['cross_section'];

  final ports = (json['ports'] as List? ?? const [])
      .whereType<Map>()
      .cast<Map<String, dynamic>>();
  final loadout = <ShipLoadoutDraft>[];
  // A gun mount reports `category_label: "Turrets"` and the hardpoint's own
  // `sizes.max` whether or not a specific gun is currently equipped in it —
  // more reliable for "how many S3 gun mounts" than trusting the equipped
  // item's type/size, since a stock ship's gun ports often hold a generic
  // gimbal mount (`type: Turret`), not a `WeaponGun` item (verified on the
  // Gladius: three `hardpoint_gun_*` ports, all `category_label: "Turrets"`).
  final gunHardpointSizes = <int>[];
  for (final port in ports) {
    final category = _text(port['category_label'] as String?);
    final sizes = port['sizes'];
    final maxSize = sizes is Map ? _num(sizes['max'])?.toInt() : null;
    if (category == 'Turrets' && maxSize != null) {
      gunHardpointSizes.add(maxSize);
    }
    _collectLoadout(id, port, into: loadout);
  }
  final hardpointCounts = <int, int>{};
  for (final size in gunHardpointSizes) {
    hardpointCounts[size] = (hardpointCounts[size] ?? 0) + 1;
  }
  final hardpointSummary = hardpointCounts.entries
      .map((e) => '${e.value}x S${e.key} weapon')
      .join(', ');

  final ship = ShipDraft(
    id: id,
    name: name,
    nameNorm: normalizeName(name),
    manufacturerId: manufacturer.id,
    role: _text(json['role'] as String?) ?? 'Unknown',
    career: _text(json['career'] as String?),
    sizeClass: json['size_class']?.toString(),
    crewMin: crew is Map ? _num(crew['min'])?.toInt() : null,
    crewMax: crew is Map ? _num(crew['max'])?.toInt() : null,
    cargoScu: _num(json['cargo_capacity'])?.toDouble(),
    description: _localized(json['description']) ?? '',
    hardpointSummary: hardpointSummary,
    specsJson: jsonEncode({
      'speed_scm': speed is Map ? speed['scm'] : null,
      'speed_max': speed is Map ? speed['max'] : null,
      'shield_hp': json['shield_hp'],
      'health': json['health'],
      'quantum_speed': quantum is Map ? quantum['quantum_speed'] : null,
      // Radar detectability — real per-ship numbers, verified against the
      // live API (docs/lore-corpus-sources.md); not previously ingested.
      'emission_ir': emission is Map ? emission['ir'] : null,
      'emission_em_idle': emission is Map ? emission['em_idle'] : null,
      'emission_em_max': emission is Map ? emission['em_max'] : null,
      'cross_section_length': crossSection is Map ? crossSection['length'] : null,
      'cross_section_width': crossSection is Map ? crossSection['width'] : null,
      'cross_section_height': crossSection is Map ? crossSection['height'] : null,
    }),
  );
  return (ship: ship, loadout: loadout);
}

/// One `GET /api/commodities` row → a commodity plus whatever
/// `uex_prices.purchase[]` terminals sell/buy it.
({CommodityDraft commodity, List<ShopDraft> shops, List<ShopInventoryDraft> inventory})
    parseCommodity(Map<String, dynamic> json) {
  final name = json['name'] as String? ?? json['key'] as String? ?? 'Unknown';
  final id = _text(json['key'] as String?) ?? json['uuid'] as String;
  final prices = _parseUexPrices(json, id);
  final commodity = CommodityDraft(
    id: id,
    name: name,
    nameNorm: normalizeName(name),
    kind: (json['is_mineable'] == true) ? 'mineral' : 'trade',
    description: _localized(json['description']),
    specsJson: jsonEncode({'commodity_groups': json['commodity_groups']}),
  );
  return (commodity: commodity, shops: prices.shops, inventory: prices.inventory);
}

/// One `GET /api/starsystems` row → a [Locations] `kind='system'` row. Its
/// prose (when present) becomes a [ChunkDraft] via [chunkForLocation] in
/// `chunk_builder.dart`, not stored on the row itself.
LocationDraft parseStarSystem(Map<String, dynamic> json) {
  final name = json['name'] as String? ?? json['code'] as String? ?? 'Unknown';
  final id = _text(json['code'] as String?) ?? name;
  return LocationDraft(
    id: id,
    name: name,
    nameNorm: normalizeName(name),
    kind: 'system',
    description: _localized(json['description']),
  );
}

const String _kGalactapediaPlaceholder = 'Pending review by the Ark research team';

/// One `GET /api/galactapedia` row → a `kind='prose'` chunk (no structured
/// entity behind it), or null for a stub article with nothing useful yet.
ChunkDraft? parseGalactapediaEntry(Map<String, dynamic> json) {
  final title = _text(json['title'] as String?);
  final body = _localized(json['translations']);
  if (title == null || body == null) return null;
  if (body.contains(_kGalactapediaPlaceholder) || body.length < 30) return null;
  final id = json['id'] as String?;
  return ChunkDraft(
    kind: 'prose',
    title: title,
    body: _stripMarkdownLinks(body),
    sourceRef: id == null ? 'galactapedia' : 'galactapedia:$id',
    license: 'CC-BY-SA-4.0',
  );
}

final _markdownLink = RegExp(r'\[([^\]]+)\]\([^)]+\)');
String _stripMarkdownLinks(String s) =>
    s.replaceAllMapped(_markdownLink, (m) => m.group(1)!);

/// Thin JSON:API pagination client. Every call here is build-time only —
/// `tool/lore/fetch_sources.dart` is the only caller.
class StarCitizenWikiClient {
  StarCitizenWikiClient({http.Client? client, Uri? base, this.pacing = const Duration(milliseconds: 150)})
      : _client = client ?? http.Client(),
        _base = base ?? Uri.parse(kScWikiApiBase);

  final http.Client _client;
  final Uri _base;

  /// Delay between successive pages of the same listing — a courtesy to a
  /// free community API, not a documented hard limit for list/detail calls.
  final Duration pacing;

  Future<List<Map<String, dynamic>>> _fetchAllPages(
    String path, {
    Map<String, String> query = const {},
  }) async {
    final results = <Map<String, dynamic>>[];
    var page = 1;
    while (true) {
      final uri = _base.replace(
        path: '${_base.path}/$path',
        queryParameters: {
          ...query,
          'page[size]': '200',
          'page[number]': '$page',
        },
      );
      final res = await _client.get(uri, headers: {
        'Accept': 'application/json',
        'User-Agent': kScWikiUserAgent,
      });
      if (res.statusCode != 200) {
        throw HttpException('${res.statusCode} fetching $uri');
      }
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final data = (body['data'] as List).cast<Map<String, dynamic>>();
      results.addAll(data);
      final lastPage = (body['meta'] as Map?)?['last_page'];
      final last = lastPage is num ? lastPage.toInt() : page;
      if (page >= last || data.isEmpty) break;
      page++;
      if (pacing > Duration.zero) await Future<void>.delayed(pacing);
    }
    return results;
  }

  Future<List<Map<String, dynamic>>> fetchItemsOfType(String apiType) =>
      _fetchAllPages('items', query: {'filter[type]': apiType});

  /// Slugs only — enough to drive [fetchVehicleDetail] per ship. The list
  /// endpoint's own `ports` are missing the gun nested inside a gimbal mount
  /// (present for missile racks/shields/coolers/power plants/quantum drives,
  /// just not guns) — verified live: the same ship's single-resource
  /// endpoint has it, the list endpoint doesn't. 297 vehicles total.
  Future<List<Map<String, dynamic>>> fetchVehicles() => _fetchAllPages('vehicles');

  /// The single-resource endpoint — full `ports`, gun included. One call per
  /// ship (297 total); [pacing] applies the same courtesy delay as paginated
  /// list calls.
  Future<Map<String, dynamic>> fetchVehicleDetail(String slug) async {
    final uri = _base.replace(path: '${_base.path}/vehicles/$slug');
    final res = await _client
        .get(uri, headers: {'Accept': 'application/json', 'User-Agent': kScWikiUserAgent});
    if (res.statusCode != 200) {
      throw HttpException('${res.statusCode} fetching $uri');
    }
    return (jsonDecode(res.body) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> fetchCommodities() =>
      _fetchAllPages('commodities');

  /// `uex_prices` (terminal buy/sell listings) is only populated on the
  /// single-resource endpoint, verified live: the list endpoint returns
  /// `uex_prices: null` for every row even with `?include=locations`.
  Future<Map<String, dynamic>> fetchCommodityPrices(String id) async {
    final uri = _base.replace(
      path: '${_base.path}/commodities/$id',
      queryParameters: const {'include': 'locations'},
    );
    final res = await _client
        .get(uri, headers: {'Accept': 'application/json', 'User-Agent': kScWikiUserAgent});
    if (res.statusCode != 200) {
      throw HttpException('${res.statusCode} fetching $uri');
    }
    return (jsonDecode(res.body) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> fetchStarSystems() =>
      _fetchAllPages('starsystems');

  Future<List<Map<String, dynamic>>> fetchGalactapedia() =>
      _fetchAllPages('galactapedia');

  void close() => _client.close();
}
