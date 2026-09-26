// Lore lookup benchmark: where a lore turn spends its CPU, per question,
// before and after a change. Not part of `flutter test` (it lives under
// tool/); run it explicitly, from the project root, against the real corpus:
//
//   $env:AVA_LORE_DB = "$env:APPDATA\com.ava\ava\universe\universe.sqlite"
//   flutter test tool/bench/lore_bench.dart
//
// Every question in test/fixtures/lore_question_corpus.json (follow-up turns
// included) runs through AskLore with the template synthesizer, the same
// path the app takes minus the ONNX question embedding and the LLM polish
// (both need the app's plugins; the in-app trace dialog times those).
//
// Environment (all optional):
//   AVA_BENCH_REPEAT   runs per question (default 20)
//
// Prints name resolution (the synchronous, UI-isolate part) and whole-turn
// times per utterance, slowest first, plus the mean per stage; writes
// reports/lore_bench.json.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/domain/usecases/ask_lore.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Budget for resolving one utterance's names, which blocks the UI isolate.
const _resolveBudgetMs = 20.0;

double _pct(List<double> sorted, double p) =>
    sorted.isEmpty ? 0 : sorted[((sorted.length - 1) * p).round()];

String _ms(double v) => v.toStringAsFixed(v < 10 ? 2 : 1).padLeft(7);

void main() {
  final dbPath = Platform.environment['AVA_LORE_DB'];
  final repeat = int.parse(Platform.environment['AVA_BENCH_REPEAT'] ?? '20');

  test('lore bench', () async {
    final tmp = Directory.systemTemp.createTempSync('ava_lore_bench');
    final copy = File('${tmp.path}${Platform.pathSeparator}universe.sqlite');
    File(dbPath!).copySync(copy.path);
    final db = UniverseDatabase(NativeDatabase(copy));
    try {
      final repo = DriftLoreRepository(db);
      final warm = Stopwatch()..start();
      await repo.warmUp();
      final warmUpMs = warm.elapsedMicroseconds / 1000;

      final cases = ((jsonDecode(File('test/fixtures/lore_question_corpus.json')
                  .readAsStringSync()) as Map<String, dynamic>)['cases'] as List)
          .cast<Map<String, dynamic>>();
      final conversations = [
        for (final c in cases)
          [
            c['ask'] as String,
            for (final t in ((c['then'] as List?) ?? const []).cast<Map<String, dynamic>>())
              t['say'] as String,
          ],
      ];

      // Name resolution alone, per distinct utterance.
      final resolveUs = <String, List<double>>{};
      for (final text in {for (final c in conversations) ...c}) {
        repo.resolveEntities(text); // first call warms the JIT
        final samples = <double>[];
        for (var i = 0; i < repeat; i++) {
          final sw = Stopwatch()..start();
          repo.resolveEntities(text);
          samples.add(sw.elapsedMicroseconds / 1000);
        }
        resolveUs[text] = samples..sort();
      }

      // Whole turns, a fresh session per run so follow-ups replay as spoken.
      final turnMs = <String, List<double>>{};
      final stageMs = <String, List<double>>{};
      for (var run = 0; run <= repeat; run++) {
        for (final conversation in conversations) {
          final lore = AskLore(
            repository: repo,
            session: LoreSession(),
            synthesizer: TemplateLoreSynthesizer(random: Random(0)),
          );
          for (final (i, text) in conversation.indexed) {
            final sw = Stopwatch()..start();
            final LoreReply? reply = i > 0 && lore.session.isPending
                ? await lore.continueSession(text, languageTag: 'en-US')
                : await lore.ask(text, languageTag: 'en-US');
            final ms = sw.elapsedMicroseconds / 1000;
            if (run == 0) continue; // warm-up pass
            (turnMs[text] ??= []).add(ms);
            for (final s in reply?.stages ?? const <TraceStep>[]) {
              if (s.durationMs != null) (stageMs[s.label] ??= []).add(s.durationMs!.toDouble());
            }
          }
        }
      }
      for (final v in turnMs.values) {
        v.sort();
      }

      final allResolve = [for (final v in resolveUs.values) ...v]..sort();
      final resolveP95 = _pct(allResolve, 0.95);
      final rows = resolveUs.keys.toList()
        ..sort((a, b) => _pct(resolveUs[b]!, 0.95).compareTo(_pct(resolveUs[a]!, 0.95)));

      final out = StringBuffer()
        ..writeln('Lore bench: ${resolveUs.length} utterances x $repeat, '
            'warm-up ${warmUpMs.toStringAsFixed(0)} ms')
        ..writeln()
        ..writeln('resolve p50    p95  | turn p50    p95  | utterance (ms, slowest resolve first)');
      for (final text in rows) {
        final r = resolveUs[text]!, t = turnMs[text] ?? const <double>[];
        out.writeln('${_ms(_pct(r, 0.5))}${_ms(_pct(r, 0.95))}  |'
            '${_ms(_pct(t, 0.5))}${_ms(_pct(t, 0.95))}  | $text');
      }
      out
        ..writeln()
        ..writeln('mean per stage (ms, whole-ms trace resolution):');
      for (final e in stageMs.entries) {
        final mean = e.value.fold<double>(0, (a, b) => a + b) / e.value.length;
        out.writeln('  ${e.key.padRight(16)} ${mean.toStringAsFixed(2)}');
      }
      out
        ..writeln()
        ..writeln('resolve p95 over all utterances: ${resolveP95.toStringAsFixed(2)} ms '
            '(budget ${_resolveBudgetMs.toStringAsFixed(0)} ms: '
            '${resolveP95 <= _resolveBudgetMs ? 'OK' : 'OVER'})');
      // ignore: avoid_print
      print(out);

      Directory('reports').createSync(recursive: true);
      File('reports/lore_bench.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert({
        'repeat': repeat,
        'warmUpMs': warmUpMs,
        'resolveP95Ms': resolveP95,
        'utterances': {
          for (final text in rows)
            text: {
              'resolveP50Ms': _pct(resolveUs[text]!, 0.5),
              'resolveP95Ms': _pct(resolveUs[text]!, 0.95),
              'turnP50Ms': _pct(turnMs[text] ?? const [], 0.5),
              'turnP95Ms': _pct(turnMs[text] ?? const [], 0.95),
            },
        },
      }));
    } finally {
      await db.close();
      tmp.deleteSync(recursive: true);
    }
  },
      skip: dbPath == null || !File(dbPath).existsSync()
          ? 'set AVA_LORE_DB to a universe.sqlite to run the lore bench'
          : false,
      timeout: const Timeout(Duration(minutes: 10)));
}
