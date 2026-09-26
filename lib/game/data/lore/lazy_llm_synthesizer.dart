/// How the app replies once the LLM tier is installed: an English reply is
/// the response builder's draft as it stands, with no LLM; any other reply
/// language is that draft translated by the LLM ([LlmLorePolisher]).
///
/// Rewording English didn't pay for its CPU. Measured 2026-09-26 with
/// `tool/lore/eval_lore.dart`: of 37 rewordings, 9 were rejected by the
/// guards, 13 came back identical to the draft and 3 only spelled out
/// units, at ~2.3 CPU-seconds each. So an English question never starts
/// `llama-server`.
///
/// Never blocks a question on a cold start: while the server isn't ready
/// the draft is the reply for that turn, and a start is kicked off for the
/// next one.
library;

import 'dart:async';

import '../../../core/llm/llama_server_manager.dart';
import '../../../core/logging/console_log.dart';
import '../../../domain/reply_language.dart';
import '../../domain/lore/lore_reply.dart';
import '../../domain/lore/lore_session.dart';
import 'llm_lore_polisher.dart' show polishSkipped;

class LazyLlmSynthesizer implements LoreAnswerSynthesizer {
  LazyLlmSynthesizer({
    required this.manager,
    required this.draft,
    required this.llmFactory,
    this.log,
  });

  final LlamaServerManager manager;

  /// The response builder without openers: the reply whenever the LLM
  /// isn't used.
  final LoreAnswerSynthesizer draft;

  /// Builds the translating polisher, once, the first time it's needed.
  final LoreAnswerSynthesizer Function() llmFactory;
  final ConsoleLog? log;
  LoreAnswerSynthesizer? _llm;

  @override
  Future<LoreReply> synthesize(
    LoreDecision decision, {
    required String languageTag,
    int? turnSeed,
    List<LoreTurn> history = const [],
  }) async {
    Future<LoreReply> drafted(String why) async => (await draft.synthesize(decision,
            languageTag: languageTag, turnSeed: turnSeed, history: history))
        .withStage(polishSkipped(why));

    if (isEnglishReply(languageTag)) return drafted('English: the draft is the reply');
    if (!manager.isReady) {
      if (manager.status != LlamaServerStatus.starting) {
        log?.info('Lore LLM warming up — answering in English for now');
        unawaited(manager.ensureRunning());
      }
      return drafted('LLM warming up');
    }
    return (_llm ??= llmFactory())
        .synthesize(decision, languageTag: languageTag, turnSeed: turnSeed, history: history);
  }
}
