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

/// The value at a dotted [path] ("shield.max_health") in nested maps, or
/// null when any step is missing.
Object? _at(Object? json, String path) {
  var node = json;
  for (final key in path.split('.')) {
    node = node is Map ? node[key] : null;
  }
  return node;
}

/// A missile's `signal_type` as said aloud: "CrossSection" ->
/// "cross-section", "Infrared" -> "infrared". Null for anything else, never
/// guessed.
String? _trackingSignal(Object? raw) => switch (raw) {
      'CrossSection' => 'cross-section',
      'Infrared' => 'infrared',
      'Electromagnetic' => 'electromagnetic',
      _ => null,
    };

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

/// `starmap_location {uuid, name, slug, type_name, parent_name,
/// star_system_name}` — the station/city a terminal is at. Its uuid is a
/// starmap id no other source uses, so it's kept as names here and joined to
/// `Locations` by [resolveShopLocations].
StarmapPlace? _starmapPlace(dynamic v) {
  if (v is! Map) return null;
  final name = _text(v['name'] as String?);
  final key = _text(v['slug'] as String?) ?? _text(v['uuid'] as String?);
  if (name == null || key == null) return null;
  return StarmapPlace(
    key: key,
    name: name,
    typeName: _text(v['type_name'] as String?),
    parentName: _text(v['parent_name'] as String?),
    systemName: _text(v['star_system_name'] as String?),
  );
}

/// "HUR-L1" in "HUR-L1 Green Glade Station".
final _lagrangePrefix = RegExp(r'^([A-Z]{2,4}\d?-L\d)\s');

/// Gives every shop a real `Locations` id: a terminal's starmap place reuses
/// an already-ingested location of the same normalized name (a system, or a
/// Strata site), else becomes a new one (`starmap_<slug>`, `kind: station`
/// for man-made places) under its parent — the named parent when that's a
/// known location, else its star system. Mutates [draft] (shops replaced,
/// new locations appended). Returns how many locations were added and how
/// many shops have no place at all (left with a null location).
({int added, int unplaced}) resolveShopLocations(CorpusDraft draft) {
  final existingByNorm = <String, String>{};
  final kindById = <String, String>{};
  for (final l in draft.locations) {
    existingByNorm.putIfAbsent(l.nameNorm, () => l.id);
    kindById[l.id] = l.kind;
  }
  final added = <String, LocationDraft>{};
  var unplaced = 0;

  String? parentFor(StarmapPlace place) {
    String? named;
    for (final name in [place.parentName, place.systemName]) {
      if (name == null) continue;
      named = existingByNorm[normalizeName(name)];
      if (named != null) break;
    }
    // A Lagrange station's API parent is its system ("HUR-L1 Green Glade
    // Station" -> Stanton); its name opens with the L-point it orbits, which
    // Strata places under its planet.
    if (named == null || kindById[named] == 'system') {
      final lpoint = _lagrangePrefix.firstMatch(place.name)?.group(1);
      final id = lpoint == null ? null : existingByNorm[normalizeName(lpoint)];
      if (id != null) return id;
    }
    return named;
  }

  for (var i = 0; i < draft.shops.length; i++) {
    final shop = draft.shops[i];
    final place = shop.place;
    if (place == null) {
      unplaced++;
      continue;
    }
    final norm = normalizeName(place.name);
    final locationId = existingByNorm[norm] ??
        added.putIfAbsent(place.key, () {
          final type = place.typeName;
          return LocationDraft(
            id: 'starmap_${place.key}',
            name: place.name,
            nameNorm: norm,
            kind: type == null || type.startsWith('Manmade')
                ? 'station'
                : normalizeName(type).replaceAll(' ', '_'),
            parentId: parentFor(place),
          );
        }).id;
    draft.shops[i] = ShopDraft(id: shop.id, name: shop.name, locationId: locationId);
  }
  draft.locations.addAll(added.values);
  return (added: added.length, unplaced: unplaced);
}

/// `uex_prices.purchase[]` (and a ship's `rental[]`) → one [ShopDraft] per
/// distinct terminal touched, one [ShopInventoryDraft] per terminal for
/// [itemId] (an item, commodity or ship). The API reports `0` for what a
/// terminal doesn't do; that becomes `null` here, never all null (an entry
/// with every price zero is dropped, it says nothing).
({List<ShopDraft> shops, List<ShopInventoryDraft> inventory}) _parseUexPrices(
    Map<String, dynamic> json, String itemId) {
  final prices = json['uex_prices'] as Map?;
  // `purchase[]` (buy/sell) and, for ships, `rental[]` (rent) — one row per
  // terminal either way, its prices merged.
  final rows = [
    ...?(prices?['purchase'] as List?),
    ...?(prices?['rental'] as List?),
  ];
  final shops = <String, ShopDraft>{};
  final byShop = <String, ({double? buy, double? sell, double? rent})>{};
  double? positive(Object? v) {
    final n = _num(v)?.toDouble();
    return (n != null && n > 0) ? n : null;
  }

  for (final raw in rows) {
    if (raw is! Map) continue;
    final terminalId = raw['terminal_id'];
    if (terminalId == null) continue;
    final shopId = 'terminal-$terminalId';
    final buy = positive(raw['price_buy']);
    final sell = positive(raw['price_sell']);
    final rent = positive(raw['price_rent']);
    if (buy == null && sell == null && rent == null) continue;
    shops.putIfAbsent(
        shopId,
        () => ShopDraft(
              id: shopId,
              name: _text(raw['terminal_name'] as String?) ?? shopId,
              place: _starmapPlace(raw['starmap_location']),
            ));
    final kept = byShop[shopId];
    byShop[shopId] = (
      buy: kept?.buy ?? buy,
      sell: kept?.sell ?? sell,
      rent: kept?.rent ?? rent,
    );
  }
  return (
    shops: shops.values.toList(),
    inventory: [
      for (final MapEntry(key: shopId, value: p) in byShop.entries)
        ShopInventoryDraft(
          shopId: shopId,
          itemId: itemId,
          priceBuy: p.buy,
          priceSell: p.sell,
          priceRent: p.rent,
        ),
    ],
  );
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
///
/// Its stats (mass, rarity; DPS/rate of fire/range for a weapon) come back
/// as [AttributeDraft]s, each only when the API reported it, and the
/// terminals that sell it (its row's `uex_prices`) as shops and inventory.
({
  ItemDraft item,
  List<AttributeDraft> attributes,
  List<ShopDraft> shops,
  List<ShopInventoryDraft> inventory,
  ImageDraft? image,
})? parseItem(Map<String, dynamic> json,
    {required String kind}) {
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

  final item = ItemDraft(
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
    description: description,
  );

  AttributeDraft? number(Measure m, Object? raw) =>
      AttributeDraft.number(EntityKind.item, id, m, raw);
  final modes = weapon is Map ? weapon['modes'] : null;
  final firstMode = (modes is List && modes.isNotEmpty) ? modes.first : null;
  final missile = json['missile'];
  final jump = _at(json, 'quantum_drive.standard_jump');
  final ammo = weapon is Map ? _num(weapon['capacity']) : null;
  final attributes = [
    ?number(Measure.mass, json['mass']),
    ?AttributeDraft.text(EntityKind.item, id, Measure.rarity, json['rarity']),
    if (weapon is Map) ...[
      ?number(Measure.dps, firstMode is Map ? firstMode['damage_per_second'] : null),
      ?number(Measure.rateOfFire, weapon['rpm']),
      ?number(Measure.range, weapon['range']),
      ?number(Measure.alphaDamage, weapon['damage_per_shot']),
      // Energy weapons draw from a capacitor: capacity 0, no magazine.
      if (ammo != null && ammo > 0) ?number(Measure.ammoCapacity, ammo),
    ],
    ?number(Measure.shieldHp, _at(json, 'shield.max_health')),
    ?number(Measure.shieldRegen, _at(json, 'shield.regen_rate')),
    ?number(Measure.powerOutput, _at(json, 'power_plant.power_segment_generation')),
    ?number(Measure.coolingRate, _at(json, 'cooler.coolant_segment_generation')),
    ?number(Measure.quantumSpeed, _at(jump, 'drive_speed')),
    ?number(Measure.quantumSpool, _at(jump, 'spool_up_time')),
    if (missile is Map) ...[
      ?number(Measure.missileDamage, missile['damage_total']),
      ?number(Measure.lockTime, missile['lock_time']),
      ?number(Measure.lockRange, missile['lock_range_max']),
      ?number(Measure.missileSpeed, missile['speed']),
      ?number(Measure.range, _at(missile, 'flight.range')),
      ?AttributeDraft.text(
          EntityKind.item, id, Measure.missileTracking, _trackingSignal(missile['signal_type'])),
    ],
    // A component's own signature — what a "radar signature" question about
    // a power plant or cooler reads.
    ?number(Measure.emissionIr, _at(json, 'emission.ir')),
    ?number(Measure.emissionEmIdle, _at(json, 'emission.em_min')),
    ?number(Measure.emissionEmMax, _at(json, 'emission.em_max')),
  ];
  final prices = _parseUexPrices(json, id);
  return (
    item: item,
    attributes: attributes,
    shops: prices.shops,
    inventory: prices.inventory,
    image: _image(EntityKind.item, id, json['images']),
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

/// One `GET /api/vehicles/{slug}` row → a ship, its stock loadout, and its
/// stats (speed, shields, hull, quantum, crew, cargo, and the radar
/// `emission`/`cross_section` numbers, mass) as [AttributeDraft]s, and the
/// terminals that sell or rent it (`uex_prices`) as shops and inventory.
({
  ShipDraft ship,
  List<ShipLoadoutDraft> loadout,
  List<AttributeDraft> attributes,
  List<ShopDraft> shops,
  List<ShopInventoryDraft> inventory,
  ImageDraft? image,
}) parseVehicle(Map<String, dynamic> json) {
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
    description: _localized(json['description']) ?? '',
    hardpointSummary: hardpointSummary,
  );

  Object? field(dynamic group, String key) => group is Map ? group[key] : null;
  AttributeDraft? number(Measure m, Object? raw) =>
      AttributeDraft.number(EntityKind.ship, id, m, raw);
  final attributes = [
    ?number(Measure.speedScm, field(speed, 'scm')),
    ?number(Measure.speedMax, field(speed, 'max')),
    ?number(Measure.shieldHp, json['shield_hp']),
    ?number(Measure.hullHp, json['health']),
    ?number(Measure.quantumSpeed, field(quantum, 'quantum_speed')),
    ?number(Measure.quantumSpool, field(quantum, 'quantum_spool_time')),
    ?number(Measure.quantumFuel, field(quantum, 'quantum_fuel_capacity')),
    ?number(Measure.quantumRange, field(quantum, 'quantum_range')),
    ?number(Measure.shieldRegen, field(json['shield'], 'regeneration')),
    ?number(Measure.speedBoost, field(speed, 'boost_forward')),
    ?number(Measure.agilityPitch, field(json['agility'], 'pitch')),
    ?number(Measure.agilityYaw, field(json['agility'], 'yaw')),
    ?number(Measure.agilityRoll, field(json['agility'], 'roll')),
    ?number(Measure.hydrogenFuel, field(json['fuel'], 'capacity')),
    ?number(Measure.armorHp, field(json['armor'], 'health')),
    ?number(Measure.insuranceClaim, field(json['insurance'], 'claim_time')),
    // Radar detectability — real per-ship numbers, verified against the
    // live API (docs/lore-corpus-sources.md).
    ?number(Measure.emissionIr, field(emission, 'ir')),
    ?number(Measure.emissionEmIdle, field(emission, 'em_idle')),
    ?number(Measure.emissionEmMax, field(emission, 'em_max')),
    ?number(Measure.crossSectionLength, field(crossSection, 'length')),
    ?number(Measure.crossSectionWidth, field(crossSection, 'width')),
    ?number(Measure.crossSectionHeight, field(crossSection, 'height')),
    ?number(Measure.crewMin, field(crew, 'min')),
    ?number(Measure.crewMax, field(crew, 'max')),
    ?number(Measure.cargoScu, json['cargo_capacity']),
    // As flown with its stock loadout (`mass_hull` + `mass_loadout`).
    ?number(Measure.mass, json['mass_total']),
  ];
  final prices = _parseUexPrices(json, id);
  return (
    ship: ship,
    loadout: loadout,
    attributes: attributes,
    shops: prices.shops,
    inventory: prices.inventory,
    image: _image(EntityKind.ship, id, json['images']),
  );
}

/// One `GET /api/commodities` row → a commodity plus whatever
/// `uex_prices.purchase[]` terminals sell/buy it, and its picture.
({
  CommodityDraft commodity,
  List<ShopDraft> shops,
  List<ShopInventoryDraft> inventory,
  ImageDraft? image,
}) parseCommodity(Map<String, dynamic> json) {
  final name = json['name'] as String? ?? json['key'] as String? ?? 'Unknown';
  final id = _text(json['key'] as String?) ?? json['uuid'] as String;
  final prices = _parseUexPrices(json, id);
  final commodity = CommodityDraft(
    id: id,
    name: name,
    nameNorm: normalizeName(name),
    kind: (json['is_mineable'] == true) ? 'mineral' : 'trade',
    description: _localized(json['description']),
  );
  return (
    commodity: commodity,
    shops: prices.shops,
    inventory: prices.inventory,
    image: _image(EntityKind.commodity, id, json['images']),
  );
}

/// A row's picture: the first of its `images` with an https `original_url`
/// (`source`, `original_url`, `thumbnail_url`, `original_width/height`),
/// or null when it has none. Only the link is kept.
ImageDraft? _image(EntityKind kind, String id, Object? images) {
  if (images is! List) return null;
  for (final entry in images.whereType<Map>()) {
    final url = _text(entry['original_url']);
    if (url == null || !isHttpsUrl(url)) continue;
    final thumbnail = _text(entry['thumbnail_url']);
    return ImageDraft(
      entityKind: kind,
      entityId: id,
      url: url,
      thumbnailUrl: thumbnail != null && isHttpsUrl(thumbnail) ? thumbnail : null,
      width: _num(entry['original_width'])?.toInt(),
      height: _num(entry['original_height'])?.toInt(),
      source: _text(entry['source']) ?? Uri.parse(url).host,
    );
  }
  return null;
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

/// One `GET /api/blueprints` row → the blueprint (what it makes, craft
/// time, whether a pilot starts with it) and its ingredients. The output
/// item is joined later, by class name, against the items ingested.
({BlueprintDraft blueprint, List<BlueprintIngredientDraft> ingredients}) parseBlueprint(
    Map<String, dynamic> json) {
  final id = json['uuid'] as String;
  final output = json['output'] is Map ? (json['output'] as Map) : const {};
  // Three rows have no output name; their key still says what they make.
  final name = _text(json['output_name']) ?? _text(json['key']) ?? id;
  final blueprint = BlueprintDraft(
    id: id,
    name: name,
    nameNorm: normalizeName(name),
    outputClass: (_text(json['output_class']) ?? '').toLowerCase(),
    outputType: _text(output['type_label']) ?? _text(output['type']) ?? 'Unknown',
    grade: _text(output['grade']),
    craftSeconds: _num(json['craft_time_seconds'])?.toInt(),
    defaultAvailable: json['is_available_by_default'] == true,
  );
  final ingredients = [
    for (final i in ((json['ingredients'] as List?) ?? const []).whereType<Map>())
      if (_text(i['name']) case final ingredient?)
        BlueprintIngredientDraft(
          blueprintId: id,
          name: ingredient,
          kind: _text(i['kind']) ?? 'resource',
          quantity: _num(i['quantity'])?.toInt(),
          quantityScu: _num(i['quantity_scu'])?.toDouble(),
        ),
  ];
  return (blueprint: blueprint, ingredients: ingredients);
}

/// Points each blueprint at the ingested item it makes: its output class is
/// an item id, compared without case ("amrs_lasercannon_s1" is
/// `AMRS_LaserCannon_S1`). The rest (FPS gear, until every item is
/// ingested) stand alone.
({int joined, int standAlone}) joinBlueprintOutputs(CorpusDraft draft) {
  final itemByClass = {for (final i in draft.items) i.id.toLowerCase(): i.id};
  var joined = 0;
  for (var k = 0; k < draft.blueprints.length; k++) {
    final itemId = itemByClass[draft.blueprints[k].outputClass];
    if (itemId != null) joined++;
    draft.blueprints[k] = draft.blueprints[k].withOutputItem(itemId);
  }
  return (joined: joined, standAlone: draft.blueprints.length - joined);
}

/// One `GET /api/missions/{uuid}` detail → the mission and a drop row for
/// every blueprint in each of its reward pools (`blueprints[]`: one
/// `drop_chance` per pool). A blueprint is named by its own uuid, the tail
/// of `blueprint_link`; the entry's `uuid` is the item it makes.
({MissionDraft mission, List<BlueprintDropDraft> drops}) parseMissionDrops(
    Map<String, dynamic> json) {
  final id = json['uuid'] as String;
  final mission = MissionDraft(
    id: id,
    title: _text(json['title']) ?? id,
    giver: _text(json['mission_giver']),
    illegal: json['illegal'] == true,
  );
  final drops = <BlueprintDropDraft>[];
  for (final pool in ((json['blueprints'] as List?) ?? const []).whereType<Map>()) {
    final chance = _num(pool['drop_chance'])?.toDouble();
    final poolId = _text(pool['pool_uuid']);
    final items = ((pool['items'] as List?) ?? const []).whereType<Map>().toList();
    if (chance == null || poolId == null || items.isEmpty) continue;
    for (final item in items) {
      final link = _text(item['blueprint_link']);
      if (link == null) continue;
      drops.add(BlueprintDropDraft(
        blueprintId: Uri.parse(link).pathSegments.last,
        missionId: id,
        poolId: poolId,
        dropChance: chance,
        poolSize: items.length,
      ));
    }
  }
  return (mission: mission, drops: drops);
}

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
    license: kLicenseCigText,
  );
}

final _markdownLink = RegExp(r'\[([^\]]+)\]\([^)]+\)');
String _stripMarkdownLinks(String s) =>
    s.replaceAllMapped(_markdownLink, (m) => m.group(1)!);

/// Thin JSON:API pagination client. Every call here is build-time only —
/// `tool/lore/fetch_sources.dart` is the only caller.
class StarCitizenWikiClient {
  StarCitizenWikiClient({
    http.Client? client,
    Uri? base,
    this.pacing = const Duration(milliseconds: 150),
    this.retryDelays = const [Duration(seconds: 2), Duration(seconds: 4), Duration(seconds: 8)],
  })  : _client = client ?? http.Client(),
        _base = base ?? Uri.parse(kScWikiApiBase);

  final http.Client _client;
  final Uri _base;

  /// Delay between successive pages of the same listing — a courtesy to a
  /// free community API, not a documented hard limit for list/detail calls.
  final Duration pacing;

  /// How long to wait before each retry of a request the API turned away
  /// as busy (429, 503); once they run out, the build fails loud.
  final List<Duration> retryDelays;

  static const _kBusy = {429, 503};

  /// GET [uri] as JSON, retrying a busy answer [retryDelays] times.
  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    for (var attempt = 0;; attempt++) {
      final res = await _client.get(uri, headers: {
        'Accept': 'application/json',
        'User-Agent': kScWikiUserAgent,
      });
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
      if (!_kBusy.contains(res.statusCode) || attempt >= retryDelays.length) {
        throw HttpException('${res.statusCode} fetching $uri'
            '${attempt > 0 ? ' (after $attempt retries)' : ''}');
      }
      await Future<void>.delayed(retryDelays[attempt]);
    }
  }

  Future<Map<String, dynamic>> _getData(String path, {Map<String, String>? query}) async =>
      (await _getJson(_base.replace(path: '${_base.path}/$path', queryParameters: query)))['data']
          as Map<String, dynamic>;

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
      final body = await _getJson(uri);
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
  Future<Map<String, dynamic>> fetchVehicleDetail(String slug) => _getData('vehicles/$slug');

  Future<List<Map<String, dynamic>>> fetchCommodities() =>
      _fetchAllPages('commodities');

  /// `uex_prices` (terminal buy/sell listings) is only populated on the
  /// single-resource endpoint, verified live: the list endpoint returns
  /// `uex_prices: null` for every row even with `?include=locations`.
  Future<Map<String, dynamic>> fetchCommodityPrices(String id) =>
      _getData('commodities/$id', query: const {'include': 'locations'});

  Future<List<Map<String, dynamic>>> fetchStarSystems() =>
      _fetchAllPages('starsystems');

  Future<List<Map<String, dynamic>>> fetchGalactapedia() =>
      _fetchAllPages('galactapedia');

  /// Every crafting blueprint (1,606 on 2026-09-27): what it makes, its
  /// ingredients, craft time and whether a pilot starts with it.
  Future<List<Map<String, dynamic>>> fetchBlueprints() => _fetchAllPages('blueprints');

  /// The missions that can award a blueprint (786 on 2026-09-27). The list
  /// names the blueprints but not the odds; [fetchMissionDetail] has those.
  Future<List<Map<String, dynamic>>> fetchBlueprintMissions() =>
      _fetchAllPages('missions', query: const {'filter[has_blueprints]': 'true'});

  /// One mission, with its blueprint reward pools (`blueprints[]`: one
  /// `drop_chance` per pool, and the pool's blueprints).
  Future<Map<String, dynamic>> fetchMissionDetail(String id) => _getData('missions/$id');

  void close() => _client.close();
}
