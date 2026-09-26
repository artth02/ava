/// Runs the lore question corpus through the **full** pipeline — real corpus,
/// real embedder, and the installed LLM tier polishing each draft — and
/// prints question → understood → draft → polished (or why the draft was
/// kept). The unit tests cover the polish guards with a fake LLM; this is
/// the manual check that the real model rewords well.
///
///   flutter run -d windows --release -t tool/lore/eval_lore.dart
///   flutter run -d windows --release -t tool/lore/eval_lore.dart --dart-define=AVA_LORE_MODEL=quality
///
/// A Flutter entrypoint, not `dart run`: the ONNX embedder is a platform
/// channel and `path_provider` needs the engine (same reason as
/// `build_universe_db.dart`). Reads `test/fixtures/lore_question_corpus.json`
/// and the placed `<app-support>/universe/universe.sqlite`; with no LLM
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
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/data/lore/llm_lore_polisher.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/domain/usecases/ask_lore.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

const _corpusPath = 'test/fixtures/lore_question_corpus.json';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: Text('Evaluating lore answers… see the console.')),
  ));
  unawaited(_run());
}

void _out(String s) => stderr.writeln(s);

Future<void> _run() async {
  try {
    await _eval();
    exit(0);
  } catch (e, st) {
    stderr.writeln('[eval_lore] FAILED: $e\n$st');
    exit(1);
  }
}

Future<void> _eval() async {
  final appSupport = (await getApplicationSupportDirectory()).path;
  final dbPath = universeDbPath(appSupport);
  final schema = corpusSchemaVersion(dbPath);
  if (schema != UniverseDatabase.kSchemaVersion) {
    throw StateError('No v${UniverseDatabase.kSchemaVersion} corpus at $dbPath (found: $schema) — '
        'run tool/lore/refresh_corpus.ps1 first.');
  }

  final db = UniverseDatabase(NativeDatabase(File(dbPath)));
  final embedder = OnnxTextEmbedder.isInstalled(appSupport)
      ? await OnnxTextEmbedder.load(appSupport)
      : null;
  final repo = DriftLoreRepository(db, embedder: embedder);
  await repo.warmUp();

  const tierId = String.fromEnvironment('AVA_LORE_MODEL', defaultValue: 'fast');
  final tier = LoreModel.fromId(tierId);
  final log = ConsoleLog();

  LlamaServerManager? manager;
  LoreAnswerSynthesizer synthesizer = TemplateLoreSynthesizer(withOpeners: false);
  final binary = await resolveLlamaBinary();
  final model = await resolveLlamaModel(tier.fileName);
  if (binary == null || model == null) {
    _out('LLM tier "${tier.id}" not installed (binary: ${binary != null}, model: ${model != null}) '
        '— printing drafts only.\n');
  } else {
    manager = LlamaServerManager(
      modelFileName: tier.fileName,
      contextSize: tier.contextSize,
      log: log,
      processJob: Platform.isWindows ? WindowsProcessJob(log: log) : null,
    );
    _out('Starting llama-server (${tier.fileName})…');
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
  try {
    for (final c in cases) {
      final ask = c['ask'] as String;
      // `history` is synchronous — the stream would deliver a turn's warning
      // only after the next turn started.
      final seen = log.history.length;
      final lore = AskLore(repository: repo, session: LoreSession(), synthesizer: synthesizer);
      final reply = await lore.ask(ask, languageTag: 'en-US');
      final rejections = [
        for (final e in log.history.skip(seen))
          if (e.kind == LogKind.warning) e.message,
      ];
      _out('Q: $ask');
      _out('   understood: ${reply.understood}');
      if (reply.mode == LoreReplyMode.polished) {
        polished++;
        _out('   draft:      ${reply.draft}');
        _out('   polished:   ${reply.answer}  (${reply.latency.inMilliseconds} ms)');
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
      _out('');
    }
    _out('${cases.length} questions · $polished polished · $kept drafts kept by a guard');
  } finally {
    await manager?.dispose();
    await embedder?.dispose();
    await db.close();
  }
}
