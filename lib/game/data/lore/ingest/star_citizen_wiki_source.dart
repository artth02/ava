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

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../../../../core/text/normalize.dart';
import '../../../domain/loadout/part_quality.dart';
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

/// [v] rounded to 2 decimals: 0.2 × 100 comes out of binary floating point
/// as 20.000000000000004.
double _round2(num v) => (v * 100).roundToDouble() / 100;

/// A damage multiplier (0.8) as the reduction it gives (20); null when absent.
double? _reduction(Object? multiplier) =>
    multiplier is num ? _round2((1 - multiplier) * 100) : null;

/// A fraction (−0.125) as a percentage (−12.5); null when absent.
double? _percent(Object? fraction) => fraction is num ? _round2(fraction * 100) : null;

/// SCU (0.005) as µSCU (5,000); null when absent.
double? _microScu(Object? scu) => scu is num ? (scu * 1e6).roundToDouble() : null;

/// A weapon attachment's multiplier, only when it changes something.
AttributeDraft? _multiplier(String itemId, Measure m, Object? raw) =>
    raw is num && raw != 1 ? AttributeDraft.number(EntityKind.item, itemId, m, raw) : null;

/// The value at a dotted [path] ("shield.max_health") in nested maps, or
/// null when any step is missing.
Object? _at(Object? json, String path) {
  var node = json;
  for (final key in path.split('.')) {
    node = node is Map ? node[key] : null;
  }
  return node;
}

/// The first state's `power_ranges` as "start:modifier" pairs ("1:0.7 2:0.85
/// 3:1"); null when there are none, or all run at full whatever the power
/// (a power plant's).
String? _powerRanges(Map json) {
  final states = _at(json, 'resource_network.states');
  if (states is! List || states.isEmpty || states.first is! Map) return null;
  final ranges = (states.first as Map)['power_ranges'];
  if (ranges is! List) return null;
  final pairs = <String>[];
  var any = false;
  for (final r in ranges.whereType<Map>()) {
    final start = _num(r['start']);
    final modifier = _num(r['modifier']);
    if (start == null || modifier == null) continue;
    if (modifier != 1) any = true;
    pairs.add('${_plain(start)}:${_plain(modifier)}');
  }
  return any ? pairs.join(' ') : null;
}

/// The top-level ports of the turrets a pilot can slave, from a vehicle's
/// `turrets` (`{manned: [...], remote: [...], ...}`, each with
/// `hardpoint_name` and `is_pilot_slaveable`), space-separated; null for
/// none.
String? _pilotTurrets(Object? turrets) {
  if (turrets is! Map) return null;
  final ports = <String>{
    for (final group in turrets.values)
      if (group is List)
        for (final t in group.whereType<Map>())
          if (t['is_pilot_slaveable'] == true && t['hardpoint_name'] is String) t['hardpoint_name'] as String,
  };
  return ports.isEmpty ? null : (ports.toList()..sort()).join(' ');
}

/// 3, not 3.0; 0.85 as is.
String _plain(num v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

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

/// A row's maker: its code, else its uuid (some makers have no code, found
/// on the full item list: Lightning Bolt Co.'s sniper rifles), and never
/// one without a name — an answer would read the uuid aloud.
_Manufacturer _manufacturer(dynamic v) {
  if (v is! Map) return const _Manufacturer(null, null);
  final name = _text(v['name'] as String?);
  if (name == null) return const _Manufacturer(null, null);
  return _Manufacturer(_text(v['code'] as String?) ?? _text(v['uuid'] as String?), name);
}

/// The maker a row names, as (id, name), when it has both — what stage 1
/// collects into `Manufacturers`, by the same rule [parseItem] and
/// [parseVehicle] use for `manufacturerId`.
({String id, String name})? manufacturerOf(Map<String, dynamic> row) {
  final m = _manufacturer(row['manufacturer']);
  return m.id == null || m.name == null ? null : (id: m.id!, name: m.name!);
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

/// Turns the API's named places (a terminal's `starmap_location`, a
/// commodity's found-at `locations[]`) into `Locations` ids: an
/// already-ingested location of the same normalized name (a system, a
/// Strata site, a planet) is reused, else a new one (`starmap_<key>`,
/// `kind: station` for man-made places, else the API's type: `outpost`,
/// `moon`…) under its parent: the named parent when that's a known
/// location, else its star system ("Pyro System" is the system Pyro). New
/// places are told apart by name and parent, so the several "Derelict
/// Outpost"s on different moons stay several.
class _PlaceResolver {
  _PlaceResolver(this._draft) {
    for (final l in _draft.locations) {
      _existingByNorm.putIfAbsent(l.nameNorm, () => l.id);
      _kindById[l.id] = l.kind;
    }
  }

  final CorpusDraft _draft;
  final _existingByNorm = <String, String>{};
  final _kindById = <String, String>{};
  final _added = <String, LocationDraft>{};
  final _byNameAndParent = <String, String>{};

  int get added => _added.length;

  String? _named(String? name) {
    if (name == null) return null;
    final norm = normalizeName(name);
    return _existingByNorm[norm] ??
        (norm.endsWith(' system')
            ? _existingByNorm[norm.substring(0, norm.length - ' system'.length)]
            : null);
  }

  String? _parentFor(StarmapPlace place) {
    final named = _named(place.parentName) ?? _named(place.systemName);
    // A Lagrange station's API parent is its system ("HUR-L1 Green Glade
    // Station" -> Stanton); its name opens with the L-point it orbits, which
    // Strata places under its planet.
    if (named == null || _kindById[named] == 'system') {
      final lpoint = _lagrangePrefix.firstMatch(place.name)?.group(1);
      final id = lpoint == null ? null : _existingByNorm[normalizeName(lpoint)];
      if (id != null) return id;
    }
    return named;
  }

  String idFor(StarmapPlace place) {
    final norm = normalizeName(place.name);
    final existing = _existingByNorm[norm];
    if (existing != null) return existing;
    // The same place by its API key (one terminal may name its parent,
    // another not), else by name and parent.
    final byKey = _added[place.key];
    if (byKey != null) return byKey.id;
    final parent = _parentFor(place);
    final byName = _byNameAndParent['$norm|$parent'];
    if (byName != null) return byName;
    return _added.putIfAbsent(place.key, () {
      final type = place.typeName;
      final row = LocationDraft(
        id: 'starmap_${place.key}',
        name: place.name,
        nameNorm: norm,
        kind: type == null || type.startsWith('Manmade')
            ? 'station'
            : normalizeName(type).replaceAll(' ', '_'),
        parentId: parent,
      );
      _kindById[row.id] = row.kind;
      _byNameAndParent['$norm|$parent'] = row.id;
      return row;
    }).id;
  }

  /// Appends the places made so far to the draft.
  void commit() {
    _draft.locations.addAll(_added.values);
    _added.clear();
  }
}

/// Gives every shop a real `Locations` id ([_PlaceResolver]). Mutates
/// [draft] (shops replaced, new locations appended). Returns how many
/// locations were added and how many shops have no place at all (left with
/// a null location).
({int added, int unplaced}) resolveShopLocations(CorpusDraft draft) {
  final places = _PlaceResolver(draft);
  var unplaced = 0;
  for (var i = 0; i < draft.shops.length; i++) {
    final shop = draft.shops[i];
    final place = shop.place;
    if (place == null) {
      unplaced++;
      continue;
    }
    draft.shops[i] = ShopDraft(id: shop.id, name: shop.name, locationId: places.idFor(place));
  }
  final added = places.added;
  places.commit();
  return (added: added, unplaced: unplaced);
}

/// The wiki's found-at groups (`resources[].group_name`) and how each is
/// got. Ship mining is Strata's (with yields), so `SpaceShip_Mineables` is
/// not taken here.
const Map<String, SiteMethod> _kFoundAtGroups = {
  'Harvestables': SiteMethod.harvest,
  'Plants': SiteMethod.harvest,
  'Remains': SiteMethod.remains,
  'FPS_Mineables': SiteMethod.hand,
  'GroundVehicle_Mineables': SiteMethod.roc,
};

/// One commodity detail's `locations[]` → where it's got and how
/// ([_kFoundAtGroups]), one entry per (place, method). A group this table
/// doesn't know is reported through [onUnknownGroup], never guessed.
List<FoundAtDraft> parseFoundAt(Map<String, dynamic> detail, String commodityId,
    {void Function(String group)? onUnknownGroup}) {
  final out = <FoundAtDraft>[];
  final seen = <(String, SiteMethod)>{};
  for (final loc in ((detail['locations'] as List?) ?? const []).whereType<Map>()) {
    final name = _text(loc['name']);
    final key = _text(loc['uuid']) ?? name;
    if (name == null || key == null) continue;
    for (final r in ((loc['resources'] as List?) ?? const []).whereType<Map>()) {
      final group = _text(r['group_name']);
      if (group == null || group == 'SpaceShip_Mineables') continue;
      final method = _kFoundAtGroups[group];
      if (method == null) {
        onUnknownGroup?.call(group);
        continue;
      }
      if (!seen.add((key, method))) continue;
      out.add(FoundAtDraft(
        commodityId: commodityId,
        method: method,
        place: StarmapPlace(
          key: key,
          name: name,
          typeName: _text(loc['type']),
          parentName: _text(loc['parent_name']),
          systemName: _text(loc['system']),
        ),
      ));
    }
  }
  return out;
}

/// Places every found-at entry ([_PlaceResolver]) and adds it as a
/// `MineableSites` row, unless Strata already has that commodity at that
/// place by that method (Strata's row has a yield; the wiki's number is a
/// spawn weight). Mutates [draft]; returns the rows added, the ones Strata
/// already had, and the places created.
({int added, int strataHad, int places}) resolveFoundAt(
    CorpusDraft draft, List<FoundAtDraft> foundAt) {
  final places = _PlaceResolver(draft);
  final have = {
    for (final s in draft.mineableSites) (s.commodityId, s.locationId, s.method),
  };
  var added = 0;
  var strataHad = 0;
  for (final f in foundAt) {
    final locationId = places.idFor(f.place);
    if (!have.add((f.commodityId, locationId, f.method))) {
      strataHad++;
      continue;
    }
    draft.mineableSites.add(MineableSiteDraft(
      commodityId: f.commodityId,
      locationId: locationId,
      method: f.method,
      note: _kFoundAtNotes[f.method]!,
    ));
    added++;
  }
  final created = places.added;
  places.commit();
  return (added: added, strataHad: strataHad, places: created);
}

const _kFoundAtNotes = {
  SiteMethod.harvest: 'Harvested.',
  SiteMethod.remains: 'Found as remains.',
  SiteMethod.hand: 'Hand mining.',
  SiteMethod.roc: 'Vehicle (ROC) mining.',
  SiteMethod.ship: 'Ship mining.',
};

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

/// One `GET /api/items` row → an [ItemDraft] of [kind] (`itemKindOf` its
/// `type`).
///
/// `sub_type` is too coarse to group weapon *lines* (every manufacturer's gun
/// reports `sub_type: "Gun"` regardless of whether it's a laser repeater or a
/// ballistic cannon) — `vehicle_weapon.type` ("Laser Repeater") is the field
/// that actually distinguishes them, verified against a live Panther Repeater
/// fetch, so it takes priority for weapons (`personal_weapon.type`, "Sniper
/// Rifle", for a personal one); other kinds fall back to `sub_type`.
///
/// Returns null for a debug/damage-state/unreleased stub — the API mixes
/// those into every listing (found live: `RADR_Default` and `RADR_S02_Fake`,
/// generic items literally named after their own type with an empty or
/// `<= PLACEHOLDER =>` description). A real, player-facing item always
/// carries real flavor text in this API — that's the one signal that held
/// across every kind checked, not an ID/manufacturer guess (Vanduul weapons
/// and ship-exclusive components legitimately have no separate manufacturer
/// and must not be filtered out). One exception: a ship part with no
/// description but a `resource_network` (a flight controller, a fuel tank)
/// or an `armor` block (the hull armor's signal multipliers) is real, ships
/// hold it, and the loadout simulator needs it — it comes back unlisted
/// ([ItemDraft.listed] false: no name, no chunk).
///
/// Its stats (mass, rarity; DPS/rate of fire/range for a weapon; power and
/// coolant draw for a ship part; protection, g-force, temperature and radiation
/// for armor; spread for a personal weapon; an attachment's modifiers) come back as
/// [AttributeDraft]s, each only when the API reported it, the terminals
/// that sell it (its row's `uex_prices`) as shops and inventory, and — for
/// a ship part that holds others ([kItemKindsWithPorts]) or personal gear
/// ([kPersonalKindsWithPorts]: armor slots, a weapon's attachments) — its ports.
({
  ItemDraft item,
  List<AttributeDraft> attributes,
  List<ShopDraft> shops,
  List<ShopInventoryDraft> inventory,
  ImageDraft? image,
  List<PortDraft> ports,
})? parseItem(Map<String, dynamic> json,
    {required String kind}) {
  final description = _localized(json['description']) ?? '';
  final listed = description.isNotEmpty && !description.toUpperCase().contains('PLACEHOLDER');
  final shipPart = kItemKindsWithPorts.contains(kind);
  // A ship's hull armor draws nothing, but its signal multipliers scale the
  // whole ship's signature.
  final simulated = json['resource_network'] is Map || json['armor'] is Map;
  if (!listed && !(shipPart && simulated)) return null;

  final name = json['name'] as String? ?? json['class_name'] as String? ?? 'Unknown';
  final id = _text(json['class_name'] as String?) ?? json['uuid'] as String;
  final manufacturer = _manufacturer(json['manufacturer']);
  final apiType = _text(json['type'] as String?) ?? kind;
  final subType = _text(json['sub_type'] as String?);
  final weapon = json['vehicle_weapon'];
  final personal = json['personal_weapon'];
  final weaponLine = weapon is Map
      ? _text(weapon['type'] as String?)
      : personal is Map
          ? _text(personal['type'] as String?)
          : null;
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
    listed: listed,
    baseVariant: json['is_base_variant'] != false,
    uuid: _text(json['uuid']),
  );

  AttributeDraft? number(Measure m, Object? raw) =>
      AttributeDraft.number(EntityKind.item, id, m, raw);
  final gun = weapon is Map ? weapon : (personal is Map ? personal : null);
  final modes = gun?['modes'];
  final firstMode = (modes is List && modes.isNotEmpty) ? modes.first : null;
  final missile = json['missile'];
  final jump = _at(json, 'quantum_drive.standard_jump');
  final ammo = gun == null ? null : _num(gun['capacity']);
  final usage = _at(json, 'resource_network.usage');
  final temperature = json['temperature_resistance'];
  final protection = _at(json, 'clothing.damage_resistance_map') ?? _at(json, 'suit_armor.damage_resistance_map');
  final modifier = json['weapon_modifier'];
  final attributes = [
    ?number(Measure.mass, json['mass']),
    ?AttributeDraft.text(EntityKind.item, id, Measure.rarity, json['rarity']),
    if (gun != null) ...[
      // The API's own totals first (what a ship's pilot DPS adds up), the
      // first fire mode's for a gun without them.
      ?number(Measure.dps,
          _at(gun, 'damage.burst') ?? (firstMode is Map ? firstMode['damage_per_second'] : null)),
      ?number(Measure.rateOfFire, gun['rpm']),
      ?number(Measure.range, gun['range']),
      ?number(Measure.alphaDamage, _at(gun, 'damage.alpha_total') ?? gun['damage_per_shot']),
      // What it keeps up over a minute once heat or the capacitor bites.
      ?number(Measure.dpsSustained, _at(gun, 'damage.sustained_60s')),
      // Energy weapons draw from a capacitor: capacity 0, no magazine.
      if (ammo != null && ammo > 0) ?number(Measure.ammoCapacity, ammo),
    ],
    if (temperature is Map) ...[
      ?number(Measure.temperatureMin, temperature['min']),
      ?number(Measure.temperatureMax, temperature['max']),
    ],
    // Personal armor: what it takes off a hit, g-force, radiation, pockets.
    ?number(Measure.damageReduction, _reduction(_at(protection, 'physical'))),
    ?number(Measure.stunReduction, _reduction(_at(protection, 'stun'))),
    ?number(Measure.gforceResistance, _percent(json['gforce_resistance'])),
    ?number(Measure.radiationCapacity, _at(json, 'radiation_resistance.maximum_radiation_capacity')),
    ?number(Measure.radiationScrub, _at(json, 'radiation_resistance.radiation_dissipation_rate')),
    if (kind == 'armor' || kind == 'clothing')
      ?number(Measure.carryCapacity, _microScu(_at(json, 'inventory.scu'))),
    if (personal is Map) ...[
      ?number(Measure.spreadMin, _at(personal, 'spread.min')),
      ?number(Measure.spreadMax, _at(personal, 'spread.max')),
      ?number(Measure.spreadPerShot, _at(personal, 'spread.per_attack')),
      ?number(Measure.spreadRecovery, _at(personal, 'spread.decay')),
      ?number(Measure.projectileSpeed, _at(personal, 'ammunition.speed')),
      // Only a shot that loses damage with distance has a falloff start.
      if ((_num(_at(personal, 'ammunition.damage_drop_per_meter.total')) ?? 0) > 0)
        ?number(Measure.falloffStart, _at(personal, 'ammunition.damage_drop_min_distance.total')),
    ],
    // A magazine's rounds.
    if (gun == null) ?number(Measure.ammoCapacity, _at(json, 'magazine.max_ammo_count')),
    if (modifier is Map) ...[
      ?_multiplier(id, Measure.recoilMultiplier, _at(modifier, 'recoil.multiplier')),
      ?_multiplier(id, Measure.spreadMinMultiplier, _at(modifier, 'spread.min_multiplier')),
      ?_multiplier(id, Measure.spreadMaxMultiplier, _at(modifier, 'spread.max_multiplier')),
      ?_multiplier(id, Measure.damageMultiplier, modifier['damage_multiplier']),
      ?_multiplier(id, Measure.fireRateMultiplier, modifier['fire_rate_multiplier']),
      ?_multiplier(id, Measure.projectileSpeedMultiplier, modifier['projectile_speed_multiplier']),
      if ((_num(_at(modifier, 'aim.zoom_scale')) ?? 0) > 1)
        ?number(Measure.zoom, _at(modifier, 'aim.zoom_scale')),
      if ((_num(_at(modifier, 'aim.second_zoom_scale')) ?? 0) >
          (_num(_at(modifier, 'aim.zoom_scale')) ?? 0).clamp(1, double.infinity))
        ?number(Measure.zoomMax, _at(modifier, 'aim.second_zoom_scale')),
    ],
    // As the network lists them: which of them a ship's totals count is the
    // simulator's business (docs/loadout-simulation.md).
    ?number(Measure.powerDraw, _at(usage, 'power.max')),
    ?number(Measure.powerDrawMin, _at(usage, 'power.min')),
    ?number(Measure.coolantDraw, _at(usage, 'coolant.max')),
    ?number(Measure.coolantDrawMin, _at(usage, 'coolant.min')),
    ?number(Measure.powerGeneration, _at(json, 'resource_network.generation.power')),
    ?number(Measure.coolantGeneration, _at(json, 'resource_network.generation.coolant')),
    ?number(Measure.emPerSegment, _at(json, 'emission.em_per_segment')),
    ?AttributeDraft.text(EntityKind.item, id, Measure.powerRanges, _powerRanges(json)),
    ?number(Measure.signalEm, _at(json, 'armor.signal_electromagnetic')),
    ?number(Measure.signalIr, _at(json, 'armor.signal_infrared')),
    ?number(Measure.signalCrossSection, _at(json, 'armor.signal_cross_section')),
    ?number(Measure.distortionMax, _at(json, 'distortion.max')),
    ?number(Measure.componentHealth, _at(json, 'durability.health')),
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
    // A radar's aim assist: it picks targets from the least out to the most.
    ?number(Measure.aimAssistMin, _at(json, 'radar.aim_assist.distance_min_assignment')),
    ?number(Measure.aimAssistMax, _at(json, 'radar.aim_assist.distance_max_assignment')),
  ];
  final prices = _parseUexPrices(json, id);
  final ports = <PortDraft>[];
  if (shipPart || kPersonalKindsWithPorts.contains(kind)) {
    for (final port in ((json['ports'] as List?) ?? const []).whereType<Map>()) {
      _collectPorts(EntityKind.item, id, port.cast<String, dynamic>(), into: ports);
    }
  }
  return (
    item: item,
    attributes: attributes,
    shops: prices.shops,
    inventory: prices.inventory,
    image: listed ? _image(EntityKind.item, id, json['images']) : null,
    ports: ports,
  );
}

/// A port's `compatible_types` (`[{type, sub_types}]`) as rows: one per
/// named sub type, or one with none when any fits. Repeats collapse.
List<PortTypeDraft> _portTypes(Map<String, dynamic> port) {
  final seen = <(String, String?)>{};
  final out = <PortTypeDraft>[];
  for (final c in ((port['compatible_types'] as List?) ?? const []).whereType<Map>()) {
    final type = _text(c['type']);
    if (type == null) continue;
    final subs = [
      for (final s in ((c['sub_types'] as List?) ?? const [])) ?_text(s),
    ];
    for (final sub in subs.isEmpty ? const <String?>[null] : subs) {
      if (seen.add((type, sub))) out.add(PortTypeDraft(type, sub));
    }
  }
  return out;
}

/// One port and its children as [PortDraft]s: every named port, kept or not
/// by what it holds (the editor shows empty ones, the simulator needs the
/// flight controller). What it holds is a class name on a ship's port
/// (`equipped_item`), a uuid on an item's (`equipped_item_uuid`, resolved
/// later by [resolvePortStock]).
void _collectPorts(EntityKind ownerKind, String ownerId, Map<String, dynamic> port,
    {required List<PortDraft> into, String? parentPath}) {
  final name = _text(port['name']);
  if (name == null) return;
  final path = parentPath == null ? name : '$parentPath/$name';
  final sizes = port['sizes'];
  final equipped = port['equipped_item'];
  into.add(PortDraft(
    ownerKind: ownerKind,
    ownerId: ownerId,
    path: path,
    parentPath: parentPath,
    name: name,
    category: _text(port['category_label']),
    minSize: sizes is Map ? _num(sizes['min'])?.toInt() : null,
    maxSize: sizes is Map ? _num(sizes['max'])?.toInt() : null,
    editable: port['editable'] == true,
    stockItemId: equipped is Map
        ? (_text(equipped['class_name']) ?? _text(equipped['uuid']))
        : null,
    stockItemUuid: equipped is Map ? null : _text(port['equipped_item_uuid']),
    types: _portTypes(port),
  ));
  for (final child in ((port['ports'] as List?) ?? const []).whereType<Map>()) {
    _collectPorts(ownerKind, ownerId, child.cast<String, dynamic>(),
        into: into, parentPath: path);
  }
}

/// Points every item port that names its stock item by uuid at that item's
/// id. Mutates [draft]'s ports; returns how many named an item the corpus
/// doesn't have (their stock is left empty, and integrity counts them).
int resolvePortStock(CorpusDraft draft) {
  final idByUuid = {
    for (final i in draft.items)
      if (i.uuid != null) i.uuid!: i.id,
  };
  var unknown = 0;
  for (var k = 0; k < draft.ports.length; k++) {
    final uuid = draft.ports[k].stockItemUuid;
    if (uuid == null) continue;
    final id = idByUuid[uuid];
    if (id == null) unknown++;
    draft.ports[k] = draft.ports[k].withStock(id);
  }
  return unknown;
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
  List<PortDraft> ports,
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
  final shipPorts = <PortDraft>[];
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
    _collectPorts(EntityKind.ship, id, port, into: shipPorts);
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
    // The hull armor's signal multipliers, here even when no port holds an
    // armor part (ground vehicles).
    ?number(Measure.signalEm, field(json['armor'], 'signal_electromagnetic')),
    ?number(Measure.signalIr, field(json['armor'], 'signal_infrared')),
    ?number(Measure.signalCrossSection, field(json['armor'], 'signal_cross_section')),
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
    // Stock totals, as the API computes them for the pilot's seat.
    ?number(Measure.dps, _at(json, 'weaponry.pilot_dps')),
    ?number(Measure.dpsSustained, _at(json, 'weaponry.pilot_sustained_dps')),
    ?number(Measure.alphaDamage, _at(json, 'weaponry.pilot_alpha')),
    ?AttributeDraft.text(EntityKind.ship, id, Measure.pilotTurrets, _pilotTurrets(json['turrets'])),
    ?number(Measure.weaponPool, _at(json, 'power_pools.WeaponGun.size')),
    ?number(Measure.shieldsMax, _at(json, 'power_pools.Shield.size')),
    ?number(Measure.powerSegments, _at(json, 'power.generation_segments')),
    ?number(Measure.powerUsedShields, _at(json, 'power.used_segments_shields')),
    ?number(Measure.powerUsedQuantum, _at(json, 'power.used_segments_quantum')),
    ?number(Measure.coolingSegments, _at(json, 'cooling.generation_segments')),
    ?number(Measure.coolingUsedShields, _at(json, 'cooling.used_segments_shields')),
    ?number(Measure.coolingUsedQuantum, _at(json, 'cooling.used_segments_quantum')),
    ?number(Measure.emShields, _at(json, 'signature.em_shields')),
    ?number(Measure.emQuantum, _at(json, 'signature.em_quantum')),
    ?number(Measure.irShields, _at(json, 'signature.ir_shields')),
    ?number(Measure.irQuantum, _at(json, 'signature.ir_quantum')),
  ];
  final prices = _parseUexPrices(json, id);
  return (
    ship: ship,
    loadout: loadout,
    attributes: attributes,
    shops: prices.shops,
    inventory: prices.inventory,
    image: _image(EntityKind.ship, id, json['images']),
    ports: shipPorts,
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
    // The API's own kind first: a plant (Pitambu) or remains (Ranta Dung)
    // also reports is_mineable.
    kind: switch (_text(json['kind'])) {
      'harvestable' => 'harvestable',
      'remains' => 'remains',
      'mineable' => 'mineral',
      _ => json['is_mineable'] == true ? 'mineral' : 'trade',
    },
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

/// One `GET /api/blueprints/{uuid}` detail → what material quality does to
/// the part it makes ([Measure.qualityModifiers]), null when nothing. Read
/// from `tiers[0].requirements`: each ingredient group (nested ones too) and its
/// `modifiers`, as (quality, factor) points: the `value_segments` when the
/// API gives them (most: x0.85 at 0, x1 at 500, x1.15 at 1000), else the
/// `quality_range` ends with `modifier_range`'s factors. [onProperty] hears
/// every property key met, so the fetch can log the ones nothing maps.
AttributeDraft? parseBlueprintQuality(Map<String, dynamic> json, {void Function(String property)? onProperty}) {
  final id = json['uuid'] as String;
  final mods = <QualityModifier>[];
  void walk(Object? node) {
    if (node is! Map) return;
    if (node['kind'] == 'group') {
      for (final m in ((node['modifiers'] as List?) ?? const []).whereType<Map>()) {
        final property = _text(m['key']) ?? _text(m['property_key']);
        if (property == null) continue;
        final points = <({double quality, double factor})>[];
        for (final s in ((m['value_segments'] as List?) ?? const []).whereType<Map>()) {
          final q0 = _num(s['quality_min']), q1 = _num(s['quality_max']);
          final f0 = _num(s['modifier_at_start']), f1 = _num(s['modifier_at_end']);
          if (q0 == null || q1 == null || f0 == null || f1 == null) continue;
          points
            ..add((quality: q0.toDouble(), factor: f0.toDouble()))
            ..add((quality: q1.toDouble(), factor: f1.toDouble()));
        }
        if (points.isEmpty) {
          final q0 = _num(_at(m, 'quality_range.min')), q1 = _num(_at(m, 'quality_range.max'));
          final f0 = _num(_at(m, 'modifier_range.at_min_quality'));
          final f1 = _num(_at(m, 'modifier_range.at_max_quality'));
          if (q0 == null || q1 == null || f0 == null || f1 == null) continue;
          points
            ..add((quality: q0.toDouble(), factor: f0.toDouble()))
            ..add((quality: q1.toDouble(), factor: f1.toDouble()));
        }
        points.sort((a, b) => a.quality.compareTo(b.quality));
        onProperty?.call(property);
        mods.add(QualityModifier(property, points));
      }
    }
    for (final child in ((node['children'] as List?) ?? const [])) {
      walk(child);
    }
  }

  // The crafting tier holds them (one tier per blueprint as of 4.10).
  final tiers = (json['tiers'] as List?) ?? const [];
  walk(tiers.whereType<Map>().map((t) => t['requirements']).firstWhere((r) => r is Map, orElse: () => null));
  if (mods.isEmpty) return null;
  return AttributeDraft.text(EntityKind.blueprint, id, Measure.qualityModifiers, encodeQualityModifiers(mods));
}

/// Points each blueprint at the ingested item it makes: its output class is
/// an item id, compared without case ("amrs_lasercannon_s1" is
/// `AMRS_LaserCannon_S1`). A listed item only: a blueprint is reached
/// through its item, and an unlisted one has no name to reach it by. The
/// rest stand alone.
({int joined, int standAlone}) joinBlueprintOutputs(CorpusDraft draft) {
  final itemByClass = {
    for (final i in draft.items)
      if (i.listed) i.id.toLowerCase(): i.id,
  };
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
    this.pacing = const Duration(milliseconds: 500),
    this.retryDelays = const [Duration(seconds: 2), Duration(seconds: 4), Duration(seconds: 8)],
    this.cacheDir,
    this.onBusy,
    this.gameVersion,
  })  : _client = client ?? http.Client(),
        _base = base ?? Uri.parse(kScWikiApiBase);

  final http.Client _client;
  final Uri _base;

  /// Least time between the starts of two requests, so at most two a second:
  /// a courtesy to a free community API, which documents no limit.
  final Duration pacing;

  /// How long to wait before each retry of a request the API turned away
  /// as busy (429, 503); once they run out, the build fails loud.
  final List<Duration> retryDelays;

  /// Told of every busy answer and how long the client waits before asking
  /// again (null: it gives up).
  final void Function(Uri uri, int status, Duration? wait)? onBusy;

  /// Where every response is kept, when set: a request made before is read
  /// back from disk instead of the network (`fetch_sources.dart --cache`:
  /// work on the parsers, and the CI build run again on the same day).
  final Directory? cacheDir;

  /// The game version every versioned page is asked for ("4.10.3-LIVE.13165946");
  /// null takes whatever the API serves by default that minute.
  final String? gameVersion;

  /// Pages that aren't tied to a game version (lore and RSI's star map).
  static const _kUnversioned = {'starsystems', 'galactapedia', 'game-versions'};

  Map<String, String> _pinned(String path, Map<String, String> query) => {
        ...query,
        if (gameVersion != null && !_kUnversioned.contains(path.split('/').first)) 'version': gameVersion!,
      };

  /// Requests sent to the API, retries included; cache hits are not.
  int requests = 0;

  static const _kBusy = {429, 503};

  final Stopwatch _sinceRequest = Stopwatch();

  /// Waits out what is left of [pacing] since the last request.
  Future<void> _pace() async {
    final left = pacing - _sinceRequest.elapsed;
    if (_sinceRequest.isRunning && left > Duration.zero) await Future<void>.delayed(left);
    _sinceRequest
      ..reset()
      ..start();
  }

  File? _cached(Uri uri) => cacheDir == null
      ? null
      : File('${cacheDir!.path}/${sha1.convert(utf8.encode(uri.toString()))}.json');

  /// GET [uri] as JSON, retrying a busy answer [retryDelays] times.
  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    final cached = _cached(uri);
    if (cached != null && cached.existsSync()) {
      return jsonDecode(cached.readAsStringSync()) as Map<String, dynamic>;
    }
    for (var attempt = 0;; attempt++) {
      await _pace();
      requests++;
      final res = await _client.get(uri, headers: {
        'Accept': 'application/json',
        'User-Agent': kScWikiUserAgent,
      });
      if (res.statusCode == 200) {
        if (cached != null) {
          cached.parent.createSync(recursive: true);
          // Renamed into place: a run stopped mid-write leaves no half answer.
          File('${cached.path}.part')
            ..writeAsStringSync(res.body)
            ..renameSync(cached.path);
        }
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      final busy = _kBusy.contains(res.statusCode);
      final wait = busy && attempt < retryDelays.length ? retryDelays[attempt] : null;
      if (busy) onBusy?.call(uri, res.statusCode, wait);
      if (wait == null) {
        throw HttpException('${res.statusCode} fetching $uri'
            '${attempt > 0 ? ' (after $attempt retries)' : ''}');
      }
      await Future<void>.delayed(wait);
    }
  }

  Future<Map<String, dynamic>> _getData(String path, {Map<String, String> query = const {}}) async {
    final pinned = _pinned(path, query);
    final uri = _base.replace(
        path: '${_base.path}/$path', queryParameters: pinned.isEmpty ? null : pinned);
    return (await _getJson(uri))['data'] as Map<String, dynamic>;
  }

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
          ..._pinned(path, query),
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
    }
    return results;
  }

  /// Every item the API has (12,793 on 2026-12-18), every type. Sorted by
  /// class name, which no two share: the default order leaves items of one
  /// name untied, and some came twice across pages while as many never came
  /// (68 on 2026-12-18).
  Future<List<Map<String, dynamic>>> fetchAllItems() =>
      _fetchAllPages('items', query: const {'sort': 'class_name'});

  /// Slugs only — enough to drive [fetchVehicleDetail] per ship. The list
  /// endpoint's own `ports` are missing the gun nested inside a gimbal mount
  /// (present for missile racks/shields/coolers/power plants/quantum drives,
  /// just not guns) — verified live: the same ship's single-resource
  /// endpoint has it, the list endpoint doesn't. 297 vehicles total.
  Future<List<Map<String, dynamic>>> fetchVehicles() => _fetchAllPages('vehicles');

  /// The single-resource endpoint — full `ports`, gun included. One call per
  /// ship (297 total).
  Future<Map<String, dynamic>> fetchVehicleDetail(String slug) => _getData('vehicles/$slug');

  /// Every commodity, each with the places it's found at (`locations[]`).
  Future<List<Map<String, dynamic>>> fetchCommodities() =>
      _fetchAllPages('commodities', query: const {'include': 'locations'});

  /// Every place on the game's star map (2,034 on 2026-12-18).
  Future<List<Map<String, dynamic>>> fetchLocations() => _fetchAllPages('locations');

  /// The game versions the API has for [channel] ("live", "ptu"), newest
  /// first as it lists them.
  Future<List<Map<String, dynamic>>> fetchGameVersions(String channel) =>
      _fetchAllPages('game-versions', query: {'filter[channel]': channel});

  /// What [code] added, removed and changed since the version before it.
  Future<Map<String, dynamic>> fetchChangelog(String code) => _getJson(
      _base.replace(path: '${_base.path}/game-versions/$code/changelog'));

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

  /// One blueprint, with what material quality does to what it makes
  /// (`requirements`: ingredient groups and their modifiers). The list
  /// rows don't carry it.
  Future<Map<String, dynamic>> fetchBlueprintDetail(String id) => _getData('blueprints/$id');

  void close() => _client.close();
}
