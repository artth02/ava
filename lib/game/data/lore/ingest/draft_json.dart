/// `normalized-<part>.json`: a [CorpusDraft]'s rows as stage 1 writes them and
/// stage 2 (`corpus_writer.dart`) reads them, one set per half.
library;

import 'draft_rows.dart';

/// The rows of the game half.
Map<String, dynamic> gamePartJson(CorpusDraft draft, List<ChunkDraft> chunks) => {
      'manufacturers': [for (final m in draft.manufacturers) {'id': m.id, 'name': m.name}],
      'items': [
        for (final i in draft.items)
          {
            'id': i.id, 'name': i.name, 'nameNorm': i.nameNorm, 'family': i.family,
            'kind': i.kind, 'type': i.type, 'subType': i.subType, 'size': i.size,
            'grade': i.grade, 'manufacturerId': i.manufacturerId,
            'description': i.description, 'listed': i.listed, 'baseVariant': i.baseVariant,
          },
      ],
      'ships': [
        for (final s in draft.ships)
          {
            'id': s.id, 'name': s.name, 'nameNorm': s.nameNorm,
            'manufacturerId': s.manufacturerId, 'role': s.role, 'career': s.career,
            'sizeClass': s.sizeClass, 'description': s.description,
            'hardpointSummary': s.hardpointSummary,
          },
      ],
      'attributes': [
        for (final a in draft.attributes)
          {
            'entityKind': a.entityKind.name, 'entityId': a.entityId,
            'measure': a.measure.name, 'number': a.value.number, 'text': a.value.text,
          },
      ],
      'blueprints': [
        for (final b in draft.blueprints)
          {
            'id': b.id, 'name': b.name, 'nameNorm': b.nameNorm, 'outputClass': b.outputClass,
            'outputItemId': b.outputItemId, 'outputType': b.outputType, 'grade': b.grade,
            'craftSeconds': b.craftSeconds, 'defaultAvailable': b.defaultAvailable,
          },
      ],
      'blueprintIngredients': [
        for (final i in draft.blueprintIngredients)
          {
            'blueprintId': i.blueprintId, 'name': i.name, 'kind': i.kind,
            'quantity': i.quantity, 'quantityScu': i.quantityScu,
          },
      ],
      'missions': [
        for (final m in draft.missions)
          {'id': m.id, 'title': m.title, 'giver': m.giver, 'illegal': m.illegal},
      ],
      'blueprintDrops': [
        for (final d in draft.blueprintDrops)
          {
            'blueprintId': d.blueprintId, 'missionId': d.missionId, 'poolId': d.poolId,
            'dropChance': d.dropChance, 'poolSize': d.poolSize,
          },
      ],
      'shipLoadouts': [
        for (final l in draft.shipLoadouts)
          {'shipId': l.shipId, 'itemId': l.itemId, 'port': l.port},
      ],
      'ports': [
        for (final p in draft.ports)
          {
            'ownerKind': p.ownerKind.name, 'ownerId': p.ownerId, 'path': p.path,
            'parentPath': p.parentPath, 'name': p.name, 'category': p.category,
            'minSize': p.minSize, 'maxSize': p.maxSize, 'editable': p.editable,
            'stockItemId': p.stockItemId,
            'types': [for (final t in p.types) [t.type, t.subType]],
          },
      ],
      'commodities': [
        for (final c in draft.commodities)
          {
            'id': c.id, 'name': c.name, 'nameNorm': c.nameNorm, 'kind': c.kind,
          },
      ],
      'locations': [
        for (final l in draft.locations)
          {
            'id': l.id, 'name': l.name, 'nameNorm': l.nameNorm, 'kind': l.kind,
            'parentId': l.parentId,
          },
      ],
      'chunks': [
        for (final c in chunks)
          {
            'kind': c.kind, 'entityRef': c.entityRef, 'title': c.title, 'body': c.body,
            'sourceRef': c.sourceRef, 'license': c.license,
          },
      ],
      'gameIds': [
        for (final g in draft.gameIds)
          {'entityKind': g.entityKind.name, 'entityId': g.entityId, 'idType': g.idType.name, 'value': g.value},
      ],
    };

/// The rows of the online half: [draft]'s places are only the ones the game half
/// lacks.
Map<String, dynamic> onlinePartJson(CorpusDraft draft, List<ChunkDraft> chunks) => {
      'shops': [
        for (final s in draft.shops)
          {'id': s.id, 'name': s.name, 'locationId': s.locationId},
      ],
      'shopInventory': [
        for (final i in draft.shopInventory)
          {
            'shopId': i.shopId, 'itemId': i.itemId, 'priceBuy': i.priceBuy,
            'priceSell': i.priceSell,
            'priceRent': i.priceRent,
          },
      ],
      'mineableSites': [
        for (final m in draft.mineableSites)
          {
            'commodityId': m.commodityId, 'locationId': m.locationId, 'method': m.method.name,
            'yieldPercent': m.yieldPercent, 'note': m.note,
          },
      ],
      'images': [
        for (final i in draft.images)
          {
            'entityKind': i.entityKind.name, 'entityId': i.entityId, 'url': i.url,
            'thumbnailUrl': i.thumbnailUrl, 'width': i.width, 'height': i.height,
            'source': i.source,
          },
      ],
      'locations': [
        for (final l in draft.locations)
          {
            'id': l.id, 'name': l.name, 'nameNorm': l.nameNorm, 'kind': l.kind,
            'parentId': l.parentId,
          },
      ],
      'chunks': [
        for (final c in chunks)
          {
            'kind': c.kind, 'entityRef': c.entityRef, 'title': c.title, 'body': c.body,
            'sourceRef': c.sourceRef, 'license': c.license,
          },
      ],
    };
