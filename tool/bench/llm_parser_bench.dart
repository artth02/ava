// Would a local LLM understand lore questions better than the rules? Runs
// every question through both and scores what each says the question is
// about (the LoreAttribute labels), and what the LLM costs per question.
// Not part of `flutter test` (it lives under tool/); run it from the project
// root against the real corpus, with llama-server and a model installed:
//
//   $env:AVA_LORE_DB = "$env:APPDATA\com.ava\ava\universe\universe.sqlite"
//   flutter test tool/bench/llm_parser_bench.dart
//
// The questions: every turn of test/fixtures/lore_question_corpus.json that
// says what it's about (`about`), and [_paraphrases] below, phrasings the
// rules' word list doesn't hold. The names in a question are resolved by
// the app's own EntityIndex for both sides: the LLM is only asked what the
// question asks about, the part the rules do with a word list.
//
// Environment (all optional):
//   AVA_LLM_MODEL       a .gguf (default: Qwen3-0.6B-Q4_K_M in <app-support>/models)
//   AVA_LLAMA_SERVER    llama-server.exe (default: <app-support>/bin/llama)
//   AVA_LLAMA_THREADS   threads (default 4, as the app runs it)
//
// Starts its own llama-server on :8180, prints a table, writes
// reports/llm_parser_bench.json.
import 'dart:convert';
import 'dart:io';

import 'package:ava/core/llm/chat_completion_client.dart';
import 'package:ava/game/data/db/universe_open.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/question_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Phrasings found in conversation that the rules' word list doesn't hold,
/// with what they ask about.
const _paraphrases = <(String, List<String>)>[
  ('how quick is the Arrow', ['speed']),
  ("what's the Arrow's max velocity", ['speed']),
  ('what does the Gladius top out at', ['speed']),
  ('is the Gladius nippy', ['speed']),
  ('how hard does the Panther Repeater hit', ['DPS']),
  ('how much punch does the Gladius pack', ['DPS']),
  ('how tough is the Gladius', ['hull health']),
  ('how much of a beating can the Arrow take', ['hull health']),
  ('how much can the Hull C haul', ['cargo']),
  ('what can the Hull C carry', ['cargo']),
  ('how many people does the Cutlass Black need to fly', ['crew']),
  ('who builds the Arrow', ['manufacturer']),
  ('which company makes the Gladius', ['manufacturer']),
  ('what kind of ship is the Gladius', ['role']),
  ('what job is the Hull C made for', ['role']),
  ('how heavy is the Panther Repeater', ['mass']),
  ('how far does the Panther Repeater reach', ['range']),
  ('how fast does the Panther Repeater shoot', ['rate of fire']),
  ('how long does the Assailant IV Missile need to lock', ['lock time']),
  ('what does a Cutlass Black go for', ['price']),
  ('how much does a Cutlass Black go for', ['price']),
  ('where would I pick up some iron', ['location']),
  ('how strong are the Gladius shields', ['shield']),
];

/// Every label once, the order the prompt lists them.
final _labels = {for (final a in LoreAttribute.values) a.label}.toList();

/// [labels] plus every label one of them stands in for (`kAlternativeAttributes`:
/// "speed" is a ship's or a missile's), so either side may name either.
Set<String> _expand(Iterable<String> labels) => {
      ...labels,
      for (final g in kAlternativeAttributes)
        if (g.any((a) => labels.contains(a.label))) ...g.map((a) => a.label),
    };

bool _same(Iterable<String> got, Iterable<String> want) {
  final a = _expand(got), b = _expand(want);
  return a.length == b.length && a.containsAll(b);
}

String _system() => 'You read questions about the game Star Citizen and say what they ask about. '
    'Reply with JSON only: {"about": [labels]}. Use only these labels: ${_labels.join(', ')}. '
    'An empty list means a general "tell me about it". Names are already resolved; never add a name.';

double _pct(List<double> sorted, double p) =>
    sorted.isEmpty ? 0 : sorted[((sorted.length - 1) * p).round()];

void main() {
  final env = Platform.environment;
  final appSupport = '${env['APPDATA']}\\com.ava\\ava';
  final model = env['AVA_LLM_MODEL'] ?? '$appSupport\\models\\Qwen3-0.6B-Q4_K_M.gguf';
  final server = env['AVA_LLAMA_SERVER'] ?? '$appSupport\\bin\\llama\\llama-server.exe';
  final threads = env['AVA_LLAMA_THREADS'] ?? '4';
  const port = 8180;

  test('llm parser bench', () async {
    final tmp = Directory.systemTemp.createTempSync('ava_llm_bench');
    final files = universeFilesAt(env['AVA_LORE_DB']!) ?? (throw StateError('no game database at ${env['AVA_LORE_DB']!}'));
    final db = await openUniverse(copyUniverse(files, tmp));
    final llama = await Process.start(server, [
      '-m', model, '--host', '127.0.0.1', '--port', '$port', '-c', '2048', '-t', threads,
      '--jinja', '--reasoning-format', 'none', '--reasoning-budget', '0', '-np', '1', '--no-webui',
    ]);
    llama.stdout.drain<void>();
    llama.stderr.drain<void>();
    try {
      final client = ChatCompletionClient(
          endpoint: Uri.parse('http://127.0.0.1:$port/v1/chat/completions'),
          timeout: const Duration(seconds: 60));
      await _waitReady(port);

      final repo = DriftLoreRepository(db);
      await repo.warmUp();
      final cases = ((jsonDecode(File('test/fixtures/lore_question_corpus.json').readAsStringSync())
              as Map<String, dynamic>)['cases'] as List)
          .cast<Map<String, dynamic>>();
      final questions = <(String, List<String>, String)>[
        for (final c in cases)
          if (c['about'] case final List<dynamic> about)
            (c['ask'] as String, about.cast<String>(), 'corpus'),
        for (final (q, about) in _paraphrases) (q, about, 'paraphrase'),
      ];

      final rows = <Map<String, Object?>>[];
      final ms = <double>[];
      for (final (question, want, set) in questions) {
        final hits = repo.resolveEntities(question);
        final rules = const QuestionParser().parse(question, entityHits: hits).askedAbout.map((a) => a.label);
        final names = hits.map((h) => h.ref.name).join(', ');
        final result = await client.complete(ChatCompletionRequest(
          messages: [
            ChatMessage(role: 'system', content: _system()),
            ChatMessage(role: 'user', content: 'Question: $question\nNames in it: ${names.isEmpty ? 'none' : names}'),
          ],
          temperature: 0,
          maxTokens: 60,
          seed: 1,
        ));
        final (llm, took, tokens) = switch (result) {
          Success(:final content, :final elapsed, :final timings) => (
              _labelsIn(content),
              elapsed.inMicroseconds / 1000,
              '${timings?.promptTokens ?? '?'}+${timings?.generatedTokens ?? '?'}'
            ),
          Failure(:final detail) => (<String>['error: $detail'], 0.0, '-'),
        };
        ms.add(took);
        rows.add({
          'set': set,
          'question': question,
          'want': want,
          'rules': rules.toList(),
          'llm': llm,
          'rulesRight': _same(rules, want),
          'llmRight': _same(llm, want),
          'ms': took,
          'tokens': tokens,
        });
      }

      ms.sort();
      final out = StringBuffer()
        ..writeln('LLM parser bench: ${model.split(RegExp(r'[\\/]')).last}, $threads threads')
        ..writeln();
      for (final set in ['corpus', 'paraphrase']) {
        final of = rows.where((r) => r['set'] == set).toList();
        final rules = of.where((r) => r['rulesRight'] == true).length;
        final llm = of.where((r) => r['llmRight'] == true).length;
        out.writeln('${set.padRight(10)} rules $rules/${of.length}   llm $llm/${of.length}');
      }
      out
        ..writeln('llm time per question: p50 ${_pct(ms, 0.5).round()} ms, p95 ${_pct(ms, 0.95).round()} ms')
        ..writeln()
        ..writeln('where they differ (want | rules | llm):');
      for (final r in rows.where((r) => r['rulesRight'] != r['llmRight'] || r['llmRight'] != true)) {
        out.writeln('  ${r['rulesRight'] == true ? 'R' : ' '}${r['llmRight'] == true ? 'L' : ' '} '
            '${r['question']}: ${r['want']} | ${r['rules']} | ${r['llm']} (${(r['ms'] as double).round()} ms)');
      }
      // ignore: avoid_print
      print(out);

      Directory('reports').createSync(recursive: true);
      File('reports/llm_parser_bench.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert({
        'model': model,
        'threads': threads,
        'p50Ms': _pct(ms, 0.5),
        'p95Ms': _pct(ms, 0.95),
        'rows': rows,
      }));
    } finally {
      llama.kill();
      await db.close();
      tmp.deleteSync(recursive: true);
    }
  },
      skip: env['AVA_LORE_DB'] == null ? 'set AVA_LORE_DB to a universe.sqlite or a folder with the two halves' : false,
      timeout: const Timeout(Duration(minutes: 20)));
}

/// The labels in the model's reply: its JSON when it parses, else any known
/// label it wrote.
List<String> _labelsIn(String content) {
  final json = RegExp(r'\{.*\}', dotAll: true).firstMatch(content)?.group(0);
  if (json != null) {
    try {
      final about = (jsonDecode(json) as Map<String, dynamic>)['about'];
      if (about is List) return [for (final a in about) if (_labels.contains(a)) a as String];
    } catch (_) {}
  }
  return [for (final l in _labels) if (content.contains('"$l"')) l];
}

Future<void> _waitReady(int port) async {
  final http = HttpClient();
  for (var i = 0; i < 240; i++) {
    try {
      final res = await (await http.getUrl(Uri.parse('http://127.0.0.1:$port/health'))).close();
      await res.drain<void>();
      if (res.statusCode == 200) return;
    } catch (_) {}
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  throw StateError('llama-server never came up on :$port');
}
