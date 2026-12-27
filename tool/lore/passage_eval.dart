/// How well the prose-passage search finds what a question needs, on the real
/// corpus and the real embedder, apart from how any answer is worded:
/// hit rate (recall@k), precision@k and MRR over the passages `retrieve` returns.
///
///   flutter build windows --release -t tool/lore/passage_eval.dart
///   build\windows\x64\runner\Release\ava.exe          # from the project root
///   $env:AVA_PASSAGE_FIND="vanduul"                  # instead: list chunk titles holding the text
///
/// Cases are in `test/fixtures/passage_corpus.json`: `ask` and `relevant` (exact
/// chunk titles, any case; found by `AVA_PASSAGE_FIND`, never copied from what
/// the search returned), or `expectNone: true` for a question that names no
/// article and must get no passage (a lookalike must not answer it). Writes
/// `reports/passage_eval.txt` and `reports/passage_eval.json`; exit code 1 when
/// a case is incomplete (`AVA_PASSAGE_MIN_RECALL` sets a floor instead, 0-1).
///
/// A Flutter entrypoint, not `flutter test`: the ONNX embedder is a platform
/// channel (same reason as `eval_lore.dart`). It overwrites build/windows
/// Release ava.exe like the other tools here; close the app first. Reads the
/// game data in `<app-support>/universe/`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ava/core/ml/text_embedder.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/data/db/universe_open.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/domain/lore/place_guide.dart';
import 'package:ava/game/domain/lore/question_parser.dart';
import 'package:ava/game/domain/lore/retrieval_metrics.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

const _corpusPath = 'test/fixtures/passage_corpus.json';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: Text('Scoring passage retrieval… see the console.')),
  ));
  unawaited(_run());
}

final _transcript = StringBuffer();

void _out(String s) {
  stderr.writeln(s);
  _transcript.writeln(s);
}

Future<void> _run() async {
  var code = 0;
  try {
    code = await _eval();
  } catch (e, st) {
    _out('[passage_eval] FAILED: $e\n$st');
    code = 1;
  }
  Directory('reports').createSync(recursive: true);
  File('reports/passage_eval.txt').writeAsStringSync(_transcript.toString());
  exit(code);
}

Future<int> _eval() async {
  final appSupport = (await getApplicationSupportDirectory()).path;
  final (:state, :files) = locateUniverse(
    appSupport,
    gameSchema: UniverseDatabase.kGameSchemaVersion,
    onlineSchema: UniverseDatabase.kOnlineSchemaVersion,
    singleSchema: UniverseDatabase.kSchemaVersion,
  );
  if (files == null) {
    throw StateError('No usable game data in ${universeDir(appSupport)} (${state.name}): '
        'run tool/lore/refresh_corpus.ps1 -Install first.');
  }
  final db = await openUniverse(files);

  final find = Platform.environment['AVA_PASSAGE_FIND']; // several: a|b|c
  if (find != null && find.isNotEmpty) {
    for (final word in find.split('|')) {
      final rows = await db.customSelect(
        'SELECT DISTINCT title FROM lore_chunks WHERE kind = ? AND title LIKE ? ORDER BY title LIMIT 40',
        variables: [Variable.withString('prose'), Variable.withString('%$word%')],
      ).get();
      _out('== $word (${rows.length})');
      for (final r in rows) {
        _out(r.read<String>('title'));
      }
    }
    return 0;
  }

  if (!OnnxTextEmbedder.isInstalled(appSupport)) {
    throw StateError('No embedding model in $appSupport: passages cannot be searched without it.');
  }
  final embedder = await OnnxTextEmbedder.load(appSupport);
  final repo = DriftLoreRepository(db,
      embedder: embedder,
      places: PlaceGuide.fromJson(await rootBundle.loadString('assets/game/data/sc_places.json')));
  await repo.warmUp();

  final cases = ((jsonDecode(File(_corpusPath).readAsStringSync()) as Map)['cases'] as List)
      .cast<Map<String, dynamic>>();
  const parser = QuestionParser();
  final scored = <RetrievalCase>[];
  final strays = <String>[];
  var none = 0;
  final records = <Map<String, Object?>>[];
  for (final c in cases) {
    final ask = c['ask'] as String;
    final frame = parser.parse(ask, entityHits: repo.resolveEntities(ask));
    final ctx = await repo.retrieve(frame);
    final titles = <String>[];
    for (final p in ctx.passages) {
      if (!titles.any((t) => t.toLowerCase() == p.title.toLowerCase())) titles.add(p.title);
    }
    final shown = '${[for (final p in ctx.passages) '${p.title} (${p.score.toStringAsFixed(2)})'].take(5)}';
    if (c['expectNone'] == true) {
      none++;
      final ok = titles.isEmpty;
      if (!ok) strays.add(ask);
      _out('${ok ? 'PASS' : 'FAIL'}  $ask  [expects no passage] -> $shown');
      records.add({'ask': ask, 'expectNone': true, 'found': titles, 'ok': ok});
      continue;
    }
    final relevant = (c['relevant'] as List).cast<String>().map((t) => t.toLowerCase()).toSet();
    final k = (c['k'] as int?) ?? 5;
    final rc = RetrievalCase(ask, [for (final t in titles) t.toLowerCase()], relevant, k: k);
    scored.add(rc);
    _out('${rc.complete ? 'PASS' : 'FAIL'}  $ask  recall ${rc.recall.toStringAsFixed(2)} '
        'rr ${rc.rr.toStringAsFixed(2)} -> $shown');
    records.add({
      'ask': ask,
      'relevant': c['relevant'],
      'found': titles,
      'recall': rc.recall,
      'precision': rc.precision,
      'rr': rc.rr,
    });
  }

  final report = RetrievalReport(scored);
  _out('\n$report');
  if (none > 0) _out('${none - strays.length}/$none lookalike questions correctly got no passage');
  File('reports/passage_eval.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert({
    'summary': {
      'questions': scored.length,
      'recall': report.meanRecall,
      'precision': report.meanPrecision,
      'mrr': report.mrr,
      'strayPassages': strays,
    },
    'cases': records,
  }));

  final floor = double.tryParse(Platform.environment['AVA_PASSAGE_MIN_RECALL'] ?? '');
  final ok = (floor == null ? report.misses.isEmpty : report.meanRecall >= floor) && strays.isEmpty;
  return ok ? 0 : 1;
}
