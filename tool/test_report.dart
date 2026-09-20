/// Runs the whole test suite with coverage and writes a report.
///
///     dart run tool/test_report.dart [flutter test args, e.g. test/data]
///
/// The suite runs exactly as `flutter test --coverage` (output streams live);
/// on top of that the run is recorded with the JSON reporter and turned into
/// `reports/test-report.md` (+ the raw `reports/tests.json`): totals, coverage,
/// failures with their messages, the slowest tests and a per-file table.
///
/// Coverage is reported twice: **overall** (every file the tests load) and
/// **hand-written logic** — the same minus the files listed in
/// `tool/coverage_exclude.txt` (generated code, OS/plugin/network adapters that
/// cannot run in CI, code not wired in yet), each with its reason. The second
/// number is the one exported and gated.
///
/// In GitHub Actions the same markdown is appended to the job summary
/// (`GITHUB_STEP_SUMMARY`) and the hand-written coverage % is exported as the
/// step output `pct` (`GITHUB_OUTPUT`). The exit code is `flutter test`'s, so the
/// CI step still fails when a test does — the report is written either way.
///
/// `--min-coverage=80` (consumed here, not passed on) additionally fails the run
/// (exit code 3) when the hand-written coverage is below that percentage.
library;

import 'dart:convert';
import 'dart:io';

const _reportDir = 'reports';
const _excludeFile = 'tool/coverage_exclude.txt';
const _slowestCount = 10;
const _maxErrorChars = 1500;
const _maxStackLines = 6;

Future<void> main(List<String> allArgs) async {
  final minArg = allArgs.where((a) => a.startsWith('--min-coverage=')).toList();
  final minCoverage = minArg.isEmpty
      ? null
      : double.parse(minArg.single.substring('--min-coverage='.length));
  final args = allArgs.where((a) => !a.startsWith('--min-coverage=')).toList();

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
  final coverage = coverageReport(
    File('coverage/lcov.info'),
    File(_excludeFile),
  );
  final markdown = renderMarkdown(run, coverage);

  File('$_reportDir/test-report.md').writeAsStringSync(markdown);
  _appendTo(Platform.environment['GITHUB_STEP_SUMMARY'], markdown);
  if (coverage != null) {
    _appendTo(Platform.environment['GITHUB_OUTPUT'],
        'pct=${coverage.scoped.percent.toStringAsFixed(1)}\n');
  }

  stdout
    ..writeln()
    ..writeln(run.oneLine(coverage))
    ..writeln('Report: $_reportDir/test-report.md');

  if (minCoverage != null) {
    final have = coverage?.scoped.percent ?? 0;
    if (have < minCoverage) {
      stderr.writeln('Hand-written coverage ${have.toStringAsFixed(1)}% is '
          'below the required ${minCoverage.toStringAsFixed(1)}%.');
      exit(exitCode != 0 ? exitCode : 3);
    }
  }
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

  String oneLine(CoverageReport? coverage) => [
        '${tests.length} tests: $passed passed',
        if (failed > 0) '$failed FAILED',
        if (skipped > 0) '$skipped skipped',
        _seconds(totalMs),
        if (coverage != null)
          '${coverage.scoped.percent.toStringAsFixed(1)}% hand-written coverage '
              '(${coverage.overall.percent.toStringAsFixed(1)}% overall)',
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

/// One source file's line coverage (an lcov `SF:` … `end_of_record` block).
class FileCoverage {
  const FileCoverage(this.path, this.found, this.hit);
  final String path; // project-relative, forward slashes
  final int found;
  final int hit;
}

/// Parses lcov text into one [FileCoverage] per source file.
List<FileCoverage> parseLcov(Iterable<String> lines) {
  final out = <FileCoverage>[];
  String? path;
  var found = 0, hit = 0;
  for (final raw in lines) {
    final line = raw.trim();
    if (line.startsWith('SF:')) {
      path = _relative(line.substring(3));
      found = 0;
      hit = 0;
    } else if (line.startsWith('LF:')) {
      found = int.parse(line.substring(3));
    } else if (line.startsWith('LH:')) {
      hit = int.parse(line.substring(3));
    } else if (line == 'end_of_record' && path != null) {
      out.add(FileCoverage(path, found, hit));
      path = null;
    }
  }
  return out;
}

typedef CoverageRule = ({String pattern, String reason, RegExp regex});

/// The exclusion list: globs (`*` = within a folder, `**` = across folders), each
/// with the reason written after `#` in `tool/coverage_exclude.txt`.
class CoverageFilter {
  CoverageFilter._(this.rules);

  factory CoverageFilter.parse(String text) {
    final rules = <CoverageRule>[];
    for (final raw in text.split('\n')) {
      final hash = raw.indexOf('#');
      final pattern = (hash < 0 ? raw : raw.substring(0, hash)).trim();
      if (pattern.isEmpty) continue;
      final reason = hash < 0 ? '' : raw.substring(hash + 1).trim();
      rules.add((pattern: pattern, reason: reason, regex: _glob(pattern)));
    }
    return CoverageFilter._(rules);
  }

  final List<CoverageRule> rules;

  /// The rule that excludes [path], or null when the file is in scope.
  CoverageRule? ruleFor(String path) {
    for (final r in rules) {
      if (r.regex.hasMatch(path)) return r;
    }
    return null;
  }

  static RegExp _glob(String glob) {
    final b = StringBuffer('^');
    for (var i = 0; i < glob.length; i++) {
      final c = glob[i];
      if (c != '*') {
        b.write(RegExp.escape(c));
      } else if (i + 1 < glob.length && glob[i + 1] == '*') {
        if (i + 2 < glob.length && glob[i + 2] == '/') {
          b.write('(?:.*/)?'); // `**/` also matches zero folders
          i += 2;
        } else {
          b.write('.*');
          i += 1;
        }
      } else {
        b.write('[^/]*');
      }
    }
    return RegExp('$b\$');
  }
}

/// Overall coverage and the hand-written-logic coverage (overall minus the
/// excluded files), plus what was excluded and why.
class CoverageReport {
  CoverageReport(this.files, this.filter);

  final List<FileCoverage> files;
  final CoverageFilter filter;

  Coverage get overall => _sum(files);
  Coverage get scoped =>
      _sum(files.where((f) => filter.ruleFor(f.path) == null));

  /// Per rule: how many files it removed from the number, and their lines.
  Map<String, ({String reason, int files, int lines, int hit})> get excluded {
    final out = <String, ({String reason, int files, int lines, int hit})>{};
    for (final f in files) {
      final r = filter.ruleFor(f.path);
      if (r == null) continue;
      final prev = out[r.pattern];
      out[r.pattern] = (
        reason: r.reason,
        files: (prev?.files ?? 0) + 1,
        lines: (prev?.lines ?? 0) + f.found,
        hit: (prev?.hit ?? 0) + f.hit,
      );
    }
    return out;
  }

  static Coverage _sum(Iterable<FileCoverage> fs) => Coverage(
        fs.fold(0, (s, f) => s + f.hit),
        fs.fold(0, (s, f) => s + f.found),
      );
}

/// Reads [lcov] (null when there is none) and applies [excludeFile] (no file =
/// nothing excluded).
CoverageReport? coverageReport(File lcov, File excludeFile) {
  if (!lcov.existsSync()) return null;
  final filter = CoverageFilter.parse(
      excludeFile.existsSync() ? excludeFile.readAsStringSync() : '');
  return CoverageReport(parseLcov(lcov.readAsLinesSync()), filter);
}

// --- rendering -------------------------------------------------------------

String _seconds(int ms) => '${(ms / 1000).toStringAsFixed(1)} s';

/// Escapes text for a markdown table cell.
String _cell(String s) =>
    _html(s).replaceAll('|', r'\|').replaceAll('\n', ' ');

String _coverageCell(Coverage? c) => c == null
    ? 'n/a'
    : '${c.percent.toStringAsFixed(1)}% (${c.hit}/${c.found})';

String renderMarkdown(TestRun run, CoverageReport? coverage) {
  final b = StringBuffer();
  final ok = run.failed == 0;
  b
    ..writeln('## ${ok ? '✅' : '❌'} Test report')
    ..writeln()
    ..writeln('| Tests | Passed | Failed | Skipped | Duration | '
        'Hand-written coverage | Overall |')
    ..writeln('| ---: | ---: | ---: | ---: | ---: | ---: | ---: |')
    ..writeln('| ${run.tests.length} | ${run.passed} | ${run.failed} | '
        '${run.skipped} | ${_seconds(run.totalMs)} | '
        '${_coverageCell(coverage?.scoped)} | '
        '${_coverageCell(coverage?.overall)} |')
    ..writeln();

  if (coverage != null && coverage.excluded.isNotEmpty) {
    b
      ..writeln('<details><summary>Left out of "hand-written coverage" '
          '(tool/coverage_exclude.txt)</summary>\n')
      ..writeln('| Pattern | Why | Files | Lines | Covered |')
      ..writeln('| --- | --- | ---: | ---: | ---: |');
    coverage.excluded.forEach((pattern, x) {
      b.writeln('| `$pattern` | ${_cell(x.reason)} | ${x.files} | ${x.lines} | '
          '${x.hit} |');
    });
    b.writeln('\n</details>\n');
  }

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
