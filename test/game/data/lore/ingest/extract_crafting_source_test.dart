import 'package:ava/game/data/lore/ingest/extract_crafting_source.dart';
import 'package:ava/game/data/lore/ingest/star_citizen_wiki_source.dart';
import 'package:flutter_test/flutter_test.dart';

/// One modifier as the extract writes it, cut down from 4.10.3.
Map<String, dynamic> _modifier(String key, double low, double high) => {
      'Key': key,
      'QualityRange': {'Min': 0, 'Max': 1000},
      'ModifierRange': {'AtMinQuality': low, 'AtMaxQuality': high},
    };

void main() {
  test('a blueprint\'s quality curve reads the same from the extract as from its API page', () {
    final fromExtract = blueprintDetails([
      {
        'UUID': 'bp-1',
        'Key': 'BP_CRAFT_AMRS_LaserCannon_S1',
        'Tiers': [
          {
            'TierIndex': 0,
            'Requirements': {
              'Kind': 'root',
              'Children': [
                {'Kind': 'group', 'Key': 'EMITTER', 'Modifiers': [_modifier('weapon_damage', 0.95, 1.05)]},
                {
                  'Kind': 'group',
                  'Key': 'FRAME',
                  'Modifiers': [
                    {
                      'Key': 'health_maxhealth',
                      'ValueSegments': [
                        {'QualityMin': 0, 'QualityMax': 500, 'ModifierAtStart': 0.85, 'ModifierAtEnd': 1},
                        {'QualityMin': 500, 'QualityMax': 1000, 'ModifierAtStart': 1, 'ModifierAtEnd': 1.15},
                      ],
                    },
                  ],
                },
              ],
            },
          },
        ],
      },
    ]);
    final fromApi = {
      'uuid': 'bp-1',
      'tiers': [
        {
          'requirements': {
            'kind': 'root',
            'children': [
              {
                'kind': 'group',
                'modifiers': [
                  {
                    'key': 'weapon_damage',
                    'quality_range': {'min': 0, 'max': 1000},
                    'modifier_range': {'at_min_quality': 0.95, 'at_max_quality': 1.05},
                  },
                ],
              },
              {
                'kind': 'group',
                'modifiers': [
                  {
                    'key': 'health_maxhealth',
                    'value_segments': [
                      {'quality_min': 0, 'quality_max': 500, 'modifier_at_start': 0.85, 'modifier_at_end': 1},
                      {'quality_min': 500, 'quality_max': 1000, 'modifier_at_start': 1, 'modifier_at_end': 1.15},
                    ],
                  },
                ],
              },
            ],
          },
        },
      ],
    };
    final curve = parseBlueprintQuality(fromExtract['bp-1']!)!;
    expect(curve.value, parseBlueprintQuality(fromApi)!.value);
    expect('${curve.value}', allOf(contains('weapon_damage'), contains('1.15')));
  });

  test('a mission\'s reward pools become its drops; a blueprint named twice in a pool counts once', () {
    final pools = missionPools({
      'UUID': 'mission-1',
      'Blueprints': [
        {
          'Chance': 0.5,
          'PoolUUID': 'pool-1',
          'PoolContents': [
            {'ItemName': 'Devastator Shotgun', 'ItemUUID': 'item-1', 'BlueprintUUID': 'bp-1'},
            {'ItemName': 'Killshot Rifle', 'ItemUUID': 'item-2', 'BlueprintUUID': 'bp-2'},
            {'ItemName': 'Devastator Shotgun', 'ItemUUID': 'item-1', 'BlueprintUUID': 'bp-1'},
          ],
        },
      ],
    });
    final parsed = parseMissionDrops({
      'uuid': 'mission-1',
      'title': 'Deep space hit',
      'mission_giver': 'Headhunters',
      'illegal': true,
      'blueprints': pools,
    });
    expect((parsed.mission.title, parsed.mission.giver, parsed.mission.illegal), ('Deep space hit', 'Headhunters', true));
    expect([for (final d in parsed.drops) (d.blueprintId, d.missionId, d.poolId, d.dropChance, d.poolSize)], [
      ('bp-1', 'mission-1', 'pool-1', 0.5, 2),
      ('bp-2', 'mission-1', 'pool-1', 0.5, 2),
    ]);
  });

  test('a mission without rewards has no pools; a changed shape stops the build', () {
    expect(missionPools({'UUID': 'mission-1'}), isEmpty);
    expect(() => blueprintDetails([{'Id': 'bp-1'}]), throwsFormatException);
    expect(
        () => missionPools({
              'Blueprints': [
                {'Chance': 1, 'PoolUUID': 'pool-1', 'PoolContents': [{'ItemName': 'Killshot Rifle'}]},
              ],
            }),
        throwsFormatException);
  });
}
