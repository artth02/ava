/// Reads built halves back: the online build matches prices, spots and
/// pictures to a finished game half, and carries articles over from the last
/// online one.
library;

import 'package:sqlite3/sqlite3.dart';

import 'corpus_gate.dart';
import 'draft_rows.dart';
import 'online_seed.dart';
import 'uex_source.dart';

/// The game half's rows the online build points at: ids and names only.
class GamePart {
  const GamePart({required this.gameVersion, required this.draft, required this.uexTargets});

  final String gameVersion;

  /// Makers, items, ships, commodities and places, with nothing else filled
  /// in; the online rows are added to it and checked against it.
  final CorpusDraft draft;
  final UexTargets uexTargets;

  Set<String> idsOf(EntityKind kind) => switch (kind) {
        EntityKind.item => {for (final i in draft.items) i.id},
        EntityKind.ship => {for (final s in draft.ships) s.id},
        EntityKind.commodity => {for (final c in draft.commodities) c.id},
        EntityKind.location => {for (final l in draft.locations) l.id},
        _ => throw ArgumentError('the online half points at no $kind'),
      };
}

/// [pricedAs]: see [OnlineSeed.pricedAs].
GamePart readGamePart(String path, {Map<String, String> pricedAs = const {}}) {
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  try {
    final version = db.select("SELECT value FROM corpus_meta_table WHERE key = 'gameVersion'");
    if (version.isEmpty) throw StateError('$path names no game version');
    List<({String id, String nameNorm})> names(String table, [String where = '1']) => [
          for (final r in db.select('SELECT id, name_norm FROM $table WHERE $where'))
            (id: r['id'] as String, nameNorm: r['name_norm'] as String),
        ];
    Map<String, String> uuids(EntityKind kind) => {
          for (final r in db.select(
              'SELECT entity_id, value FROM game_ids WHERE entity_kind = ? AND id_type = ?',
              [kind.name, GameIdType.uuid.name]))
            r['value'] as String: r['entity_id'] as String,
        };
    final makers = [
      for (final r in db.select('SELECT id, name FROM manufacturers'))
        ManufacturerDraft(id: r['id'] as String, name: r['name'] as String),
    ];
    // Unlisted parts have names too, but nobody sells them.
    final items = names('items', 'listed = 1');
    final ships = names('ships');
    final commodities = [
      for (final r in db.select('SELECT id, name, name_norm, kind FROM commodities'))
        CommodityDraft(
            id: r['id'] as String, name: r['name'] as String, nameNorm: r['name_norm'] as String, kind: r['kind'] as String),
    ];
    return GamePart(
      gameVersion: version.single['value'] as String,
      draft: CorpusDraft(
        manufacturers: makers,
        items: [
          for (final r in db.select('SELECT id, name, name_norm, family, kind, type, listed FROM items'))
            ItemDraft(
              id: r['id'] as String,
              name: r['name'] as String,
              nameNorm: r['name_norm'] as String,
              family: r['family'] as String,
              kind: r['kind'] as String,
              type: r['type'] as String,
              description: '',
              listed: r['listed'] == 1,
            ),
        ],
        ships: [
          for (final r in db.select('SELECT id, name, name_norm, role FROM ships'))
            ShipDraft(
              id: r['id'] as String,
              name: r['name'] as String,
              nameNorm: r['name_norm'] as String,
              role: r['role'] as String,
              description: '',
              hardpointSummary: '',
            ),
        ],
        commodities: commodities,
        locations: [
          for (final r in db.select('SELECT id, name, name_norm, kind, parent_id FROM locations ORDER BY rowid'))
            LocationDraft(
              id: r['id'] as String,
              name: r['name'] as String,
              nameNorm: r['name_norm'] as String,
              kind: r['kind'] as String,
              parentId: r['parent_id'] as String?,
            ),
        ],
      ),
      uexTargets: UexTargets(
        items: items,
        ships: ships,
        commodities: [for (final c in commodities) (id: c.id, nameNorm: c.nameNorm)],
        itemIdByUuid: uuids(EntityKind.item),
        shipIdByUuid: uuids(EntityKind.ship),
        makerNames: [for (final m in makers) m.name],
        pricedAs: pricedAs,
      ),
    );
  } finally {
    db.close();
  }
}

/// The articles and system texts of the last online half, and when they were
/// fetched.
({List<ChunkDraft> chunks, DateTime textsAt}) readOnlineTexts(String path) {
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  try {
    final at = db.select("SELECT value FROM corpus_meta_table WHERE key = 'textsAt'");
    if (at.isEmpty) throw StateError('$path doesn\'t say when its texts were fetched: run with --texts');
    return (
      textsAt: DateTime.parse(at.single['value'] as String),
      chunks: [
        for (final r in db.select(
            'SELECT kind, entity_ref, title, body, source_ref, license FROM lore_chunks ORDER BY id'))
          ChunkDraft(
            kind: r['kind'] as String,
            entityRef: r['entity_ref'] as String?,
            title: r['title'] as String,
            body: r['body'] as String,
            sourceRef: r['source_ref'] as String,
            license: r['license'] as String,
          ),
      ],
    );
  } finally {
    db.close();
  }
}

/// How many rows of each kind in the game half at [path] have each field:
/// "shield.size", "ship.speedScm". Items by their own kind, listed ones only
/// (the simulator check covers the parts nobody can name).
Map<String, FieldFill> readFieldFill(String path) {
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  try {
    final rows = <String, int>{};
    final filled = <String, int>{};
    // Each table's own columns; '' is nothing, and so are the importer's
    // stand-ins for a text that wasn't there.
    for (final (table, kind, where, columns) in const [
      ('items', 'kind', 'listed', ['sub_type', 'size', 'grade', 'manufacturer_id']),
      ('ships', "'ship'", '1', ['role', 'career', 'size_class', 'manufacturer_id', 'description', 'hardpoint_summary']),
      ('commodities', "'commodity'", '1', <String>[]),
      ('blueprints', "'blueprint'", '1', ['output_item_id', 'output_type', 'grade', 'craft_seconds']),
      ('blueprint_ingredients', "'ingredient'", '1', ['quantity', 'quantity_scu']),
      ('missions', "'mission'", '1', ['giver']),
      ('ports', "owner_kind || ' port'", '1', ['category', 'min_size', 'max_size', 'stock_item_id']),
    ]) {
      final counts = [for (final c in columns) ", COUNT(CASE WHEN $c <> '' AND $c <> 'Unknown' THEN 1 END) AS $c"];
      for (final r in db.select('SELECT $kind AS k, COUNT(*) AS n${counts.join()} FROM $table WHERE $where GROUP BY 1')) {
        rows['${r['k']}'] = r['n'] as int;
        for (final c in columns) {
          filled['${r['k']}.$c'] = r[c] as int;
        }
      }
    }
    // Stats, and the outside ids prices are matched by.
    for (final (table, name) in const [('entity_attributes', 'measure'), ('game_ids', 'id_type')]) {
      for (final r in db.select(
          'SELECT COALESCE(i.kind, a.entity_kind) AS k, a.$name AS f, COUNT(DISTINCT a.entity_id) AS n FROM $table a '
          "LEFT JOIN items i ON a.entity_kind = 'item' AND i.id = a.entity_id "
          "WHERE a.entity_kind <> 'item' OR i.listed GROUP BY 1, 2")) {
        filled['${r['k']}.${r['f']}'] = r['n'] as int;
      }
    }
    return {
      for (final MapEntry(key: field, value: n) in filled.entries)
        if (rows[field.substring(0, field.indexOf('.'))] case final of?) field: (filled: n, rows: of),
    };
  } finally {
    db.close();
  }
}
