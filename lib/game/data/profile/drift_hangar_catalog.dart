/// [HangarCatalog] over the corpus.
library;

import 'package:drift/drift.dart';

import '../../../core/text/normalize.dart';
import '../../domain/loadout/loadout.dart';
import '../../domain/loadout/part_quality.dart';
import '../../domain/lore/item_glyph.dart';
import '../../domain/lore/lore_entities.dart';
import '../../domain/profile/hangar_catalog.dart';
import '../db/database.dart';
import '../lore/blueprint_infos.dart';
import 'drift_profile_catalog.dart';

/// The stat each kind of part is compared on in the picker: the first of
/// its attributes the part has (an optic has a zoom, a barrel modifiers).
const Map<String, List<LoreAttribute>> _headlineOf = {
  'WeaponGun': [LoreAttribute.dps],
  'Missile': [LoreAttribute.missileDamage],
  'Shield': [LoreAttribute.shield],
  'PowerPlant': [LoreAttribute.powerOutput],
  'Cooler': [LoreAttribute.coolingRate],
  'QuantumDrive': [LoreAttribute.quantumSpeed],
  // Personal gear, for the Loadout tab's picker.
  'Char_Armor_Helmet': [LoreAttribute.damageReduction],
  'Char_Armor_Torso': [LoreAttribute.damageReduction],
  'Char_Armor_Arms': [LoreAttribute.damageReduction],
  'Char_Armor_Legs': [LoreAttribute.damageReduction],
  'Char_Armor_Undersuit': [LoreAttribute.gforce],
  'Char_Armor_Backpack': [LoreAttribute.carryCapacity],
  'WeaponPersonal': [LoreAttribute.dps],
  'WeaponAttachment': [LoreAttribute.weaponModifiers, LoreAttribute.zoom, LoreAttribute.ammo],
};

/// Rows a name search reads before ranking: enough for any real query.
const _searchCap = 400;

class DriftHangarCatalog extends DriftProfileCatalog implements HangarCatalog {
  DriftHangarCatalog(this._db) : super(_db);

  final UniverseDatabase _db;

  @override
  Future<List<EntityRef>> search(EntityKind kind, String query, {int limit = 40}) async {
    final words = normalizeName(query).split(' ').where((w) => w.isNotEmpty).toList();
    List<({String id, String name, String norm})> rows;
    switch (kind) {
      case EntityKind.ship:
        final s = _db.select(_db.ships)..limit(_searchCap);
        for (final w in words) {
          s.where((t) => t.nameNorm.like('%$w%'));
        }
        rows = [for (final r in await s.get()) (id: r.id, name: r.name, norm: r.nameNorm)];
      case EntityKind.item:
        final s = _db.select(_db.items)
          ..where((t) => t.listed.equals(true))
          ..limit(_searchCap);
        for (final w in words) {
          s.where((t) => t.nameNorm.like('%$w%'));
        }
        rows = [for (final r in await s.get()) (id: r.id, name: r.name, norm: r.nameNorm)];
      case EntityKind.commodity:
        final s = _db.select(_db.commodities)..limit(_searchCap);
        for (final w in words) {
          s.where((t) => t.nameNorm.like('%$w%'));
        }
        rows = [for (final r in await s.get()) (id: r.id, name: r.name, norm: r.nameNorm)];
      case EntityKind.blueprint:
        final s = _db.select(_db.blueprints)..limit(_searchCap);
        for (final w in words) {
          s.where((t) => t.nameNorm.like('%$w%'));
        }
        rows = [for (final r in await s.get()) (id: r.id, name: r.name, norm: r.nameNorm)];
      case EntityKind.location:
        // Only places with storage: a pilot keeps cargo and items there.
        final s = _db.select(_db.locations)
          ..where((t) => t.kind.isIn(kStorageLocationKinds))
          ..limit(_searchCap);
        for (final w in words) {
          s.where((t) => t.nameNorm.like('%$w%'));
        }
        rows = [for (final r in await s.get()) (id: r.id, name: r.name, norm: r.nameNorm)];
    }
    // One entry per name (ship-specific copies share one): the generic,
    // shortest id.
    final byName = <String, ({String id, String name, String norm})>{};
    for (final r in rows) {
      final had = byName[r.name];
      if (had == null || r.id.length < had.id.length) byName[r.name] = r;
    }
    rows = byName.values.toList();
    final q = words.join(' ');
    rows.sort((a, b) {
      final byStart = (b.norm.startsWith(q) ? 1 : 0) - (a.norm.startsWith(q) ? 1 : 0);
      if (byStart != 0) return byStart;
      final byLength = a.norm.length.compareTo(b.norm.length);
      return byLength != 0 ? byLength : a.name.compareTo(b.name);
    });
    return [
      for (final r in rows.take(limit)) EntityRef(kind: kind, id: r.id, name: r.name),
    ];
  }

  @override
  Future<List<PartOption>> partsFor(PortSpec port) async {
    final types = {for (final f in port.fits) f.type};
    if (types.isEmpty) return const [];
    final rows = await (_db.select(_db.items)
          ..where((t) => t.type.isIn(types) & t.listed.equals(true)))
        .get();
    final options = await _options([
      for (final r in rows)
        if (port.accepts(_spec(r))) r,
    ]);
    // The corpus holds ship-specific copies of one part under one name (a
    // dozen "VariPuck S3 Gimbal Mount"s): offer each name once, the copy a
    // terminal sells, else the generic one (the shortest id).
    final byName = <(String, int?, String?), PartOption>{};
    for (final o in options.values) {
      final key = (o.spec.name, o.spec.size, o.grade);
      final had = byName[key];
      if (had == null || _better(o, had)) byName[key] = o;
    }
    return byName.values.toList()
      ..sort((a, b) {
        final bySize = (b.spec.size ?? 0).compareTo(a.spec.size ?? 0);
        return bySize != 0 ? bySize : a.spec.name.compareTo(b.spec.name);
      });
  }

  static bool _better(PartOption a, PartOption b) {
    if ((a.price != null) != (b.price != null)) return a.price != null;
    if (a.spec.id.length != b.spec.id.length) return a.spec.id.length < b.spec.id.length;
    return a.spec.id.compareTo(b.spec.id) < 0;
  }

  @override
  Future<Map<String, PartOption>> partOptions(Iterable<String> ids) async =>
      _options(await _db.itemsByIds(ids.toSet()));

  Future<Map<String, PartOption>> _options(List<Item> rows) async {
    if (rows.isEmpty) return const {};
    final ids = [for (final r in rows) r.id];
    final makers = {
      for (final m in await _db.manufacturersByIds({
        for (final r in rows)
          if (r.manufacturerId != null) r.manufacturerId!,
      }))
        m.id: m.name,
    };
    final attributes = await _db.attributesOf(EntityKind.item, ids);
    final prices = await _cheapest(ids);
    return {
      for (final r in rows)
        r.id: PartOption(
          spec: _spec(r),
          grade: r.grade,
          maker: makers[r.manufacturerId],
          headline: _headline(r.type, attributes[r.id]),
          price: prices[r.id],
        ),
    };
  }

  static String? _headline(String type, Map<Measure, MeasureValue>? values) {
    if (values == null) return null;
    for (final attribute in _headlineOf[type] ?? const <LoreAttribute>[]) {
      final value = attribute.format(values);
      if (value != null) return _labelled(attribute, value);
    }
    return null;
  }

  static String _labelled(LoreAttribute attribute, String value) {
    final label = attribute.label;
    // "545.6 DPS (278.9 sustained)" names itself already.
    if (value.contains(label)) return value;
    return '${label[0].toUpperCase()}${label.substring(1)} $value';
  }

  /// The lowest terminal buy price per item.
  Future<Map<String, double>> _cheapest(List<String> ids) async {
    final out = <String, double>{};
    // SQLite caps bound variables; the picker's widest type is ~1,000 items.
    for (var i = 0; i < ids.length; i += 500) {
      final chunk = ids.sublist(i, i + 500 > ids.length ? ids.length : i + 500);
      final rows = await _db.customSelect(
        'SELECT item_id, MIN(price_buy) AS price FROM shop_inventory '
        'WHERE price_buy IS NOT NULL AND item_id IN (${List.filled(chunk.length, '?').join(',')}) '
        'GROUP BY item_id',
        variables: [for (final id in chunk) Variable.withString(id)],
        readsFrom: {_db.shopInventory},
      ).get();
      for (final r in rows) {
        out[r.read<String>('item_id')] = r.read<double>('price');
      }
    }
    return out;
  }

  static ItemSpec _spec(Item r) => ItemSpec(
        id: r.id,
        name: r.name,
        type: r.type,
        subType: r.subType,
        size: r.size,
        kind: r.kind,
      );

  @override
  Future<BlueprintInfo?> blueprint(String id) async =>
      (await loadBlueprintInfos(_db, await _db.blueprintsByIds([id]))).firstOrNull;

  @override
  Future<Map<String, Map<Measure, MeasureValue>>> partStats(Iterable<String> ids) =>
      _db.attributesOf(EntityKind.item, ids.toSet());

  @override
  Future<Map<Measure, MeasureValue>> shipStats(String shipId) async =>
      (await _db.attributesOf(EntityKind.ship, [shipId]))[shipId] ?? const {};

  @override
  Future<ShipInfo?> shipInfo(String shipId) async {
    final ship = await (_db.select(_db.ships)..where((t) => t.id.equals(shipId))).getSingleOrNull();
    if (ship == null) return null;
    final maker = ship.manufacturerId == null
        ? null
        : await (_db.select(_db.manufacturers)..where((t) => t.id.equals(ship.manufacturerId!))).getSingleOrNull();
    return ShipInfo(maker: maker?.name, role: ship.role);
  }

  @override
  Future<Map<String, List<QualityModifier>>> qualityModifiers(Iterable<String> itemIds) async {
    final ids = itemIds.toSet();
    if (ids.isEmpty) return const {};
    final blueprints = await _db.blueprintsMaking(ids);
    final attributes = await _db.attributesOf(EntityKind.blueprint, [for (final b in blueprints) b.id]);
    final out = <String, List<QualityModifier>>{};
    for (final b in blueprints) {
      final text = attributes[b.id]?[Measure.qualityModifiers]?.text;
      if (text == null || b.outputItemId == null) continue;
      // Two blueprints for one item: the first one's curve.
      out.putIfAbsent(b.outputItemId!, () => parseQualityModifiers(text));
    }
    return out;
  }

  @override
  Future<Map<String, ItemGlyph>> itemGlyphs() async {
    final t = _db.items;
    final rows = await (_db.selectOnly(t)..addColumns([t.id, t.kind, t.type, t.subType, t.family]))
        .get();
    return {
      for (final r in rows)
        r.read(t.id)!: itemGlyphOf(
          kind: r.read(t.kind)!,
          type: r.read(t.type)!,
          subType: r.read(t.subType),
          line: familyLine(r.read(t.family)),
        ),
    };
  }

  @override
  Future<Map<String, String>> pictures(EntityKind kind, Iterable<String> ids) async {
    final rows = await (_db.select(_db.entityImages)
          ..where((t) => t.entityKind.equals(kind.name) & t.entityId.isIn(ids)))
        .get();
    return {for (final r in rows) r.entityId: r.thumbnailUrl ?? r.url};
  }
}
