/// The corpus quality gate: checks the halves built in `build/corpus/`
/// against the last ones that passed, writes `report.md`, and exits 1 when
/// they must not be used.
///
///   dart run tool/lore/check_corpus.dart [--dir build/corpus] [--part game|online|both]
///       [--channel live] [--accept-shrink items,ships]
///
/// `refresh_corpus.ps1` runs it after every build. `--part` is what was just
/// built; the other half only takes part in the questions. Checks, rules in
/// `corpus_gate.dart`:
///
/// - **Integrity**: enforced by stage 1, which fails before writing anything.
/// - **Question corpus** against both halves together (`flutter test
///   test/game/data/lore/lore_question_corpus_test.dart`, real-corpus case):
///   any failure stops it. Output in `questions.txt`. An online half alone is
///   only stopped by what it broke: when something fails, the same questions
///   are asked with the last good online half (`questions-before.txt`).
/// - **Shrink limits**: a table that lost too many rows since the last good
///   build (`kShrinkLimits`), or any empty table. `--accept-shrink` names
///   tables a patch really did shrink (or `game_ids`: the changed ids were
///   looked at; or a field as the report names it, "shield.size"): reported,
///   not stopped on.
/// - **Fields**: one the sources now write in a way the importer can't read
///   (over 1% of its values; every unreadable value is named in the report),
///   and, on the game half, one that far fewer rows of a kind have than in the
///   last good build.
/// - **Game half**: the loadout simulator (`sim_check.dart --json` into
///   `sim.json`) matching a smaller share of ships than last time, and ids
///   that now name something else.
/// - **Online half**: a price at or below zero, too few item rows matched, a
///   mass price jump.
/// - **Audit** (`audit_corpus.dart`, coverage and names): informational, in
///   `audit.txt`. Needs both halves' fetched rows, so a build of one half in CI
///   has none.
///
/// What a passing build is compared with next time is kept in
/// `<dir>/last-good/`. A folder that only has a single-file build's
/// `corpus.json` there (what CI downloads from the last release) serves as
/// the baseline for both halves, minus the two tables they share.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/data/db/universe_part.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/data/lore/ingest/corpus_gate.dart';
import 'package:ava/game/data/lore/ingest/corpus_writer.dart';
import 'package:ava/game/data/lore/ingest/field_log.dart';
import 'package:ava/game/data/lore/ingest/game_part_reader.dart';
import 'package:sqlite3/sqlite3.dart';

void _log(String s) => stderr.writeln('[check_corpus] $s');

Future<void> main(List<String> args) async {
  String? option(String name) {
    final i = args.indexOf(name);
    return i < 0 || i + 1 >= args.length ? null : args[i + 1];
  }

  final dir = option('--dir') ?? 'build/corpus';
  final channel = option('--channel') ?? kDefaultChannel;
  final accepted = {
    for (final s in (option('--accept-shrink') ?? '').split(','))
      if (s.trim().isNotEmpty) s.trim(),
  };
  final checked = switch (option('--part') ?? 'both') {
    'game' => [UniversePart.game],
    'online' => [UniversePart.online],
    'both' => UniversePart.values,
    final other => throw ArgumentError.value(other, '--part', 'game, online or both'),
  };

  final files = {for (final part in UniversePart.values) part: PartFiles(dir, part, channel: channel)};
  for (final f in files.values) {
    if (File(f.database).existsSync() && File(f.manifest).existsSync()) continue;
    _log('no ${f.database}: the halves are checked together, build it first (tool/lore/refresh_corpus.ps1)');
    exitCode = 2;
    return;
  }
  final good = {for (final part in UniversePart.values) part: PartFiles('$dir/last-good', part, channel: channel)};
  final builds = {for (final part in checked) part: _readManifest(files[part]!.manifest)!};
  final last = {for (final part in checked) part: ?_lastGood(dir, good[part]!)};

  // A field ("shield.size") is looked up once the databases are open.
  final unknown = accepted.where((s) => !s.contains('.')).toSet().difference({
    for (final m in [...builds.values, ...last.values]) ...m.counts.keys,
  });
  if (unknown.isNotEmpty) {
    _log('--accept-shrink names tables that don\'t exist: ${unknown.join(', ')}');
    exitCode = 2;
    return;
  }

  // The other tools first: once this one opens a database, its SQLite library
  // is in use and `dart run` can't put it in place again.
  if (checked.contains(UniversePart.game)) {
    _log('loadout simulator...');
    final run = await _run('dart', ['run', 'tool/lore/sim_check.dart', '$dir/normalized-game.json', '--json', '$dir/sim.json']);
    if (run.exitCode != 0) throw StateError('sim_check.dart failed:\n${run.stderr}');
  }
  if (UniversePart.values.every((part) => File('$dir/normalized-${part.name}.json').existsSync())) {
    _log('audit...');
    final audit = await _run('dart', ['run', 'tool/lore/audit_corpus.dart', dir]);
    if (audit.exitCode != 0) throw StateError('audit_corpus.dart failed:\n${audit.stderr}');
    File('$dir/audit.txt').writeAsStringSync('${audit.stdout}');
  }

  _log('question corpus against both halves...');
  final asked = await _askQuestions(
      game: files[UniversePart.game]!.database, online: files[UniversePart.online]!.database);
  File('$dir/questions.txt').writeAsStringSync(asked.output);
  final questionsPassed = asked.passed;
  final moved = movedNumbers(asked.output);
  final goodOnline = good[UniversePart.online]!.database;
  String? askedBefore;
  if (!questionsPassed && !checked.contains(UniversePart.game) && File(goodOnline).existsSync()) {
    _log('question corpus with the last good online half...');
    final before = await _askQuestions(game: files[UniversePart.game]!.database, online: goodOnline);
    askedBefore = before.output;
    File('$dir/questions-before.txt').writeAsStringSync(askedBefore);
  }

  final findings = <GateFinding>[
    for (final part in checked) ...shrinkFindings(last[part]?.counts ?? const {}, builds[part]!.counts, accepted: accepted),
  ];
  final notes = <String>[
    if (moved.isNotEmpty) 'numbers in answers that changed since the questions were written: ${moved.join('; ')}',
  ];
  Map<String, SimStat>? sim;
  Map<String, SimStat>? lastSim;
  final idsPath = '$dir/last-good/ids-$channel.json';
  Map<String, IdMeaning>? ids;
  final fields = <String>{};

  // What a half's fetch couldn't read: named in the report, and a stop when
  // it's more than the odd value.
  void checkUnreadable(Map<String, dynamic> normalized) {
    final tallies = normalized['fields'];
    if (tallies == null) {
      notes.add('fields: the ${normalized['part']} half was fetched before unreadable values were counted');
      return;
    }
    final counts = FieldLog.parse(tallies as Map<String, dynamic>);
    fields.addAll(counts.keys);
    findings.addAll(unreadableFindings(counts, accepted: accepted));
    notes.addAll([for (final e in counts.entries) unreadableNote(e.key, e.value)]);
  }

  if (checked.contains(UniversePart.game)) {
    sim = _readSim('$dir/sim.json')!;
    lastSim = _readSim('$dir/last-good/sim.json');
    if (lastSim != null) findings.addAll(simFindings(lastSim, sim));

    ids = _readIds(files[UniversePart.game]!.database);
    if (File(idsPath).existsSync()) {
      findings.addAll(idFindings(_idsFromJson(File(idsPath).readAsStringSync()), ids,
          accepted: accepted.contains('game_ids')));
    } else {
      notes.add('ids: nothing to compare with yet, this is the first checked build that records them');
    }
    final game = jsonDecode(File('$dir/normalized-game.json').readAsStringSync()) as Map<String, dynamic>;
    notes.addAll([for (final w in game['warnings'] as List) 'mining stats: $w']);
    checkUnreadable(game);
    final lastGame = good[UniversePart.game]!.database;
    if (File(lastGame).existsSync()) {
      final before = readFieldFill(lastGame);
      fields.addAll(before.keys);
      findings.addAll(fillFindings(before, readFieldFill(files[UniversePart.game]!.database), accepted: accepted));
    } else {
      notes.add('fields: no last good game half to compare with, only unreadable values were checked');
    }
  }

  if (checked.contains(UniversePart.online)) {
    final online = jsonDecode(File('$dir/normalized-online.json').readAsStringSync()) as Map<String, dynamic>;
    final before = [good[UniversePart.online]!.database, '$dir/$kSingleDbName'].where((f) => File(f).existsSync());
    findings.addAll(priceFindings(
      before: before.isEmpty ? const {} : _prices(before.first),
      after: _prices(files[UniversePart.online]!.database),
      badPrices: (online['badPrices'] as List).cast<String>(),
      itemRows: online['itemRows'] as int,
      itemRowsMatched: online['itemRowsMatched'] as int,
    ));
    checkUnreadable(online);
    final unmatched = (online['unmatched'] as Map<String, dynamic>).keys.toList()..sort();
    if (unmatched.isNotEmpty) notes.add('prices for ${unmatched.length} names we don\'t have: ${unmatched.join('; ')}');
    final unplaced = (online['unplacedShops'] as List).cast<String>();
    if (unplaced.isNotEmpty) notes.add('terminals without a place: ${unplaced.join('; ')}');
  }

  final unknownFields = accepted.where((s) => s.contains('.')).toSet().difference(fields);
  if (unknownFields.isNotEmpty) {
    _log('--accept-shrink names fields that don\'t exist: ${unknownFields.join(', ')}');
    exitCode = 2;
    return;
  }

  if (!questionsPassed) findings.addAll(questionFindings(asked.output, before: askedBefore));

  File('$dir/report.md').writeAsStringSync(renderReport(
    builds: builds.values.toList(),
    last: last,
    sim: sim,
    lastSim: lastSim,
    questionsPassed: questionsPassed,
    findings: findings,
    notes: notes,
  ));

  final stops = findings.where((f) => f.stops).toList();
  if (stops.isNotEmpty) {
    _log('STOPPED: ${stops.map((f) => f.message).join('; ')}');
    _log('see $dir/report.md');
    exitCode = 1;
    return;
  }
  Directory('$dir/last-good').createSync(recursive: true);
  for (final part in checked) {
    File(files[part]!.manifest).copySync(good[part]!.manifest);
  }
  if (ids != null) {
    File(files[UniversePart.game]!.database).copySync(good[UniversePart.game]!.database);
    File('$dir/sim.json').copySync('$dir/last-good/sim.json');
    File(idsPath).writeAsStringSync(jsonEncode({for (final e in ids.entries) e.key: [e.value.uuid, e.value.nameNorm]}));
  }
  if (checked.contains(UniversePart.online)) {
    File(files[UniversePart.online]!.database).copySync(good[UniversePart.online]!.database);
  }
  _log('PASSED: $dir/report.md; this build is now the last good one');
}

/// The real-corpus question test against these two databases.
Future<({bool passed, String output})> _askQuestions({required String game, required String online}) async {
  // The test takes a folder with one LIVE game half; another channel's gets
  // that name in a folder of its own.
  final folder = Directory.systemTemp.createTempSync('ava_gate_');
  try {
    File(game).copySync('${folder.path}/${gameDbName(kDefaultChannel)}');
    File(online).copySync('${folder.path}/$kOnlineDbName');
    final run = await _run(
      'flutter',
      ['test', 'test/game/data/lore/lore_question_corpus_test.dart', '--plain-name', 'real corpus', '--reporter', 'expanded'],
      environment: {'AVA_LORE_DB': folder.path},
    );
    // Pinned reporter: on GitHub Actions `flutter test` defaults to its github
    // reporter, which never prints "All tests passed" (it says "🎉 1 test passed.").
    return (
      passed: run.exitCode == 0 && '${run.stdout}'.contains('All tests passed'),
      output: '${run.stdout}\n${run.stderr}',
    );
  } finally {
    folder.deleteSync(recursive: true);
  }
}

CorpusBuildManifest? _readManifest(String path) {
  final f = File(path);
  return f.existsSync() ? CorpusBuildManifest.parse(f.readAsStringSync()) : null;
}

/// This half's last good build, else the single-file one's counts for it.
CorpusBuildManifest? _lastGood(String dir, PartFiles good) {
  final own = _readManifest(good.manifest);
  if (own != null) return own;
  final single = _readManifest('$dir/last-good/corpus.json');
  if (single == null) return null;
  final tables = corpusTables(good.part).toSet()
    ..removeAll(const ['locations', 'lore_chunks', 'corpus_meta_table']);
  return single.withCounts({
    for (final e in single.counts.entries)
      if (tables.contains(e.key)) e.key: e.value,
  });
}

Map<String, SimStat>? _readSim(String path) {
  final f = File(path);
  if (!f.existsSync()) return null;
  return simStatsFromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
}

/// Every id of the game half at [path], with what it names.
Map<String, IdMeaning> _readIds(String path) {
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  try {
    return {
      for (final (table, kind) in const [
        ('items', 'item'),
        ('ships', 'ship'),
        ('commodities', 'commodity'),
        ('locations', 'location'),
      ])
        for (final r in db.select(
            'SELECT t.id, t.name_norm, MIN(g.value) AS uuid FROM $table t LEFT JOIN game_ids g '
            "ON g.entity_kind = ? AND g.entity_id = t.id AND g.id_type = 'uuid' GROUP BY t.id",
            [kind]))
          '$kind ${r['id']}': (uuid: r['uuid'] as String?, nameNorm: r['name_norm'] as String),
    };
  } finally {
    db.close();
  }
}

Map<String, IdMeaning> _idsFromJson(String text) => {
      for (final MapEntry(:key, :value) in (jsonDecode(text) as Map<String, dynamic>).entries)
        key: switch (value) {
          [final String? uuid, final String nameNorm] => (uuid: uuid, nameNorm: nameNorm),
          _ => throw FormatException('ids: "$key" is not a [uuid, name] pair'),
        },
    };

/// Every price in the database at [path] by "terminal item side".
Map<String, double> _prices(String path) {
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  try {
    return {
      for (final r in db.select('SELECT shop_id, item_id, price_buy, price_sell, price_rent FROM shop_inventory'))
        for (final side in const ['buy', 'sell', 'rent'])
          if (r['price_$side'] case final num price) '${r['shop_id']} ${r['item_id']} $side': price.toDouble(),
    };
  } finally {
    db.close();
  }
}

Future<ProcessResult> _run(String exe, List<String> args, {Map<String, String>? environment}) =>
    Process.run(exe, args, runInShell: true, environment: environment, stdoutEncoding: utf8, stderrEncoding: utf8);
