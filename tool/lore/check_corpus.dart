/// The corpus quality gate (phase 2 of `docs/corpus-refresh-plan.md`): checks
/// a fresh build in `build/corpus/` against the last one that passed, writes
/// `report.md`, and exits 1 when the build must not be used.
///
///   dart run tool/lore/check_corpus.dart [--dir build/corpus] [--accept-shrink items,ships]
///
/// `refresh_corpus.ps1` runs it after every build. Checks, rules in
/// `corpus_gate.dart`:
///
/// - **Integrity**: enforced by stage 1, which fails before writing anything.
/// - **Question corpus** against the new database (`flutter test
///   test/game/data/lore/lore_question_corpus_test.dart`, real-corpus case):
///   any failure stops it. Output in `questions.txt`.
/// - **Shrink limits**: a table that lost too many rows since the last good
///   build (`kShrinkLimits`), or any empty table. `--accept-shrink` names
///   tables a patch really did shrink: reported, not stopped on.
/// - **Loadout simulator**: `sim_check.dart --json` into `sim.json`; a stat
///   matching a smaller share of ships than last time stops it.
/// - **Audit** (`audit_corpus.dart`, coverage and names): informational, in
///   `audit.txt`.
///
/// A passing build's `corpus.json` and `sim.json` are copied to
/// `<dir>/last-good/`: the next build is compared with it, not with whatever
/// ran last.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/data/lore/ingest/corpus_gate.dart';

void _log(String s) => stderr.writeln('[check_corpus] $s');

Future<void> main(List<String> args) async {
  var dir = 'build/corpus';
  final accepted = <String>{};
  for (var i = 0; i < args.length - 1; i++) {
    if (args[i] == '--dir') dir = args[i + 1];
    if (args[i] == '--accept-shrink') {
      accepted.addAll(args[i + 1].split(',').map((s) => s.trim()).where((s) => s.isNotEmpty));
    }
  }

  CorpusBuildManifest? readManifest(String path) {
    final f = File(path);
    if (!f.existsSync()) return null;
    return CorpusBuildManifest.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
  }

  Map<String, SimStat>? readSim(String path) {
    final f = File(path);
    if (!f.existsSync()) return null;
    return simStatsFromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
  }

  final build = readManifest('$dir/corpus.json');
  if (build == null) {
    _log('no $dir/corpus.json: build first (tool/lore/refresh_corpus.ps1)');
    exitCode = 2;
    return;
  }
  final lastGood = readManifest('$dir/last-good/corpus.json');
  final lastGoodSim = readSim('$dir/last-good/sim.json');
  final unknown = accepted.difference({...build.counts.keys, ...?lastGood?.counts.keys});
  if (unknown.isNotEmpty) {
    _log('--accept-shrink names tables that don\'t exist: ${unknown.join(', ')}');
    exitCode = 2;
    return;
  }

  _log('loadout simulator...');
  final sim = await _run('dart', ['run', 'tool/lore/sim_check.dart', '$dir/normalized.json', '--json', '$dir/sim.json']);
  if (sim.exitCode != 0) throw StateError('sim_check.dart failed:\n${sim.stderr}');

  _log('audit...');
  final audit = await _run('dart', ['run', 'tool/lore/audit_corpus.dart', '$dir/normalized.json']);
  File('$dir/audit.txt').writeAsStringSync('${audit.stdout}');

  _log('question corpus against the new database...');
  final questions = await _run(
    'flutter',
    ['test', 'test/game/data/lore/lore_question_corpus_test.dart', '--plain-name', 'real corpus', '--reporter', 'expanded'],
    environment: {'AVA_LORE_DB': File('$dir/universe.sqlite').absolute.path},
  );
  File('$dir/questions.txt').writeAsStringSync('${questions.stdout}\n${questions.stderr}');
  // Pinned reporter: on GitHub Actions `flutter test` defaults to its github
  // reporter, which never prints "All tests passed" (it says "🎉 1 test passed.").
  final questionsPassed = questions.exitCode == 0 && '${questions.stdout}'.contains('All tests passed');

  final simNow = readSim('$dir/sim.json')!;
  final findings = [
    ...shrinkFindings(lastGood?.counts ?? const {}, build.counts, accepted: accepted),
    if (lastGoodSim != null) ...simFindings(lastGoodSim, simNow),
    if (!questionsPassed)
      const GateFinding('questions', 'the question corpus fails against this database', stops: true),
  ];
  final report = renderReport(
    build: build,
    lastGood: lastGood,
    sim: simNow,
    lastGoodSim: lastGoodSim,
    questionsPassed: questionsPassed,
    findings: findings,
  );
  File('$dir/report.md').writeAsStringSync(report);

  final stops = findings.where((f) => f.stops).toList();
  if (stops.isNotEmpty) {
    _log('STOPPED: ${stops.map((f) => f.message).join('; ')}');
    _log('see $dir/report.md');
    exitCode = 1;
    return;
  }
  Directory('$dir/last-good').createSync(recursive: true);
  File('$dir/corpus.json').copySync('$dir/last-good/corpus.json');
  File('$dir/sim.json').copySync('$dir/last-good/sim.json');
  _log('PASSED: $dir/report.md; this build is now the last good one');
}

Future<ProcessResult> _run(String exe, List<String> args, {Map<String, String>? environment}) =>
    Process.run(exe, args, runInShell: true, environment: environment, stdoutEncoding: utf8, stderrEncoding: utf8);
