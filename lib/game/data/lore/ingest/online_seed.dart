/// `online-seed.json`: what the game half's fetch learned that belongs to the
/// online half. The wiki's ship, item and commodity pages say where each
/// terminal is, where things are found and which picture shows them; asking
/// again every day for what only changes with a game version would be hundreds
/// of requests for nothing.
library;

import 'draft_rows.dart';

class OnlineSeed {
  const OnlineSeed({
    required this.gameVersion,
    required this.terminals,
    required this.foundAt,
    required this.images,
    this.pricedAs = const {},
  });

  /// The version these came from: the same as the game half's, or the ids
  /// may not be its.
  final String gameVersion;

  /// UEX terminal id to our location id.
  final Map<int, String> terminals;
  final List<MineableSiteDraft> foundAt;
  final List<ImageDraft> images;

  /// Of several items sharing a name, the one the wiki has prices on, by name.
  final Map<String, String> pricedAs;

  Map<String, dynamic> toJson() => {
        'gameVersion': gameVersion,
        'pricedAs': pricedAs,
        'terminals': {for (final e in terminals.entries) '${e.key}': e.value},
        'foundAt': [
          for (final f in foundAt)
            {'commodityId': f.commodityId, 'locationId': f.locationId, 'method': f.method.name, 'note': f.note},
        ],
        'images': [
          for (final i in images)
            {
              'entityKind': i.entityKind.name, 'entityId': i.entityId, 'url': i.url,
              'thumbnailUrl': i.thumbnailUrl, 'width': i.width, 'height': i.height, 'source': i.source,
            },
        ],
      };

  /// Throws on anything [toJson] couldn't have written.
  factory OnlineSeed.fromJson(Map<String, dynamic> json) => OnlineSeed(
        gameVersion: json['gameVersion'] as String,
        pricedAs: (json['pricedAs'] as Map<String, dynamic>).cast<String, String>(),
        terminals: {
          for (final e in (json['terminals'] as Map<String, dynamic>).entries) int.parse(e.key): e.value as String,
        },
        foundAt: [
          for (final f in (json['foundAt'] as List).cast<Map<String, dynamic>>())
            MineableSiteDraft(
              commodityId: f['commodityId'] as String,
              locationId: f['locationId'] as String,
              method: SiteMethod.values.byName(f['method'] as String),
              note: f['note'] as String,
            ),
        ],
        images: [
          for (final i in (json['images'] as List).cast<Map<String, dynamic>>())
            ImageDraft(
              entityKind: EntityKind.values.byName(i['entityKind'] as String),
              entityId: i['entityId'] as String,
              url: i['url'] as String,
              thumbnailUrl: i['thumbnailUrl'] as String?,
              width: i['width'] as int?,
              height: i['height'] as int?,
              source: i['source'] as String,
            ),
        ],
      );
}
