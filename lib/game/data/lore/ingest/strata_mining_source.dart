/// [SeekND/Strata](https://github.com/SeekND/Strata) `mining_data.json` as a
/// corpus-build-time data source. **Never called by the running app** — only
/// from `tool/lore/fetch_sources.dart`. See `docs/lore-corpus-sources.md` for
/// the attribution/no-LICENSE caveat this source ships under.
///
/// Fills `MineableSites` and the mining-relevant commodity measures
/// (`EntityAttributes`: instability, resistance, scanner signal). Every id
/// here is resolved against the *already-ingested*
/// `api.star-citizen.wiki` commodities/locations by normalized display name
/// ([normalizeName]) — Strata uses its own uppercase ore/location keys, not
/// the wiki's slugs, so name matching is the only join key available. A
/// commodity with no match is skipped and counted, never guessed.
library;

import '../../../../core/text/normalize.dart';
import 'draft_rows.dart';

String? _text(dynamic v) => (v is String && v.isNotEmpty) ? v : null;

final _yieldInNote = RegExp(r'~(\d+(?:\.\d+)?)% relative yield');

/// Reads back the percentage [strataMineableSites] writes into a site's note
/// (`"Ship mining, ~32.7% relative yield."`) — the note format is the
/// contract, kept next to the writer so the two change together. Null for a
/// note from any other source.
double? parseRelativeYield(String note) {
  final m = _yieldInNote.firstMatch(note);
  return m == null ? null : double.parse(m.group(1)!);
}

num? _num(dynamic v) => v is num ? v : null;

/// The join map both Strata joins use: each commodity's normalized display
/// name, plus its normalized wiki id where no name already claims that key.
/// Strata spells some ores its own way ("Quantanium", "Carinitepure") but
/// its keys are the game's class names, which the wiki ids share
/// (`Quantanium`, `CarinitePure`) — found by `tool/lore/audit_corpus.dart`:
/// Quantainium had no mine site and no mining stat at all.
Map<String, String> commodityJoinKeys(Iterable<CommodityDraft> commodities) {
  final keys = {for (final c in commodities) c.nameNorm: c.id};
  for (final c in commodities) {
    keys.putIfAbsent(normalizeName(c.id), () => c.id);
  }
  return keys;
}

/// Strata's `scanner_signals[].tier` values that are a rarity. The others
/// ("fps", "vehicle") name the mining method, not how rare the ore is.
const _rarityTiers = {'common', 'uncommon', 'rare', 'epic', 'legendary'};

/// Mining stats ([Measure.miningInstability], [Measure.miningResistance],
/// [Measure.scannerSignal], and [Measure.rarity] from the scanner-signal
/// tiers, each only when Strata has it) for every ore that matches an
/// already-ingested commodity ([commodityIdByNormName], built by
/// [commodityJoinKeys]); an ore with no match is skipped, never guessed.
///
/// The scanner signal is the mean of every `scanner_signals` entry whose
/// `ore_hint` names this ore (an ore can have several entries across mining
/// context/tier) — a defensible single number, not invented precision; the
/// per-context breakdown is out of scope for now.
///
/// Strata can list one ore once per mining method (`CARINITE` for hand
/// mining, `CARINITE_vehicle` for ROC) under the same display name: the
/// first entry's value wins per measure, and [onConflict] is told about any
/// later entry that disagrees — never two rows for one measure.
List<AttributeDraft> strataCommodityAttributes(
  Map<String, dynamic> miningData, {
  required Map<String, String> commodityIdByNormName,
  void Function(String tag)? onConflict,
}) {
  final oreElements = (miningData['ore_elements'] as Map?)?.cast<String, dynamic>() ?? const {};
  final scannerSignals =
      (miningData['scanner_signals'] as Map?)?.cast<String, dynamic>() ?? const {};

  final signalsByOreKey = <String, List<num>>{};
  final tiersByOreKey = <String, Set<String>>{};
  for (final raw in scannerSignals.values) {
    if (raw is! Map) continue;
    final oreHint = _text(raw['ore_hint'] as String?);
    if (oreHint == null) continue;
    final value = _num(raw['signal_value']);
    if (value != null) signalsByOreKey.putIfAbsent(oreHint, () => []).add(value);
    final tier = _text(raw['tier'] as String?)?.toLowerCase();
    if (tier != null && _rarityTiers.contains(tier)) {
      tiersByOreKey.putIfAbsent(oreHint, () => {}).add(tier);
    }
  }

  final kept = <(String, Measure), AttributeDraft>{};
  for (final entry in oreElements.entries) {
    final el = entry.value;
    if (el is! Map) continue;
    final displayName = _text(el['display_name'] as String?);
    if (displayName == null) continue;
    final id = commodityIdByNormName[normalizeName(displayName)];
    if (id == null) continue;

    final signals = signalsByOreKey[entry.key];
    // One rarity per ore, or none: disagreeing tiers are reported, never
    // picked between.
    final tiers = tiersByOreKey[entry.key] ?? const <String>{};
    if (tiers.length > 1) {
      onConflict?.call('$id rarity: ${entry.key} has tiers ${(tiers.toList()..sort()).join('/')}, '
          'none kept');
    }
    final rarity = tiers.length == 1
        ? '${tiers.single[0].toUpperCase()}${tiers.single.substring(1)}'
        : null;
    AttributeDraft? number(Measure m, Object? raw) =>
        AttributeDraft.number(EntityKind.commodity, id, m, raw);
    for (final a in [
      ?number(Measure.miningInstability, el['instability']),
      ?number(Measure.miningResistance, el['resistance']),
      if (signals != null && signals.isNotEmpty)
        ?number(Measure.scannerSignal, signals.reduce((a, b) => a + b) / signals.length),
      ?AttributeDraft.text(EntityKind.commodity, id, Measure.rarity, rarity),
    ]) {
      final first = kept.putIfAbsent((id, a.measure), () => a);
      if (!identical(first, a) && first.value != a.value) {
        onConflict?.call('$id ${a.measure.name}: kept ${first.value}, '
            '${entry.key} says ${a.value}');
      }
    }
  }
  return kept.values.toList();
}

/// New [LocationDraft]s for Strata locations with no existing match —
/// asteroid belts, Lagrange points and clusters the wiki's `/api/starsystems`
/// never produces rows for (it only covers systems, not sites inside them).
/// Id-prefixed `strata_` to avoid colliding with a wiki id. `kind` is
/// Strata's own free-text `type` (`asteroid_belt`, `lagrange`, `cluster`,
/// ...) — [Locations.kind] is already a free-text column, so this needs no
/// schema change, just wider values than the doc comment's original list.
List<LocationDraft> strataNewLocations(
  Map<String, dynamic> miningData, {
  required Set<String> knownNormNames,
  required Map<String, String> systemIdByNormName,
}) {
  final locations = (miningData['locations'] as Map?)?.cast<String, dynamic>() ?? const {};
  final out = <LocationDraft>[];
  final seen = <String>{};
  for (final entry in locations.entries) {
    final meta = entry.value;
    if (meta is! Map) continue;
    final displayName = _text(meta['display_name'] as String?);
    if (displayName == null) continue;
    final norm = normalizeName(displayName);
    if (knownNormNames.contains(norm) || !seen.add(norm)) continue;

    final system = _text(meta['system'] as String?);
    out.add(LocationDraft(
      id: 'strata_${entry.key.toLowerCase()}',
      name: displayName,
      nameNorm: norm,
      kind: _text(meta['type'] as String?) ?? 'location',
      parentId: system != null ? systemIdByNormName[normalizeName(system)] : null,
    ));
  }
  return out;
}

/// `location_ores` → one [MineableSiteDraft] per (ore, location, mining
/// method) triple, resolved against the full (wiki + [strataNewLocations])
/// location map and the wiki commodity map. `onSkip` is called with a short
/// tag for every ore or location Strata names that has no match — logged and
/// counted by the caller, never silently dropped or fuzzy-guessed.
List<MineableSiteDraft> strataMineableSites(
  Map<String, dynamic> miningData, {
  required Map<String, String> commodityIdByNormName,
  required Map<String, String> locationIdByNormName,
  void Function(String tag)? onSkip,
}) {
  final oreElements = (miningData['ore_elements'] as Map?)?.cast<String, dynamic>() ?? const {};
  final displayNameByOreKey = <String, String>{
    for (final e in oreElements.entries)
      if (e.value is Map && _text((e.value as Map)['display_name'] as String?) != null)
        e.key: (e.value as Map)['display_name'] as String,
  };

  final locations = (miningData['locations'] as Map?)?.cast<String, dynamic>() ?? const {};
  final locationOres = (miningData['location_ores'] as Map?)?.cast<String, dynamic>() ?? const {};

  const methodLabels = {
    'ship': 'Ship mining',
    'vehicle': 'Vehicle (ROC) mining',
    'fps': 'Hand mining',
  };

  final out = <MineableSiteDraft>[];
  for (final entry in locationOres.entries) {
    final locMeta = locations[entry.key];
    final displayName =
        locMeta is Map ? _text(locMeta['display_name'] as String?) : null;
    final locationId = locationIdByNormName[normalizeName(displayName ?? entry.key)];
    if (locationId == null) {
      onSkip?.call('location:${entry.key}');
      continue;
    }

    final oresByMethod = (entry.value as Map?)?['ores'];
    if (oresByMethod is! Map) continue;
    for (final methodEntry in oresByMethod.entries) {
      final oreList = methodEntry.value;
      if (oreList is! List) continue;
      final methodLabel = methodLabels[methodEntry.key] ?? '${methodEntry.key} mining';
      for (final oreRaw in oreList) {
        if (oreRaw is! Map) continue;
        final oreKey = _text(oreRaw['ore'] as String?);
        if (oreKey == null) continue;
        final oreName = displayNameByOreKey[oreKey] ?? oreKey;
        final commodityId = commodityIdByNormName[normalizeName(oreName)];
        if (commodityId == null) {
          onSkip?.call('commodity:$oreKey');
          continue;
        }
        final prob = _num(oreRaw['relative_probability']);
        final note = prob != null
            ? '$methodLabel, ~${prob.toStringAsFixed(1)}% relative yield.'
            : '$methodLabel.';
        out.add(MineableSiteDraft(
          commodityId: commodityId,
          locationId: locationId,
          note: note,
        ));
      }
    }
  }
  return out;
}
