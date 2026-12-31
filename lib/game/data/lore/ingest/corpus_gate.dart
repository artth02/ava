/// The quality gate a corpus build must pass before anyone uses it
/// (`docs/lore-corpus-sources.md`): its rules, and the report a person
/// reads. `tool/lore/check_corpus.dart` runs the checks and calls these.
///
/// Pure Dart, no I/O.
library;

import 'dart:convert';

import '../../db/universe_part.dart';
import 'corpus_build.dart';
import 'field_log.dart';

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

  /// "shrink", "fields", "simulator", "questions", …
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

/// How many of a field's values may be unreadable ([FieldLog]) before the
/// build stops: a hundredth of them, and never for fewer than
/// [kMinUnreadable] (one odd radar among 66 is one odd radar; the report
/// names it).
const double kMaxUnreadable = 0.01;
const int kMinUnreadable = 5;

/// How much of a field may be gone since the last good build before this one
/// stops: a tenth of the share of rows that had it. Fields fewer than
/// [kMinFilled] rows had are too few to tell from a patch.
const double kMaxFieldLoss = 0.10;
const int kMinFilled = 20;

/// How many rows of a kind have a field, of how many there are.
typedef FieldFill = ({int filled, int rows});

/// Fields a source now gives in a shape the importer can't read. [accepted]
/// names fields the person running it looked at ("item.grade").
List<GateFinding> unreadableFindings(Map<String, FieldCount> fields, {Set<String> accepted = const {}}) => [
      for (final MapEntry(key: field, value: count) in fields.entries)
        if (count.unreadable >= kMinUnreadable && count.unreadable > count.values * kMaxUnreadable)
          GateFinding('fields', '${unreadableNote(field, count)}${accepted.contains(field) ? ': accepted' : ''}',
              stops: !accepted.contains(field)),
    ];

/// "item.grade: 1 of 9,431 values unreadable (ARMR_ANVL_Liberator = 5)".
String unreadableNote(String field, FieldCount count) =>
    '$field: ${count.unreadable} of ${count.values} values unreadable (${count.examples.join('; ')})';

/// Fields that far fewer rows of a kind have than in the last good build, by
/// "shield.size" or "ship.speedScm": the source renamed or dropped one, which
/// no reader can notice. It goes by the share of rows, so a patch that adds or
/// removes things changes nothing. [accepted] as in [unreadableFindings].
List<GateFinding> fillFindings(
  Map<String, FieldFill> before,
  Map<String, FieldFill> after, {
  Set<String> accepted = const {},
}) {
  final out = <GateFinding>[];
  for (final MapEntry(key: field, value: was) in before.entries) {
    if (was.filled < kMinFilled) continue;
    final now = after[field] ?? (filled: 0, rows: 0);
    // As many have it as before: the patch added rows of a sort that never
    // does (5.0.0's 123 components without a gun's or a part's stats).
    if (now.filled >= was.filled * (1 - kMaxFieldLoss)) continue;
    final had = was.filled / was.rows;
    final has = now.rows == 0 ? 0.0 : now.filled / now.rows;
    if (has >= had * (1 - kMaxFieldLoss)) continue;
    final ok = accepted.contains(field);
    out.add(GateFinding(
        'fields',
        '$field: ${now.filled} of ${now.rows} have it, was ${was.filled} of ${was.rows} '
            '(${_pct(had)} → ${_pct(has)})${ok ? ': accepted' : ''}',
        stops: !ok));
  }
  return out;
}

/// What one of our ids names: the game's uuid for it and its name.
typedef IdMeaning = ({String? uuid, String nameNorm});

/// Ids (by "item KLWE_LaserRepeater_S3") that no longer mean what they meant
/// in the last good build. The pilot's profile keeps these ids, so one that
/// now names another thing would put it in their hangar. Another uuid *and*
/// another name is another thing; either alone is the source renaming or
/// re-keying the same one. [accepted]: the person running it looked.
List<GateFinding> idFindings(
  Map<String, IdMeaning> before,
  Map<String, IdMeaning> after, {
  bool accepted = false,
}) => [
      for (final MapEntry(key: id, value: was) in before.entries)
        if (after[id] case final now?
            when was.uuid != null && now.uuid != null && was.uuid != now.uuid && was.nameNorm != now.nameNorm)
          GateFinding('ids', '$id was "${was.nameNorm}", is "${now.nameNorm}"${accepted ? ': accepted' : ''}',
              stops: !accepted),
    ];

/// The share of the pricing feed's item rows that must find an item of ours.
const double kMinItemRowsMatched = 0.80;

/// How many times over a price may change before it counts as a jump, and the
/// share of prices that may jump.
const double kPriceJump = 10;
const double kMaxPriceJumps = 0.05;

/// What the online half's prices must hold: none at or below zero
/// ([badPrices]: the feed's negative ones, dropped before writing), enough
/// rows matched, and no mass jump since [before]. Prices are keyed by
/// "terminal item side".
List<GateFinding> priceFindings({
  required Map<String, double> before,
  required Map<String, double> after,
  required List<String> badPrices,
  required int itemRows,
  required int itemRowsMatched,
}) {
  final zero = [for (final e in after.entries) if (e.value <= 0) e.key];
  final shared = [for (final k in after.keys) if (before[k] != null) k];
  final jumps = [
    for (final k in shared)
      if (after[k]! > before[k]! * kPriceJump || after[k]! * kPriceJump < before[k]!) k,
  ];
  final matched = itemRows == 0 ? 0.0 : itemRowsMatched / itemRows;
  return [
    if (zero.isNotEmpty || badPrices.isNotEmpty)
      GateFinding('prices', '${zero.length + badPrices.length} prices at or below zero: '
          '${[...badPrices, ...zero].take(5).join('; ')}', stops: true),
    if (matched < kMinItemRowsMatched)
      GateFinding('prices', 'only $itemRowsMatched of $itemRows item rows (${_pct(matched)}) name an item we have, '
          'the limit is ${_pct(kMinItemRowsMatched)}', stops: true),
    if (shared.isNotEmpty && jumps.length / shared.length > kMaxPriceJumps)
      GateFinding('prices', '${jumps.length} of ${shared.length} prices moved more than '
          '${kPriceJump.round()}x, the first: ${jumps.take(3).join('; ')}', stops: true),
  ];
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

/// What the question corpus got wrong, read from its output: the questions,
/// lookups and stat phrases it marks "[BROKEN]". Null when it never reached
/// its end (it crashed, or didn't compile), so nothing can be told from it.
Set<String>? brokenQuestions(String output) {
  final lines = const LineSplitter().convert(output);
  if (!lines.any((l) => l.startsWith('[ASKED] '))) return null;
  return {
    for (final l in lines)
      if (l.startsWith('[BROKEN] ')) l.substring('[BROKEN] '.length).trim(),
  };
}

/// Whether a failing question corpus ([now]) stops a build. A new online half
/// is judged by what it broke: [before] is the same corpus asked of the same
/// game half with the last good online half, and what already failed there
/// (the code's questions run ahead of the published game data: "How big is
/// the Gladius?" held back twelve days of prices) is reported, not stopped on.
/// Without [before], or when either run says nothing, any failure stops.
List<GateFinding> questionFindings(String now, {String? before}) {
  const all = GateFinding('questions', 'the question corpus fails against these halves', stops: true);
  final broken = brokenQuestions(now);
  final already = before == null ? null : brokenQuestions(before);
  if (broken == null || broken.isEmpty || already == null) return const [all];
  final fresh = broken.difference(already);
  final known = broken.intersection(already);
  return [
    if (fresh.isNotEmpty) GateFinding('questions', 'newly failing: ${fresh.join('; ')}', stops: true),
    if (known.isNotEmpty)
      GateFinding('questions', 'failed with the last good online half too: ${known.join('; ')}', stops: false),
  ];
}

/// The numbers a patch changed under the question corpus' answers, from its
/// output: "What's the Gladius DPS?: was 1,944.5, now …".
List<String> movedNumbers(String output) => [
      for (final l in const LineSplitter().convert(output))
        if (l.startsWith('[MOVED] ')) l.substring('[MOVED] '.length).trim(),
    ];

String _pct(double share) => '${(share * 100).toStringAsFixed(share * 100 < 10 ? 1 : 0)}%';

/// `report.md`: what changed and whether the build may be used, readable in
/// a minute. [last] is each half's last good build; [notes] is what a person
/// should read but nothing stops on (mining stats Strata disagrees with, shop
/// names that matched nothing).
String renderReport({
  required List<CorpusBuildManifest> builds,
  required Map<UniversePart, CorpusBuildManifest> last,
  required Map<String, SimStat>? sim,
  required Map<String, SimStat>? lastSim,
  required bool questionsPassed,
  required List<GateFinding> findings,
  List<String> notes = const [],
}) {
  final stops = findings.where((f) => f.stops).toList();
  final questions = questionsPassed
      ? 'passed'
      : findings.any((f) => f.check == 'questions') && !stops.any((f) => f.check == 'questions')
          ? 'nothing new fails (see questions.txt)'
          : '**failed** (see questions.txt)';
  final b = StringBuffer()
    ..writeln('# Corpus build: ${stops.isEmpty ? 'PASSED' : 'STOPPED'}')
    ..writeln();
  for (final build in builds) {
    final was = last[build.part];
    b
      ..writeln('- **${build.buildId}**: game ${build.gameVersion}'
          '${was == null ? ' (first checked build)' : was.gameVersion == build.gameVersion ? ' (unchanged)' : ' (was ${was.gameVersion})'}'
          ', sources fetched ${build.sourceBuiltAt.toUtc().toIso8601String()}'
          '${build.sourceRevision == null ? '' : ', extract ${build.sourceRevision!.substring(0, 10)}'}')
      ..writeln('  - ${build.bytes} bytes, SHA-256 `${build.sha256}`')
      ..writeln('  - embeddings: ${build.chunksEmbedded} computed, ${build.chunksReused} kept from the last build');
    if (build.changelog case final log? when log.isNotEmpty) {
      b.writeln('  - the patch: ${_changes(log)}');
    }
  }
  b
    ..writeln()
    ..writeln(stops.isEmpty ? '## Nothing stopped the build' : '## Why it stopped');
  for (final f in stops) {
    b.writeln('- **${f.check}**: ${f.message}');
  }
  final accepted = findings.where((f) => !f.stops).toList();
  if (accepted.isNotEmpty) {
    b
      ..writeln()
      ..writeln('Accepted:');
    for (final f in accepted) {
      b.writeln('- ${f.check}: ${f.message}');
    }
  }

  b
    ..writeln()
    ..writeln('## Checks')
    ..writeln('- Integrity (every reference resolves): passed, enforced by stage 1')
    ..writeln('- Question corpus against both halves: $questions')
    ..writeln('- Coverage and names: see audit.txt (informational)');

  for (final build in builds) {
    final was = last[build.part]?.counts;
    b
      ..writeln()
      ..writeln('## Rows, ${build.part!.name} half')
      ..writeln('| Table | Last good | Now | Change |')
      ..writeln('|---|---:|---:|---:|');
    for (final t in {...build.counts.keys, ...?was?.keys}.toList()..sort()) {
      final now = build.counts[t] ?? 0;
      final before = was?[t];
      final change = before == null ? 'new' : now == before ? '=' : '${now > before ? '+' : ''}${now - before}';
      b.writeln('| $t | ${before ?? '-'} | $now | $change |');
    }
  }

  if (sim != null) {
    b
      ..writeln()
      ..writeln('## Loadout simulator (ships matching the published totals within 1%)')
      ..writeln('| Stat | Last good | Now |')
      ..writeln('|---|---:|---:|');
    for (final e in sim.entries) {
      final was = lastSim?[e.key];
      b.writeln('| ${e.key} | ${was == null ? '-' : '${was.within1}/${was.ships}'} | '
          '${e.value.within1}/${e.value.ships} |');
    }
  }
  if (notes.isNotEmpty) {
    b
      ..writeln()
      ..writeln('## Worth a look (nothing stops on these)');
    for (final n in notes) {
      b.writeln('- $n');
    }
  }
  return b.toString();
}

/// "item +12 -3 ~140, vehicle +1" from the API's change counts.
String _changes(Map<String, dynamic> changelog) => [
      for (final e in changelog.entries)
        if (e.value case final Map<String, dynamic> c)
          [
            e.key,
            if (c['added'] case final int n when n > 0) '+$n',
            if (c['removed'] case final int n when n > 0) '-$n',
            if (c['modified'] case final int n when n > 0) '~$n',
          ].join(' '),
    ].where((s) => s.contains(' ')).join(', ');
