/// [LoadoutCatalog] over the corpus's `Ports`/`PortTypes`/`Items`.
library;

import '../../domain/loadout/loadout.dart';
import '../../domain/lore/lore_entities.dart' show EntityKind;
import '../db/database.dart';

class DriftLoadoutCatalog implements LoadoutCatalog {
  DriftLoadoutCatalog(this._db);

  final UniverseDatabase _db;

  @override
  Future<List<PortSpec>> shipPorts(String shipId) => _ports(EntityKind.ship, shipId);

  @override
  Future<List<PortSpec>> itemPorts(String itemId) => _ports(EntityKind.item, itemId);

  Future<List<PortSpec>> _ports(EntityKind kind, String id) async {
    final rows = await _db.portsOf(kind, id);
    final fits = <String, List<PortFit>>{};
    for (final t in await _db.portTypesOf(kind, id)) {
      (fits[t.path] ??= []).add(PortFit(t.type, t.subType.isEmpty ? null : t.subType));
    }
    return [
      for (final r in rows)
        PortSpec(
          path: r.path,
          parentPath: r.parentPath,
          name: r.name,
          category: r.category,
          minSize: r.minSize,
          maxSize: r.maxSize,
          editable: r.editable,
          stockItemId: r.stockItemId,
          fits: fits[r.path] ?? const [],
        ),
    ];
  }

  @override
  Future<Map<String, ItemSpec>> items(Iterable<String> ids) async => {
        for (final i in await _db.itemsByIds(ids))
          i.id: ItemSpec(
            id: i.id,
            name: i.name,
            type: i.type,
            subType: i.subType,
            size: i.size,
            kind: i.kind,
          ),
      };
}
