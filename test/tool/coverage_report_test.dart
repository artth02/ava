import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/test_report.dart';

const _lcov = r'''
SF:lib/core/logic.dart
DA:1,1
LF:10
LH:9
end_of_record
SF:lib\game\rules.dart
LF:20
LH:10
end_of_record
SF:lib/model/thing.freezed.dart
LF:100
LH:5
end_of_record
SF:lib/core/platform/input_injector_windows.dart
LF:30
LH:0
end_of_record
''';

void main() {
  group('parseLcov', () {
    test('one record per file, Windows separators normalised', () {
      final files = parseLcov(_lcov.split('\n'));
      expect(files.map((f) => f.path), [
        'lib/core/logic.dart',
        'lib/game/rules.dart',
        'lib/model/thing.freezed.dart',
        'lib/core/platform/input_injector_windows.dart',
      ]);
      expect(files[1].found, 20);
      expect(files[1].hit, 10);
    });
  });

  group('CoverageFilter', () {
    final filter = CoverageFilter.parse('''
# a comment line
lib/**/*.freezed.dart            # generated
lib/core/platform/*_windows.dart # Win32
lib/l10n/**                      # gen-l10n
lib/single.dart
''');

    test('** crosses folders (and matches zero folders), * does not', () {
      expect(filter.ruleFor('lib/model/deep/x.freezed.dart'), isNotNull);
      expect(filter.ruleFor('lib/x.freezed.dart'), isNotNull);
      expect(filter.ruleFor('lib/core/platform/focus_guard_windows.dart'),
          isNotNull);
      expect(filter.ruleFor('lib/core/platform/sub/x_windows.dart'), isNull);
      expect(filter.ruleFor('lib/l10n/app_localizations_en.dart'), isNotNull);
    });

    test('a hand-written neighbour of an excluded file stays in scope', () {
      expect(filter.ruleFor('lib/core/platform/input_injector.dart'), isNull);
      expect(filter.ruleFor('lib/model/thing.dart'), isNull);
    });

    test('literal patterns match exactly, dots are not wildcards', () {
      expect(filter.ruleFor('lib/single.dart'), isNotNull);
      expect(filter.ruleFor('lib/singleXdart'), isNull);
    });

    test('the reason after # is kept', () {
      expect(filter.ruleFor('lib/l10n/a.dart')!.reason, 'gen-l10n');
    });
  });

  group('CoverageReport', () {
    final report = CoverageReport(
      parseLcov(_lcov.split('\n')),
      CoverageFilter.parse('''
lib/**/*.freezed.dart   # generated
lib/core/platform/*_windows.dart   # Win32
'''),
    );

    test('overall counts every file', () {
      expect(report.overall.found, 160);
      expect(report.overall.hit, 24);
    });

    test('hand-written coverage drops the excluded files', () {
      expect(report.scoped.found, 30);
      expect(report.scoped.hit, 19);
      expect(report.scoped.percent, closeTo(63.3, 0.1));
    });

    test('says what was excluded, by rule, with line counts', () {
      final x = report.excluded;
      expect(x.keys, ['lib/**/*.freezed.dart', 'lib/core/platform/*_windows.dart']);
      expect(x['lib/**/*.freezed.dart']!.lines, 100);
      expect(x['lib/core/platform/*_windows.dart']!.hit, 0);
    });
  });

  group('the project exclusion list', () {
    final text = File('tool/coverage_exclude.txt').readAsStringSync();

    test('every exclusion carries a reason', () {
      final missing = CoverageFilter.parse(text)
          .rules
          .where((r) => r.reason.isEmpty)
          .map((r) => r.pattern);
      expect(missing, isEmpty, reason: 'add "# why" after each pattern');
    });

    test('only names files that exist (no stale entries)', () {
      final stale = <String>[];
      for (final r in CoverageFilter.parse(text).rules) {
        final p = r.pattern;
        if (p.contains('*')) continue; // globs: checked by the matcher tests
        if (!File(p).existsSync()) stale.add(p);
      }
      expect(stale, isEmpty);
    });
  });
}
