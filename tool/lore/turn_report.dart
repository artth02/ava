/// What A.V.A got wrong, from the questions the pilot let it keep
/// (Configuration > Lore > "Keep a log of questions"): not-found answers and
/// replies marked "Not right", the ones asked more than once, and corpus
/// cases ready to paste into `test/fixtures/lore_question_corpus.json`.
///
///   dart run tool/lore/turn_report.dart [turns.jsonl] [--out reports/lore_turns.md] [--promote]
///
/// Default input: `%APPDATA%\com.ava\ava\lore\turns.jsonl`. `--promote` adds
/// each missed question not already in the corpus as a `"gap": true` case
/// (reported, never failing, until the pipeline is fixed and the case gets its
/// `contains`). Read-only otherwise; the log is never changed.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/game/data/lore/file_lore_turn_log.dart';
import 'package:ava/game/domain/lore/lore_turn_log.dart';

const _corpus = 'test/fixtures/lore_question_corpus.json';

Future<void> main(List<String> args) async {
  final promote = args.contains('--promote');
  final outAt = args.indexOf('--out');
  final out = outAt >= 0 && outAt + 1 < args.length ? args[outAt + 1] : 'reports/lore_turns.md';
  final paths = [
    for (var i = 0; i < args.length; i++)
      if (!args[i].startsWith('--') && (i == 0 || args[i - 1] != '--out')) args[i],
  ];
  final input = paths.isNotEmpty ? paths.first : _defaultLog();
  final file = File(input);
  if (!file.existsSync()) {
    stderr.writeln('No turn log at $input. Turn on "Keep a log of questions" in the Lore card and ask something.');
    exit(1);
  }

  final summary = TurnSummary(await FileLoreTurnLog(file).read());
  final report = summary.toMarkdown();
  File(out)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(report);
  stdout.writeln('${summary.total} turns, ${summary.misses.length} misses -> $out');

  if (promote) _promote(summary);
}

String _defaultLog() {
  final appData = Platform.environment['APPDATA'];
  if (appData == null) {
    stderr.writeln('APPDATA is not set: give the path of turns.jsonl.');
    exit(1);
  }
  return '$appData\\com.ava\\ava\\lore\\turns.jsonl';
}

void _promote(TurnSummary summary) {
  final file = File(_corpus);
  final doc = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final cases = (doc['cases'] as List).cast<Map<String, dynamic>>();
  String same(String q) => q.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  final known = {for (final c in cases) same(c['ask'] as String)};
  final fresh = [
    for (final stub in summary.corpusStubs())
      if (!known.contains(same(stub['ask'] as String))) stub,
  ];
  if (fresh.isEmpty) {
    stdout.writeln('Every missed question is already in the corpus.');
    return;
  }
  // Appended as one line each, the way the corpus is written by hand.
  final text = file.readAsStringSync();
  final close = text.lastIndexOf(']');
  if (close < 0) throw const FormatException('corpus file has no cases list');
  final before = text.substring(0, close).trimRight();
  final lines = [for (final s in fresh) '    ${jsonEncode(s)}'];
  file.writeAsStringSync('$before,\n${lines.join(',\n')}\n  ${text.substring(close)}');
  stdout.writeln('Added ${fresh.length} gap case(s) to $_corpus: fill in "contains" once fixed.');
}
