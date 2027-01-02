/// How well the prose-passage search finds what a question needs, on the real
/// corpus and the real embedder, apart from how any answer is worded:
/// hit rate (recall@k), precision@k and MRR over the passages `retrieve` returns.
///
///   flutter run -d windows --profile -t tool/lore/passage_eval.dart
///   $env:AVA_PASSAGE_FIND="vanduul|banu"             # instead: list chunk titles holding the text
///
/// The data and the model are the app's own, unless a build is named (what
/// `tool/lore/refresh_corpus.ps1` does before it lets a build through):
/// `--dart-define=AVA_CORPUS_OUT=<build folder>` (its `game-<channel>.sqlite`
/// and `online.sqlite`, `AVA_CHANNEL` for another than live) and
/// `--dart-define=AVA_MODEL_ROOT=<folder holding embedding/>`; each is read from
/// the environment first. The result is also written to `<build folder>/passage-eval.json`.
///
/// Cases are in `test/fixtures/passage_corpus.json`: `ask` and `relevant` (exact
/// chunk titles, any case; found by `AVA_PASSAGE_FIND`, never copied from what
/// the search returned), or `expectNone: true` for a question that names no
/// article and must get no passage (a lookalike must not answer it). Writes
/// `reports/passage_eval.txt` and `reports/passage_eval.json`.
///
/// **The gate** is the fixture's `gate`: a floor for recall and MRR, and no
/// lookalike getting a passage. A case with `deep: true` (its answer lies past the
/// embedder's 128-word-piece window) is scored and printed apart and is not part of it.
/// Below it, `passed` is false in the JSON and the
/// exit code is 1 (`flutter run` does not pass that on, so the build script reads
/// the JSON). A floor sits under the measured score (see `docs/rag-book-review.md`),
/// so a new game version's small shifts pass and a real loss does not; raise it
/// when the search improves.
///
/// A Flutter entrypoint, not `flutter test`: the ONNX embedder is a platform
/// channel (same reason as `eval_lore.dart`). It overwrites build/windows
/// Release ava.exe like the other tools here, so `--profile` (above) leaves a
/// running app alone. Reads the game data in `<app-support>/universe/`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;

import 'package:ava/core/ml/text_embedder.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/data/db/universe_open.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/domain/lore/place_guide.dart';
import 'package:ava/game/domain/lore/question_parser.dart';
import 'package:ava/game/domain/lore/retrieval_metrics.dart';
import 'package:ava/game/domain/usecases/ask_lore.dart';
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

/// [key] from the environment, else its `--dart-define` value ('' when neither).
String _setting(String key, String defined) => Platform.environment[key] ?? defined;

const _corpusOut = String.fromEnvironment('AVA_CORPUS_OUT');
const _modelRoot = String.fromEnvironment('AVA_MODEL_ROOT');
const _channel = String.fromEnvironment('AVA_CHANNEL', defaultValue: 'live');

void _out(String s) {
  stderr.writeln(s);
  _transcript.writeln(s);
}

Future<void> _run() async {
  var code = 0;
  // Not in the repository, so a fresh checkout (CI) has none.
  Directory('reports').createSync(recursive: true);
  try {
    code = await _eval();
  } catch (e, st) {
    _out('[passage_eval] FAILED: $e\n$st');
    code = 1;
  }
  File('reports/passage_eval.txt').writeAsStringSync(_transcript.toString());
  final out = _setting('AVA_CORPUS_OUT', _corpusOut);
  if (out.isNotEmpty) File('$out/passage-eval.txt').writeAsStringSync(_transcript.toString());
  exit(code);
}

Future<int> _eval() async {
  final appSupport = (await getApplicationSupportDirectory()).path;
  final buildDir = _setting('AVA_CORPUS_OUT', _corpusOut);
  final modelRoot = _setting('AVA_MODEL_ROOT', _modelRoot);
  final UniverseFiles? files;
  if (buildDir.isNotEmpty) {
    files = universeFilesAt(buildDir, channel: _setting('AVA_CHANNEL', _channel));
    if (files == null) throw StateError('No game database in $buildDir (game-<channel>.sqlite).');
  } else {
    final located = locateUniverse(
      appSupport,
      gameSchema: UniverseDatabase.kGameSchemaVersion,
      onlineSchema: UniverseDatabase.kOnlineSchemaVersion,
      singleSchema: UniverseDatabase.kSchemaVersion,
    );
    files = located.files;
    if (files == null) {
      throw StateError('No usable game data in ${universeDir(appSupport)} (${located.state.name}): '
          'run tool/lore/refresh_corpus.ps1 -Install first.');
    }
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

  final modelDir = modelRoot.isNotEmpty ? modelRoot : appSupport;
  if (!OnnxTextEmbedder.isInstalled(modelDir)) {
    throw StateError('No embedding model in $modelDir: passages cannot be searched without it.');
  }
  final embedder = await OnnxTextEmbedder.load(modelDir);
  final repo = DriftLoreRepository(db,
      embedder: embedder,
      places: PlaceGuide.fromJson(await rootBundle.loadString('assets/game/data/sc_places.json')));
  await repo.warmUp();

  final fixture = jsonDecode(File(_corpusPath).readAsStringSync()) as Map<String, dynamic>;
  final cases = (fixture['cases'] as List).cast<Map<String, dynamic>>();
  final gate = fixture['gate'] as Map<String, dynamic>? ??
      (throw const FormatException('passage_corpus.json has no "gate" (minRecall, minMrr)'));
  final minRecall = (gate['minRecall'] as num).toDouble();
  final minMrr = (gate['minMrr'] as num).toDouble();
  const parser = QuestionParser();
  final scored = <RetrievalCase>[];
  final deepScored = <RetrievalCase>[]; // `deep: true`: reported, never gated
  final strays = <String>[];
  var none = 0;
  var answersRight = 0;
  var answersAsked = 0;
  var answerWords = 0;
  final records = <Map<String, Object?>>[];
  for (final c in cases) {
    final ask = c['ask'] as String;
    // `answerContains`: what the whole turn says (search, place or article, piece, template),
    // not which article was found; one of the phrases must be in the reply.
    if (c['answerContains'] case final List want) {
      final lore = AskLore(
        repository: repo,
        session: LoreSession(),
        synthesizer: TemplateLoreSynthesizer(random: Random(0)),
      );
      final reply = await lore.ask(ask, languageTag: 'en-US');
      final text = reply.answer.toLowerCase();
      final ok = want.cast<String>().any((w) => text.contains(w.toLowerCase()));
      final words = reply.answer.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
      answersAsked++;
      answerWords += words;
      if (ok) answersRight++;
      final line = reply.answer.replaceAll(RegExp(r'\s+'), ' ');
      _out('${ok ? 'PASS' : 'FAIL'} answer  $ask  ($words words) -> '
          '${line.length > 150 ? '${line.substring(0, 150)}...' : line}');
      records.add({'ask': ask, 'answerContains': want, 'words': words, 'ok': ok});
      continue;
    }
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
    final deep = c['deep'] == true;
    (deep ? deepScored : scored).add(rc);
    _out('${rc.complete ? 'PASS' : 'FAIL'}${deep ? ' deep' : ''}  $ask  recall ${rc.recall.toStringAsFixed(2)} '
        'rr ${rc.rr.toStringAsFixed(2)} -> $shown');
    records.add({
      'ask': ask,
      if (deep) 'deep': true,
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
  final deepReport = deepScored.isEmpty ? null : RetrievalReport(deepScored);
  if (deepReport != null) {
    _out('\nDeep-in-the-article questions (not in the gate): $deepReport');
  }
  if (answersAsked > 0) {
    _out('\nAnswer-level (the text of the reply, not in the gate): $answersRight/$answersAsked '
        'hold the answer, ${(answerWords / answersAsked).round()} words on average');
  }
  final failures = [
    if (report.meanRecall < minRecall)
      'recall ${report.meanRecall.toStringAsFixed(3)} is under the floor $minRecall',
    if (report.mrr < minMrr) 'MRR ${report.mrr.toStringAsFixed(3)} is under the floor $minMrr',
    for (final s in strays) 'a lookalike got a passage: $s',
  ];
  _out(failures.isEmpty ? 'GATE passed (recall >= $minRecall, MRR >= $minMrr, no strays)' : 'GATE FAILED:');
  for (final f in failures) {
    _out('  $f');
  }
  final result = const JsonEncoder.withIndent('  ').convert({
    'passed': failures.isEmpty,
    'failures': failures,
    'summary': {
      'questions': scored.length,
      'recall': report.meanRecall,
      'precision': report.meanPrecision,
      'mrr': report.mrr,
      'strayPassages': strays,
    },
    if (deepReport != null)
      'deep': {
        'questions': deepScored.length,
        'recall': deepReport.meanRecall,
        'precision': deepReport.meanPrecision,
        'mrr': deepReport.mrr,
      },
    if (answersAsked > 0)
      'answers': {'asked': answersAsked, 'right': answersRight, 'meanWords': answerWords / answersAsked},
    'gate': {'minRecall': minRecall, 'minMrr': minMrr},
    'cases': records,
  });
  File('reports/passage_eval.json').writeAsStringSync(result);
  if (buildDir.isNotEmpty) File('$buildDir/passage-eval.json').writeAsStringSync(result);
  return failures.isEmpty ? 0 : 1;
}
