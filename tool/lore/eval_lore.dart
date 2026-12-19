/// Runs the lore question corpus through the **full** pipeline — real corpus,
/// real embedder, and the installed LLM tier polishing each draft — and
/// prints question → understood → draft → polished (or why the draft was
/// kept). The unit tests cover the polish guards with a fake LLM; this is
/// the manual check that the real model rewords well.
///
///   flutter run -d windows --release -t tool/lore/eval_lore.dart
///   flutter run -d windows --release -t tool/lore/eval_lore.dart --dart-define=AVA_LORE_MODEL=quality
///   flutter run -d windows --release -t tool/lore/eval_lore.dart --dart-define=AVA_LLAMA_THREADS=4
///
/// Follow-up turns (`then`) are replayed as spoken. Every turn prints its
/// time by stage (the trace dialog's breakdown: embedding, vector search,
/// polish with llama-server's token timings), and the run ends with the mean
/// per stage — where a lore answer's CPU goes. `AVA_LLAMA_THREADS` overrides
/// llama-server's `-t` to compare thread counts.
///
/// Comparing models: `AVA_LORE_MODEL_FILE=<abs .gguf>` runs any model file
/// instead of the tier's, and `AVA_LORE_LANG=<tag>` asks for replies in
/// another language. Every setting is read from the environment first, then
/// from `--dart-define`, so one build runs any number of comparisons:
///
///   flutter build windows --release -t tool/lore/eval_lore.dart
///   $env:AVA_LORE_MODEL_FILE="C:\models\gemma-3-270m-it-Q8_0.gguf"; $env:AVA_LORE_LANG="pt-BR"
///   build\windows\x64\runner\Release\ava.exe      # from the project root
///
/// The transcript is also written to reports/eval_lore.txt and a summary
/// (changed / identical / rejected polishes, polish ms, token rates) plus
/// every turn to reports/eval_lore.json.
///
/// A Flutter entrypoint, not `dart run`: the ONNX embedder is a platform
/// channel and `path_provider` needs the engine (same reason as
/// `build_universe_db.dart`). Reads `test/fixtures/lore_question_corpus.json`
/// and the game data in `<app-support>/universe/`; with no LLM
/// installed it still prints every draft.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ava/core/llm/chat_completion_client.dart';
import 'package:ava/core/llm/llama_paths.dart';
import 'package:ava/core/llm/llama_server_manager.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/ml/text_embedder.dart';
import 'package:ava/core/platform/process_job_windows.dart';
import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/data/db/universe_open.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/data/lore/llm_lore_polisher.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/domain/lore/place_guide.dart';
import 'package:ava/game/domain/usecases/ask_lore.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const _corpusPath = 'test/fixtures/lore_question_corpus.json';

/// The Polish stage's detail, as `LlmTimings.describe` writes it.
final _llmTimings = RegExp(r'(\d+) prompt tok(?: \(\d+ cached\))? / (\d+) ms · (\d+) tok / (\d+) ms');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: Text('Evaluating lore answers… see the console.')),
  ));
  unawaited(_run());
}

final _transcript = StringBuffer();

void _out(String s) {
  stderr.writeln(s);
  _transcript.writeln(s);
}

/// [key] from the environment, else its `--dart-define` value.
String _setting(String key, String defined) => Platform.environment[key] ?? defined;

Future<void> _run() async {
  var code = 0;
  try {
    await _eval();
  } catch (e, st) {
    _out('[eval_lore] FAILED: $e\n$st');
    code = 1;
  }
  Directory('reports').createSync(recursive: true);
  File('reports/eval_lore.txt').writeAsStringSync(_transcript.toString());
  exit(code);
}

Future<void> _eval() async {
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
  final embedder = OnnxTextEmbedder.isInstalled(appSupport)
      ? await OnnxTextEmbedder.load(appSupport)
      : null;
  final repo = DriftLoreRepository(db,
      embedder: embedder,
      places: PlaceGuide.fromJson(await rootBundle.loadString('assets/game/data/sc_places.json')));
  await repo.warmUp();

  final tier = LoreModel.fromId(
      _setting('AVA_LORE_MODEL', const String.fromEnvironment('AVA_LORE_MODEL', defaultValue: 'fast')));
  final modelOverride =
      _setting('AVA_LORE_MODEL_FILE', const String.fromEnvironment('AVA_LORE_MODEL_FILE'));
  final languageTag =
      _setting('AVA_LORE_LANG', const String.fromEnvironment('AVA_LORE_LANG', defaultValue: 'en-US'));
  final log = ConsoleLog();

  LlamaServerManager? manager;
  LoreAnswerSynthesizer synthesizer = TemplateLoreSynthesizer(withOpeners: false);
  final binary = await resolveLlamaBinary();
  final String? model;
  if (modelOverride.isEmpty) {
    model = await resolveLlamaModel(tier.fileName);
  } else if (File(modelOverride).existsSync()) {
    model = modelOverride;
  } else {
    throw StateError('AVA_LORE_MODEL_FILE does not exist: $modelOverride');
  }
  if (binary == null || model == null) {
    _out('LLM tier "${tier.id}" not installed (binary: ${binary != null}, model: ${model != null}) '
        '— printing drafts only.\n');
  } else {
    final threads = int.parse(
        _setting('AVA_LLAMA_THREADS', const String.fromEnvironment('AVA_LLAMA_THREADS', defaultValue: '0')));
    manager = LlamaServerManager(
      modelFileName: p.basename(model),
      resolveModel: () async => model,
      contextSize: tier.contextSize,
      threads: threads > 0 ? threads : null,
      // Not the app's 8178: a running A.V.A keeps its own server there, and
      // the eval must measure the one it started.
      port: 8179,
      log: log,
      processJob: Platform.isWindows ? WindowsProcessJob(log: log) : null,
    );
    _out('Starting llama-server (${p.basename(model)}, ${manager.threads} threads of '
        '${Platform.numberOfProcessors}, replies in $languageTag)…');
    final status = await manager.ensureRunning();
    if (status != LlamaServerStatus.ready) {
      throw StateError('llama-server did not become ready: $status');
    }
    synthesizer = LlmLorePolisher(
      llm: ChatCompletionClient(endpoint: manager.chatCompletionsUri),
      builder: TemplateLoreSynthesizer(withOpeners: false),
      log: log,
    );
  }

  final cases = ((jsonDecode(File(_corpusPath).readAsStringSync()) as Map)['cases'] as List)
      .cast<Map<String, dynamic>>();
  var polished = 0;
  var kept = 0;
  var turns = 0;
  final stageMs = <String, List<int>>{};
  final polishMs = <int>[];
  var identical = 0;
  final rejectedBy = <String, int>{};
  var failed = 0;
  var promptTok = 0, promptMs = 0, genTok = 0, genMs = 0;
  final records = <Map<String, Object?>>[];
  try {
    for (final c in cases) {
      final lore = AskLore(repository: repo, session: LoreSession(), synthesizer: synthesizer);
      final said = [
        c['ask'] as String,
        for (final t in ((c['then'] as List?) ?? const []).cast<Map<String, dynamic>>())
          t['say'] as String,
      ];
      for (final (i, text) in said.indexed) {
        // `history` is synchronous — the stream would deliver a turn's
        // warning only after the next turn started.
        final seen = log.history.length;
        final reply = i > 0 && lore.session.isPending
            ? await lore.continueSession(text, languageTag: languageTag)
            : await lore.ask(text, languageTag: languageTag);
        _out(i == 0 ? 'Q: $text' : '   then: $text');
        if (reply == null) {
          _out('   (no reply: still waiting)');
          continue;
        }
        turns++;
        final rejections = [
          for (final e in log.history.skip(seen))
            if (e.kind == LogKind.warning) e.message,
        ];
        _out('   understood: ${reply.understood}');
        if (reply.mode == LoreReplyMode.polished) {
          polished++;
          _out('   draft:      ${reply.draft}');
          _out('   polished:   ${reply.answer}');
        } else {
          _out('   draft:      ${reply.answer}');
          if (manager != null) {
            final why = rejections.isNotEmpty
                ? rejections.last
                : reply.hedged || reply.outcome != LoreOutcome.answered
                    ? 'not polished: ${reply.hedged ? 'hedged' : reply.outcome.name}'
                    : 'not polished';
            if (rejections.isNotEmpty) kept++;
            _out('   kept draft: $why');
          }
        }
        _out('   time:       ${stageSummary(reply)}');
        for (final s in reply.stages) {
          if (s.label == 'Polish' && s.detail.isNotEmpty) _out('   polish:     ${s.detail}');
          if (s.durationMs != null) (stageMs[s.label] ??= []).add(s.durationMs!);
        }

        // The polish's own tally: did it run, and what came of it.
        final polish = reply.stages.where((s) => s.label == 'Polish').lastOrNull;
        final ran = polish != null && polish.status != TraceStepStatus.skipped;
        if (ran) {
          polishMs.add(polish.durationMs ?? 0);
          if (_llmTimings.firstMatch(polish.detail) case final m?) {
            promptTok += int.parse(m[1]!);
            promptMs += int.parse(m[2]!);
            genTok += int.parse(m[3]!);
            genMs += int.parse(m[4]!);
          }
          if (polish.status == TraceStepStatus.error) {
            if (polish.detail.startsWith('rejected: ')) {
              final reason = polish.detail.substring(10).split(':').first;
              rejectedBy[reason] = (rejectedBy[reason] ?? 0) + 1;
            } else {
              failed++;
            }
          } else if (reply.answer == reply.draft) {
            identical++;
          }
        }
        records.add({
          'said': text,
          'mode': reply.mode.name,
          'polishRan': ran,
          'draft': reply.draft ?? reply.answer,
          'answer': reply.answer,
          'polish': polish?.detail,
          'polishMs': ran ? polish.durationMs : null,
        });
      }
      _out('');
    }
    _out('${cases.length} questions, $turns turns · $polished polished · '
        '$kept drafts kept by a guard');
    _out('mean per stage over the turns that ran it (ms):');
    for (final e in stageMs.entries) {
      final sorted = [...e.value]..sort();
      final mean = sorted.fold<int>(0, (a, b) => a + b) / sorted.length;
      _out('  ${e.key.padRight(16)} mean ${mean.toStringAsFixed(1).padLeft(7)} · '
          'max ${sorted.last.toString().padLeft(5)} · ${sorted.length} turns');
    }

    polishMs.sort();
    final rejected = rejectedBy.values.fold<int>(0, (a, b) => a + b);
    final summary = {
      'model': model == null ? null : p.basename(model),
      'threads': manager?.threads,
      'languageTag': languageTag,
      'turns': turns,
      'polishCalls': polishMs.length,
      'changed': polished - identical,
      'identical': identical,
      'rejected': rejected,
      'rejectedBy': rejectedBy,
      'failed': failed,
      'polishMeanMs': polishMs.isEmpty ? null : polishMs.reduce((a, b) => a + b) / polishMs.length,
      'polishP95Ms': polishMs.isEmpty ? null : polishMs[((polishMs.length - 1) * 0.95).round()],
      'promptTokPerS': promptMs == 0 ? null : promptTok * 1000 / promptMs,
      'genTokPerS': genMs == 0 ? null : genTok * 1000 / genMs,
      'genTokPerAnswer': polishMs.isEmpty ? null : genTok / polishMs.length,
    };
    _out('summary: ${jsonEncode(summary)}');
    Directory('reports').createSync(recursive: true);
    File('reports/eval_lore.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({'summary': summary, 'turns': records}));
  } finally {
    await manager?.dispose();
    await embedder?.dispose();
    await db.close();
  }
}
