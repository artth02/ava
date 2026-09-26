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
import '../../../domain/lore/lore_entities.dart' show SiteMethod;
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

/// The method label a site's note opens with ([strataMineableSites]'s
/// `methodLabels`), read back; null for a note that names none.
SiteMethod? parseSiteMethod(String note) {
  final n = note.toLowerCase();
  if (n.startsWith('ship mining')) return SiteMethod.ship;
  if (n.startsWith('vehicle (roc) mining')) return SiteMethod.roc;
  if (n.startsWith('hand mining')) return SiteMethod.hand;
  if (n.startsWith('harvest')) return SiteMethod.harvest;
  if (n.startsWith('remains')) return SiteMethod.remains;
  return null;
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
///
/// Also adds Strata's `planets` a mining site hangs under but that aren't
/// sites themselves (ArcCorp, Crusader, Pyro V…), and parents every new
/// location on its Strata `parent` code (Magda → Hurston, Adir → Pyro V,
/// Yela Belt → Yela), falling back to the system when there's none — the tree
/// "closest spots" answers walk. A parent code that names nothing is reported
/// through [onUnresolvedParent] and the system is used instead.
List<LocationDraft> strataNewLocations(
  Map<String, dynamic> miningData, {
  required Map<String, String> knownIdByNormName,
  required Map<String, String> systemIdByNormName,
  void Function(String tag)? onUnresolvedParent,
}) {
  final locations = (miningData['locations'] as Map?)?.cast<String, dynamic>() ?? const {};
  final planets = (miningData['planets'] as Map?)?.cast<String, dynamic>() ?? const {};

  // Pass 1: every Strata code (planet or site) -> the id its row has, new or
  // already ingested under the same name.
  final idByCode = <String, String>{};
  final pending = <({String code, String name, String norm, String kind, String? system, String? parent})>[];
  final newIdByNorm = <String, String>{};
  void consider(String code, Map<dynamic, dynamic> meta, String nameKey, String defaultKind) {
    final displayName = _text(meta[nameKey] as String?);
    if (displayName == null) return;
    final norm = normalizeName(displayName);
    // Already ingested, or the same body under a second code ("HUR" is both
    // a planet and a mining site): one row, every code points at it.
    final existing = knownIdByNormName[norm] ?? newIdByNorm[norm];
    if (existing != null) {
      idByCode[code] = existing;
      return;
    }
    final id = 'strata_${code.toLowerCase()}';
    idByCode[code] = newIdByNorm[norm] = id;
    pending.add((
      code: code,
      name: displayName,
      norm: norm,
      kind: _text(meta['type'] as String?) ?? defaultKind,
      system: _text(meta['system'] as String?),
      parent: _text(meta['parent'] as String?),
    ));
  }

  for (final e in planets.entries) {
    if (e.value is Map) consider(e.key, e.value as Map, 'name', 'planet');
  }
  for (final e in locations.entries) {
    if (e.value is Map) consider(e.key, e.value as Map, 'display_name', 'location');
  }

  // Pass 2: parents, now that every code has an id.
  return [
    for (final p in pending)
      LocationDraft(
        id: 'strata_${p.code.toLowerCase()}',
        name: p.name,
        nameNorm: p.norm,
        kind: p.kind,
        parentId: _parentOf(p.code, p.parent, p.system, idByCode, systemIdByNormName,
            onUnresolvedParent),
      ),
  ];
}

String? _parentOf(String code, String? parentCode, String? system, Map<String, String> idByCode,
    Map<String, String> systemIdByNormName, void Function(String tag)? onUnresolved) {
  final systemId = system == null ? null : systemIdByNormName[normalizeName(system)];
  if (parentCode == null) return systemId;
  final parentId = idByCode[parentCode];
  if (parentId == null) onUnresolved?.call('$code -> $parentCode');
  return parentId ?? systemId;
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
