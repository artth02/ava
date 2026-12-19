/// The two things the API only tells one page at a time, from the wiki team's
/// public extract of the game files instead: what crafting quality does to a
/// part, and the chance a mission awards a blueprint. One file and one folder
/// in place of about 1,260 requests.
///
/// Names, ingredients and titles still come from the API's lists. Each record
/// here is put in the shape its API page has, so one set of parsers reads both.
library;

/// Every blueprint, in one file of the extract.
const String kExtractBlueprints = 'blueprints.json';

/// One file per mission, named by its uuid.
const String kExtractMissions = 'contracts';

/// [kExtractBlueprints] by blueprint uuid, each row as far as
/// `parseBlueprintQuality` reads `GET /api/blueprints/{uuid}`.
Map<String, Map<String, dynamic>> blueprintDetails(List<dynamic> rows) => {
      for (final row in rows.cast<Map<String, dynamic>>())
        _required(row, 'UUID'): {'uuid': row['UUID'], 'tiers': _snakeKeys(row['Tiers'])},
    };

/// The reward pools of one file of [kExtractMissions], as the `blueprints` of
/// `GET /api/missions/{uuid}`; empty for a mission that awards none. A pool
/// naming one blueprint twice (four do on 4.10.3) holds it once, as the API
/// has it.
List<Map<String, dynamic>> missionPools(Map<String, dynamic> contract) => [
      for (final pool in ((contract['Blueprints'] as List?) ?? const []).cast<Map<String, dynamic>>())
        {
          'drop_chance': pool['Chance'],
          'pool_uuid': _required(pool, 'PoolUUID'),
          'items': [
            for (final id in {
              for (final item in (pool['PoolContents'] as List).cast<Map<String, dynamic>>())
                _required(item, 'BlueprintUUID'),
            })
              {'blueprint_link': id},
          ],
        },
    ];

/// `AtMinQuality` → `at_min_quality`, all the way down.
Object? _snakeKeys(Object? json) => switch (json) {
      Map() => {
          for (final e in json.entries) (e.key as String).split(_capital).join('_').toLowerCase(): _snakeKeys(e.value),
        },
      List() => [for (final v in json) _snakeKeys(v)],
      _ => json,
    };

final _capital = RegExp('(?<=[a-z0-9])(?=[A-Z])');

String _required(Map<String, dynamic> json, String key) => switch (json[key]) {
      final String v when v.isNotEmpty => v,
      final v => throw FormatException('the game file extract changed shape: $key is $v'),
    };
