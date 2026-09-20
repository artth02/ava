/// Runs the whole test suite with coverage and writes a report.
///
///     dart run tool/test_report.dart [flutter test args, e.g. test/data]
///
/// The suite runs exactly as `flutter test --coverage` (output streams live);
/// on top of that the run is recorded with the JSON reporter and turned into
/// `reports/test-report.md` (+ the raw `reports/tests.json`): totals, coverage,
/// failures with their messages, the slowest tests and a per-file table.
///
/// In GitHub Actions the same markdown is appended to the job summary
/// (`GITHUB_STEP_SUMMARY`) and the coverage % is exported as the step output
/// `pct` (`GITHUB_OUTPUT`). The exit code is `flutter test`'s, so the CI step
/// still fails when a test does — the report is written either way.
library;

import 'dart:convert';
import 'dart:io';

const _reportDir = 'reports';
const _slowestCount = 10;
const _maxErrorChars = 1500;
const _maxStackLines = 6;

Future<void> main(List<String> args) async {
  Directory(_reportDir).createSync(recursive: true);
  final jsonFile = File('$_reportDir/tests.json');
  if (jsonFile.existsSync()) jsonFile.deleteSync(); // never report a stale run

  final flutter = await Process.start(
    'flutter',
    [
      'test',
      '--coverage',
      '--file-reporter',
      'json:${jsonFile.path}',
      ...args,
    ],
    mode: ProcessStartMode.inheritStdio,
    runInShell: true, // `flutter` is a .bat on Windows
  );
  final exitCode = await flutter.exitCode;

  if (!jsonFile.existsSync()) {
    stderr.writeln('test_report: flutter test wrote no results '
        '(exit code $exitCode) — no report.');
    exit(exitCode == 0 ? 2 : exitCode);
  }

  final run = TestRun.parse(jsonFile.readAsLinesSync());
  final coverage = lineCoverage(File('coverage/lcov.info'));
  final markdown = renderMarkdown(run, coverage);

  File('$_reportDir/test-report.md').writeAsStringSync(markdown);
  _appendTo(Platform.environment['GITHUB_STEP_SUMMARY'], markdown);
  if (coverage != null) {
    _appendTo(Platform.environment['GITHUB_OUTPUT'],
        'pct=${coverage.percent.toStringAsFixed(1)}\n');
  }

  stdout
    ..writeln()
    ..writeln(run.oneLine(coverage))
    ..writeln('Report: $_reportDir/test-report.md');
  exit(exitCode);
}

void _appendTo(String? path, String text) {
  if (path == null || path.isEmpty) return;
  File(path).writeAsStringSync(text, mode: FileMode.append);
}

// --- parsing ---------------------------------------------------------------

class TestCase {
  TestCase({required this.name, required this.file, required this.startMs});

  final String name;
  final String file;
  final int startMs;
  int durationMs = 0;
  String result = 'success'; // success | failure | error
  bool skipped = false;
  bool hidden = false; // suite loading, setUpAll, ... — not a real test
  final List<({String error, String stack})> errors = [];

  bool get passed => result == 'success' && !skipped;
  bool get failed => result != 'success';
}

class TestRun {
  TestRun(this.tests, this.totalMs);

  final List<TestCase> tests; // real tests only
  final int totalMs;

  int get passed => tests.where((t) => t.passed).length;
  int get skipped => tests.where((t) => t.skipped).length;
  int get failed => tests.where((t) => t.failed).length;

  /// Parses the JSON reporter's one-object-per-line stream.
  factory TestRun.parse(Iterable<String> lines) {
    final suites = <int, String>{};
    final byId = <int, TestCase>{};
    var totalMs = 0;

    for (final line in lines) {
      if (line.trim().isEmpty) continue;
      final Object? decoded;
      try {
        decoded = jsonDecode(line);
      } on FormatException {
        continue; // not an event line
      }
      if (decoded is! Map<String, dynamic>) continue;
      final time = (decoded['time'] as num?)?.toInt() ?? 0;

      switch (decoded['type']) {
        case 'suite':
          final s = decoded['suite'] as Map<String, dynamic>;
          suites[s['id'] as int] = _relative(s['path'] as String? ?? '');
        case 'testStart':
          final t = decoded['test'] as Map<String, dynamic>;
          byId[t['id'] as int] = TestCase(
            name: t['name'] as String,
            file: suites[t['suiteID']] ?? '',
            startMs: time,
          );
        case 'testDone':
          final t = byId[decoded['testID']];
          if (t == null) continue;
          t.durationMs = time - t.startMs;
          t.result = decoded['result'] as String;
          t.skipped = decoded['skipped'] == true;
          t.hidden = decoded['hidden'] == true;
        case 'error':
          byId[decoded['testID']]?.errors.add((
            error: decoded['error'] as String? ?? '',
            stack: decoded['stackTrace'] as String? ?? '',
          ));
        case 'done':
          totalMs = time;
      }
    }
    return TestRun(byId.values.where((t) => !t.hidden).toList(), totalMs);
  }

  String oneLine(Coverage? coverage) => [
        '${tests.length} tests: $passed passed',
        if (failed > 0) '$failed FAILED',
        if (skipped > 0) '$skipped skipped',
        _seconds(totalMs),
        if (coverage != null) '${coverage.percent.toStringAsFixed(1)}% coverage',
      ].join(' · ');
}

String _relative(String path) {
  final p = path.replaceAll(r'\', '/');
  final cwd = Directory.current.path.replaceAll(r'\', '/');
  return p.startsWith('$cwd/') ? p.substring(cwd.length + 1) : p;
}

// --- coverage --------------------------------------------------------------

class Coverage {
  const Coverage(this.hit, this.found);
  final int hit;
  final int found;
  double get percent => found == 0 ? 0 : hit / found * 100;
}

/// Total line coverage from an lcov file (`LF:` lines found, `LH:` lines hit),
/// or null when there is none.
Coverage? lineCoverage(File lcov) {
  if (!lcov.existsSync()) return null;
  var found = 0, hit = 0;
  for (final line in lcov.readAsLinesSync()) {
    if (line.startsWith('LF:')) found += int.parse(line.substring(3));
    if (line.startsWith('LH:')) hit += int.parse(line.substring(3));
  }
  return Coverage(hit, found);
}

// --- rendering -------------------------------------------------------------

String _seconds(int ms) => '${(ms / 1000).toStringAsFixed(1)} s';

/// Escapes text for a markdown table cell.
String _cell(String s) =>
    _html(s).replaceAll('|', r'\|').replaceAll('\n', ' ');

String renderMarkdown(TestRun run, Coverage? coverage) {
  final b = StringBuffer();
  final ok = run.failed == 0;
  b
    ..writeln('## ${ok ? '✅' : '❌'} Test report')
    ..writeln()
    ..writeln('| Tests | Passed | Failed | Skipped | Duration | Coverage |')
    ..writeln('| ---: | ---: | ---: | ---: | ---: | ---: |')
    ..writeln('| ${run.tests.length} | ${run.passed} | ${run.failed} | '
        '${run.skipped} | ${_seconds(run.totalMs)} | '
        '${coverage == null ? 'n/a' : '${coverage.percent.toStringAsFixed(1)}% '
            '(${coverage.hit}/${coverage.found} lines)'} |')
    ..writeln();

  final failures = run.tests.where((t) => t.failed).toList();
  if (failures.isNotEmpty) {
    b.writeln('### Failures\n');
    for (final t in failures) {
      b.writeln('<details open><summary><b>${_html(t.name)}</b> '
          '<code>${_html(t.file)}</code></summary>\n');
      for (final e in t.errors) {
        final message = e.error.length > _maxErrorChars
            ? '${e.error.substring(0, _maxErrorChars)}…'
            : e.error;
        final stack = e.stack.trim().split('\n').take(_maxStackLines).join('\n');
        b
          ..writeln('```')
          ..writeln(message.trimRight())
          ..writeln(stack)
          ..writeln('```\n');
      }
      b.writeln('</details>\n');
    }
  }

  final slowest = [...run.tests]
    ..sort((a, b) => b.durationMs.compareTo(a.durationMs));
  b
    ..writeln('### Slowest tests\n')
    ..writeln('| Test | File | Time |')
    ..writeln('| --- | --- | ---: |');
  for (final t in slowest.take(_slowestCount)) {
    b.writeln('| ${_cell(t.name)} | `${t.file}` | ${t.durationMs} ms |');
  }

  final files = <String, List<TestCase>>{};
  for (final t in run.tests) {
    (files[t.file] ??= []).add(t);
  }
  int fileMs(List<TestCase> ts) => ts.fold(0, (s, t) => s + t.durationMs);
  final sortedFiles = files.entries.toList()
    ..sort((a, b) => fileMs(b.value).compareTo(fileMs(a.value)));
  b
    ..writeln()
    ..writeln('<details><summary>Per file (${files.length})</summary>\n')
    ..writeln('| File | Tests | Failed | Time |')
    ..writeln('| --- | ---: | ---: | ---: |');
  for (final e in sortedFiles) {
    b.writeln('| `${e.key}` | ${e.value.length} | '
        '${e.value.where((t) => t.failed).length} | ${fileMs(e.value)} ms |');
  }
  b.writeln('\n</details>');
  return b.toString();
}

String _html(String s) =>
    s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
