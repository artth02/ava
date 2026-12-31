/// Mining stats straight from the game's files, through the wiki team's
/// public extract of them (`StarCitizenWiki/scunpacked-data`): instability
/// and resistance per ore (`resources/commodities.json`), scanner signature
/// and rarity per rock (`resources/resources.json`). Build time only.
///
/// The extract is pinned to one commit, so two builds of the same revision
/// read the same numbers. Strata's community table, the source before this,
/// is now a cross-check ([miningDifferences]).
library;

import 'draft_rows.dart';

String? _text(Object? v) => v is String && v.isNotEmpty ? v : null;

/// A rock a pilot scans for one ore, by its class: "MineableRock_AsteroidRare_Bexalite",
/// "MineableRock_FPS_Hadanite". The other mineable classes are plain asteroid
/// types ("AsteroidCType…", a signature of their own, whatever they hold) and
/// test or template rocks.
///
/// The rarity is read from this name, not from the record's own `Tier`: on
/// 4.10.3 the two disagree for Bexalite and Corundum, and the name is the one
/// that fits the rock's signature (3,600 is in the rare band, 4,225 in the
/// common one).
final _oreRock = RegExp(r'^MineableRock_(?!test_)(?:(?:Asteroid|Surface)(Common|Uncommon|Rare|Epic|Legendary)|[A-Za-z]+)_(?!TEMPLATE)');

/// The mining measures of every commodity the extract has stats for.
///
/// An ore and what it's refined into are two commodities ("Aluminum (Ore)",
/// "Aluminum") joined by `RefinedVersionUUID`: a pilot asks about either by
/// one name, and answers keep the stats on the refined one, as before. An ore
/// with no refined version ("Hadanite") keeps its own. [commodityIdByUuid]
/// maps the game's uuids to ours; an ore it doesn't have is skipped and told
/// to [onSkip].
List<AttributeDraft> extractMiningAttributes({
  required List<Map<String, dynamic>> commodities,
  required List<Map<String, dynamic>> resources,
  required Map<String, String> commodityIdByUuid,
  void Function(String tag)? onSkip,
  void Function(String tag)? onConflict,
}) {
  // Rock signatures and rarities by the ore they hold most of.
  final signals = <String, Map<num, int>>{};
  final rarities = <String, Set<String>>{};
  for (final r in resources) {
    final signal = r['Signature'];
    final parts = (r['Composition'] as Map?)?['Parts'];
    final rock = _oreRock.firstMatch(_text(r['Key']) ?? '');
    if (rock == null || signal is! num || signal <= 0 || parts is! List) continue;
    Map? main;
    for (final p in parts.whereType<Map>()) {
      if (p['Key'] == 'InertMaterials') continue;
      final most = p['MaxPercentage'];
      if (most is num && (main == null || most > (main['MaxPercentage'] as num))) main = p;
    }
    final ore = _text(main?['ResourceTypeUUID']);
    if (ore == null) continue;
    (signals[ore] ??= {}).update(signal, (n) => n + 1, ifAbsent: () => 1);
    if (rock.group(1) case final tier?) (rarities[ore] ??= {}).add(tier);
  }

  final kept = <(String, Measure), AttributeDraft>{};
  for (final c in commodities) {
    final uuid = _text(c['UUID']);
    if (uuid == null) continue;
    final instability = c['Instability'];
    final resistance = c['Resistance'];
    final signal = signals[uuid];
    if (instability == null && resistance == null && signal == null) continue;
    final refined = _text(c['RefinedVersionUUID']);
    final id = commodityIdByUuid[refined ?? uuid];
    if (id == null) {
      onSkip?.call('${c['Key']}');
      continue;
    }
    // The number most of its rocks show, the lowest of a tie: never an
    // average, which no scanner shows (5.0.0 adds a surface rock of half the
    // signal to 14 ores).
    final shown = signal?.entries.reduce((a, b) =>
        b.value > a.value || (b.value == a.value && b.key < a.key) ? b : a).key;
    if (signal != null && signal.length > 1) {
      onConflict?.call('$id scanner signal: ${(signal.keys.toList()..sort()).join('/')}, kept $shown');
    }
    // One rarity per ore, or none: never picked between.
    final tiers = rarities[uuid] ?? const <String>{};
    if (tiers.length > 1) onConflict?.call('$id rarity: ${(tiers.toList()..sort()).join('/')}, none kept');
    final tier = tiers.length == 1 ? tiers.single : null;
    for (final a in [
      ?AttributeDraft.number(EntityKind.commodity, id, Measure.miningInstability, instability),
      ?AttributeDraft.number(EntityKind.commodity, id, Measure.miningResistance, resistance),
      ?AttributeDraft.number(EntityKind.commodity, id, Measure.scannerSignal, shown),
      ?AttributeDraft.text(EntityKind.commodity, id, Measure.rarity,
          tier),
    ]) {
      // The ore's own row wins over the refined one's (the refined metal has
      // made-up values: nobody mines it).
      if (refined != null) {
        kept[(id, a.measure)] = a;
      } else {
        kept.putIfAbsent((id, a.measure), () => a);
      }
    }
  }
  return kept.values.toList();
}

/// Where two sources' mining stats disagree, one line each, for the build
/// report: a warning, never a stop.
List<String> miningDifferences(List<AttributeDraft> game, List<AttributeDraft> community) {
  final ours = {for (final a in game) (a.entityId, a.measure): a.value};
  return [
    for (final a in community)
      if (ours[(a.entityId, a.measure)] case final v? when v != a.value)
        '${a.entityId} ${a.measure.name}: game files $v, Strata ${a.value}'
      else if (!ours.containsKey((a.entityId, a.measure)))
        '${a.entityId} ${a.measure.name}: not in the game files, Strata ${a.value}',
  ];
}

const String kExtractRepo = 'StarCitizenWiki/scunpacked-data';

/// [path] of the extract at [revision].
String extractUrl(String revision, String path) =>
    'https://raw.githubusercontent.com/$kExtractRepo/$revision/$path';

/// The newest commit of [commits] (GitHub's list, newest first) holding
/// [gameVersion]: each is titled with the version it extracts. A version is
/// corrected after it first appears, so the commit, not the version, says
/// which data a build holds. Throws when none has it.
String extractRevision(List<Map<String, dynamic>> commits, String gameVersion) {
  for (final c in commits) {
    if (_versionOf(c) == gameVersion) return c['sha'] as String;
  }
  throw StateError('$kExtractRepo has no commit for $gameVersion among its last ${commits.length}');
}

/// The same, among commits made [before] a moment; null when there is none.
String? settledRevision(List<Map<String, dynamic>> commits, String gameVersion, {required DateTime before}) {
  for (final c in commits) {
    if (_versionOf(c) != gameVersion) continue;
    final at = DateTime.parse((((c['commit'] as Map)['committer'] as Map)['date']) as String);
    if (at.isBefore(before)) return c['sha'] as String;
  }
  return null;
}

String _versionOf(Map<String, dynamic> commit) =>
    ((commit['commit'] as Map?)?['message'] as String? ?? '').split('\n').first.trim();
