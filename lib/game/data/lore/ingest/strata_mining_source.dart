/// [SeekND/Strata](https://github.com/SeekND/Strata) `mining_data.json` as a
/// corpus-build-time data source. **Never called by the running app** — only
/// from `tool/lore/fetch_sources.dart`. See `docs/lore-corpus-sources.md` for
/// the attribution/no-LICENSE caveat this source ships under.
///
/// Fills `MineableSites` and the mining-relevant commodity facts
/// (`DriftLoreRepository._commoditySpecFacts`) — a table and a fact class
/// that already existed and were already tested, just never populated (see
/// `docs/lore-corpus-sources.md`'s former "Not sourced from anywhere yet"
/// note). Every id here is resolved against the *already-ingested*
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

/// `normalizeName(ore display name) -> {mining_instability, mining_resistance,
/// scanner_signal}` (each present only when Strata has it). Callers merge
/// this into the matching [CommodityDraft.specsJson] — decode, merge, encode
/// — rather than overwrite, since the wiki source already wrote
/// `commodity_groups` there.
///
/// `scanner_signal` is the mean of every `scanner_signals` entry whose
/// `ore_hint` names this ore (an ore can have several entries across mining
/// context/tier) — a defensible single number, not invented precision; the
/// per-context breakdown is out of scope for now.
Map<String, Map<String, num>> strataCommoditySpecs(Map<String, dynamic> miningData) {
  final oreElements = (miningData['ore_elements'] as Map?)?.cast<String, dynamic>() ?? const {};
  final scannerSignals =
      (miningData['scanner_signals'] as Map?)?.cast<String, dynamic>() ?? const {};

  final signalsByOreKey = <String, List<num>>{};
  for (final raw in scannerSignals.values) {
    if (raw is! Map) continue;
    final oreHint = _text(raw['ore_hint'] as String?);
    final value = _num(raw['signal_value']);
    if (oreHint == null || value == null) continue;
    signalsByOreKey.putIfAbsent(oreHint, () => []).add(value);
  }

  final out = <String, Map<String, num>>{};
  for (final entry in oreElements.entries) {
    final el = entry.value;
    if (el is! Map) continue;
    final displayName = _text(el['display_name'] as String?);
    if (displayName == null) continue;

    final specs = <String, num>{};
    final instability = _num(el['instability']);
    if (instability != null) specs['mining_instability'] = instability;
    final resistance = _num(el['resistance']);
    if (resistance != null) specs['mining_resistance'] = resistance;
    final signals = signalsByOreKey[entry.key];
    if (signals != null && signals.isNotEmpty) {
      specs['scanner_signal'] = signals.reduce((a, b) => a + b) / signals.length;
    }
    if (specs.isNotEmpty) out[normalizeName(displayName)] = specs;
  }
  return out;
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
