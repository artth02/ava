import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:ava/core/llm/chat_completion_client.dart';
import 'package:ava/core/llm/llama_server_manager.dart';
import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/domain/reply_language.dart';
import 'package:ava/game/data/lore/lazy_llm_synthesizer.dart';
import 'package:ava/game/data/lore/llm_lore_polisher.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeProcess implements Process {
  final _exit = Completer<int>();
  @override
  int get pid => 4242;
  @override
  Stream<List<int>> get stdout => const Stream.empty();
  @override
  Stream<List<int>> get stderr => const Stream.empty();
  @override
  IOSink get stdin => throw UnimplementedError();
  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    if (!_exit.isCompleted) _exit.complete(0);
    return true;
  }

  @override
  Future<int> get exitCode => _exit.future;
}

const _mass = Answer(LoreContext(
  frame: QuestionFrame(
      rawText: "What's the mass of the Panther Repeater?",
      kind: QuestionKind.describe,
      attributes: {LoreAttribute.mass}),
  candidates: [
    LoreCandidate(
      ref: EntityRef(kind: EntityKind.item, id: 'KLWE_LaserRepeater_S3', name: 'CF-337 Panther Repeater'),
      facts: {'mass': '200 kg'},
    ),
  ],
));

void main() {
  late int spawns;
  late LlamaServerManager manager;
  late FakeLlm llm;
  late LazyLlmSynthesizer synth;

  setUp(() {
    spawns = 0;
    manager = LlamaServerManager(
      modelFileName: 'm.gguf',
      starter: (exe, args) async {
        spawns++;
        return _FakeProcess();
      },
      probe: (uri) async => true,
      resolveBinary: () async => 'llama-server',
      resolveModel: () async => 'm.gguf',
    );
    llm = FakeLlm(queue: [
      const Success(content: 'O CF-337 Panther Repeater pesa 200 kg.', elapsed: Duration.zero),
    ]);
    TemplateLoreSynthesizer draft() => TemplateLoreSynthesizer(random: Random(1), withOpeners: false);
    synth = LazyLlmSynthesizer(
      manager: manager,
      draft: draft(),
      llmFactory: () => LlmLorePolisher(llm: llm, builder: draft()),
    );
  });

  tearDown(() => manager.dispose());

  test('an English reply is the draft: no LLM call, no server started', () async {
    await manager.ensureRunning(); // even with the server up
    spawns = 0;

    final reply = await synth.synthesize(_mass, languageTag: 'en-US');

    expect(reply.answer, 'The CF-337 Panther Repeater weighs 200 kg.');
    expect(reply.mode, LoreReplyMode.template);
    expect(llm.requests, isEmpty);
    expect(reply.stages.last.label, 'Polish');
    expect(reply.stages.last.status, TraceStepStatus.skipped);
    expect(reply.stages.last.detail, 'English: the draft is the reply');

    final cold = LazyLlmSynthesizer(
        manager: LlamaServerManager(
          modelFileName: 'm.gguf',
          starter: (exe, args) async {
            spawns++;
            return _FakeProcess();
          },
          probe: (uri) async => true,
          resolveBinary: () async => 'llama-server',
          resolveModel: () async => 'm.gguf',
        ),
        draft: TemplateLoreSynthesizer(random: Random(1), withOpeners: false),
        llmFactory: () => throw StateError('English never builds the LLM'));
    await cold.synthesize(_mass, languageTag: 'en-GB');
    expect(spawns, 0, reason: 'an English question never starts llama-server');
  });

  test('another reply language: the draft while the server warms, then the LLM translates it',
      () async {
    final warming = await synth.synthesize(_mass, languageTag: 'pt-BR');
    expect(warming.answer, 'The CF-337 Panther Repeater weighs 200 kg.');
    expect(warming.stages.last.detail, 'LLM warming up');
    await manager.ensureRunning(); // joins the start that question kicked off
    expect(spawns, 1, reason: 'the first non-English question starts the server, once');

    final translated = await synth.synthesize(_mass, languageTag: 'pt-BR');
    expect(translated.mode, LoreReplyMode.polished);
    expect(translated.answer, 'O CF-337 Panther Repeater pesa 200 kg.');
    expect(llm.requests.single.messages.first.content, contains('Portuguese (pt-BR)'));
  });

  test('isEnglishReply: any English tag, nothing else', () {
    expect([for (final t in ['en', 'en-US', 'EN-gb']) isEnglishReply(t)], everyElement(isTrue));
    expect([for (final t in ['pt-BR', 'de-DE', 'zh-CN']) isEnglishReply(t)], everyElement(isFalse));
  });
}
