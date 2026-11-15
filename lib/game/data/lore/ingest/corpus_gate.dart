/// The quality gate a corpus build must pass before anyone uses it (phase 2
/// of `docs/corpus-refresh-plan.md`): its rules, and the report a person
/// reads. `tool/lore/check_corpus.dart` runs the checks and calls these.
///
/// Pure Dart, no I/O.
library;

import 'corpus_build.dart';

/// How much a table may shrink since the last good build before the build
/// stops (decided 2026-10-25). Growth never stops a build, and any table
/// down to zero rows always does. A table not named here only has the zero
/// rule.
const Map<String, double> kShrinkLimits = {
  'ships': 0.05,
  'items': 0.05,
  'commodities': 0.05,
  'locations': 0.05,
  'blueprints': 0.10,
  'missions': 0.10,
  'shop_inventory': 0.15,
};

/// How far the share of ships a simulator stat matches (within 1%) may fall
/// before the build stops: two percentage points, a ship or so of noise
/// either way.
const double kSimShareDrop = 0.02;

/// One thing the gate found. [stops] means the build must not be used.
class GateFinding {
  const GateFinding(this.check, this.message, {required this.stops});

  /// "shrink", "simulator", "questions", …
  final String check;
  final String message;
  final bool stops;
}

/// Tables that shrank too much, or emptied, since [before] (the last good
/// build's counts; empty for a first build). A table in [accepted] (the
/// person running it said the patch really removed that much) is reported,
/// not stopped on. A table can never be accepted down to zero.
List<GateFinding> shrinkFindings(
  Map<String, int> before,
  Map<String, int> after, {
  Set<String> accepted = const {},
}) {
  final out = <GateFinding>[];
  for (final table in ({...before.keys, ...after.keys}.toList()..sort())) {
    final now = after[table] ?? 0;
    final was = before[table];
    if (now == 0) {
      out.add(GateFinding('shrink', '$table is empty${was == null ? '' : ' (was $was)'}', stops: true));
      continue;
    }
    final limit = kShrinkLimits[table];
    if (was == null || was == 0 || limit == null) continue;
    final drop = (was - now) / was;
    if (drop <= limit) continue;
    final what = '$table dropped ${_pct(drop)} ($was → $now, limit ${_pct(limit)})';
    out.add(accepted.contains(table)
        ? GateFinding('shrink', '$what: accepted as a real removal', stops: false)
        : GateFinding('shrink', what, stops: true));
  }
  return out;
}

/// One simulator stat as `sim_check.dart --json` writes it.
typedef SimStat = ({int ships, int within1, int within5});

/// Reads `sim_check.dart --json`'s output; throws [FormatException] on
/// anything else.
Map<String, SimStat> simStatsFromJson(Map<String, dynamic> json) => {
      for (final e in json.entries)
        e.key: switch (e.value) {
          {'ships': final int s, 'within1': final int w1, 'within5': final int w5} =>
            (ships: s, within1: w1, within5: w5),
          _ => throw FormatException('sim.json: "${e.key}" is not a stat'),
        },
    };

/// Simulator stats whose share of matching ships fell more than
/// [kSimShareDrop] since [before], or that disappeared.
List<GateFinding> simFindings(Map<String, SimStat> before, Map<String, SimStat> after) {
  final out = <GateFinding>[];
  for (final e in before.entries) {
    final now = after[e.key];
    if (now == null || now.ships == 0) {
      out.add(GateFinding('simulator', '"${e.key}" has no ships to compare any more', stops: true));
      continue;
    }
    final was = e.value.ships == 0 ? 0.0 : e.value.within1 / e.value.ships;
    final share = now.within1 / now.ships;
    if (was - share > kSimShareDrop) {
      out.add(GateFinding(
          'simulator',
          '"${e.key}" matches ${now.within1}/${now.ships} ships, was '
              '${e.value.within1}/${e.value.ships} (${_pct(was)} → ${_pct(share)})',
          stops: true));
    }
  }
  return out;
}

String _pct(double share) => '${(share * 100).toStringAsFixed(share * 100 < 10 ? 1 : 0)}%';

/// `report.md`: what changed and whether the build may be used, readable in
/// a minute.
String renderReport({
  required CorpusBuildManifest build,
  required CorpusBuildManifest? lastGood,
  required Map<String, SimStat> sim,
  required Map<String, SimStat>? lastGoodSim,
  required bool questionsPassed,
  required List<GateFinding> findings,
}) {
  final stops = findings.where((f) => f.stops).toList();
  final b = StringBuffer()
    ..writeln('# Corpus build: ${stops.isEmpty ? 'PASSED' : 'STOPPED'}')
    ..writeln()
    ..writeln('- Game version: **${build.gameVersion}**'
        '${lastGood == null ? ' (first checked build)' : lastGood.gameVersion == build.gameVersion ? ' (unchanged)' : ' (was ${lastGood.gameVersion})'}')
    ..writeln('- Built: ${build.dbBuiltAt.toUtc().toIso8601String()}, sources fetched '
        '${build.sourceBuiltAt.toUtc().toIso8601String()}')
    ..writeln('- File: ${build.bytes} bytes, SHA-256 `${build.sha256}`')
    ..writeln('- Embeddings: ${build.chunksEmbedded} computed, ${build.chunksReused} kept from the last build')
    ..writeln();

  b.writeln(stops.isEmpty ? '## Nothing stopped the build' : '## Why it stopped');
  for (final f in stops) {
    b.writeln('- **${f.check}**: ${f.message}');
  }
  final notes = findings.where((f) => !f.stops).toList();
  if (notes.isNotEmpty) {
    b
      ..writeln()
      ..writeln('Accepted:');
    for (final f in notes) {
      b.writeln('- ${f.check}: ${f.message}');
    }
  }

  b
    ..writeln()
    ..writeln('## Checks')
    ..writeln('- Integrity (every reference resolves): passed, enforced by stage 1')
    ..writeln('- Question corpus against this database: ${questionsPassed ? 'passed' : '**failed** (see questions.txt)'}')
    ..writeln('- Coverage and names: see audit.txt (informational)')
    ..writeln()
    ..writeln('## Rows')
    ..writeln('| Table | Last good | Now | Change |')
    ..writeln('|---|---:|---:|---:|');
  final tables = {...build.counts.keys, ...?lastGood?.counts.keys}.toList()..sort();
  for (final t in tables) {
    final now = build.counts[t] ?? 0;
    final was = lastGood?.counts[t];
    final change = was == null ? 'new' : now == was ? '=' : '${now > was ? '+' : ''}${now - was}';
    b.writeln('| $t | ${was ?? '-'} | $now | $change |');
  }

  b
    ..writeln()
    ..writeln('## Loadout simulator (ships matching the published totals within 1%)')
    ..writeln('| Stat | Last good | Now |')
    ..writeln('|---|---:|---:|');
  for (final e in sim.entries) {
    final was = lastGoodSim?[e.key];
    b.writeln('| ${e.key} | ${was == null ? '-' : '${was.within1}/${was.ships}'} | '
        '${e.value.within1}/${e.value.ships} |');
  }
  return b.toString();
}
