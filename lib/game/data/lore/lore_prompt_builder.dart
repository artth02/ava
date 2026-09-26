/// The prompt `LlmLorePolisher` sends `llama-server` — stage 6 of the lore
/// pipeline, "humanize". The response builder (`TemplateLoreSynthesizer`)
/// has already decided every fact and composed a correct, concise DRAFT; the
/// model only rewords it as speech. A constant system prefix per language
/// (so `cache_prompt` actually hits) plus a small user block: the pilot's
/// QUESTION and the DRAFT, nothing else — no facts to pick from, so nothing
/// to invent from.
///
/// Plain-text output, deliberately no JSON-schema grammar: llama-server
/// rejects a grammar-constrained request to Qwen3 with thinking disabled
/// (HTTP 400, "Unexpected empty grammar stack after accepting piece:
/// `<think>`" — found live with `tool/lore/eval_lore.dart`), and one
/// sentence needs no structure. `LlmLorePolisher`'s guards check the text.
library;

import '../../../core/llm/chat_completion_client.dart';
import '../../../domain/reply_language.dart';

class LorePromptBuilder {
  const LorePromptBuilder();

  static const kSystemPromptTemplate = '''
You are A.V.A, a Star Citizen pilot's ship AI, talking to them over comms.
Rewrite DRAFT as your spoken reply to QUESTION: one or two short, natural sentences that lead with
what was asked. Keep every number, unit and name exactly as written in DRAFT. Add nothing that is
not in DRAFT; you may leave out a detail the question did not ask for. No lists, no dashes, no
greetings. Reply in {languageLine}; keep item, ship and place names in English. Reply with the
reworded text only, no quotes or labels. Turn a terse list into a spoken sentence.
Example. QUESTION: How heavy is the Panther Repeater? DRAFT: The CF-337 Panther Repeater weighs
200 kg. REPLY: The Panther Repeater comes in at 200 kg.
Example. QUESTION: Which light fighter is the fastest? DRAFT: Fastest light fighters: Arrow
(1,236 m/s), Gladius (1,193 m/s) and Aurora MR (1,140 m/s). REPLY: The Arrow is the fastest at
1,236 m/s, then the Gladius at 1,193 and the Aurora MR at 1,140.''';

  /// Byte-identical for the same [languageTag] across calls — the constant
  /// half of the prompt `cache_prompt` is meant to hit on.
  String systemPrompt(String languageTag) => kSystemPromptTemplate.replaceFirst(
      '{languageLine}', '${replyLanguageName(languageTag)} ($languageTag)');

  List<ChatMessage> build({
    required String question,
    required String draft,
    required String languageTag,
  }) =>
      [
        ChatMessage(role: 'system', content: systemPrompt(languageTag)),
        ChatMessage(role: 'user', content: 'QUESTION: $question\nDRAFT: $draft'),
      ];
}
