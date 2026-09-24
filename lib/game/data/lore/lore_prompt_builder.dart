/// Builds the two-message prompt [LlmLoreSynthesizer] sends `llama-server` —
/// a constant system prefix (so `cache_prompt` actually hits) plus a variable
/// user block built from the already-decided [LoreDecision]
/// (`docs/lore-rag-plan.md` §6). The LLM only ever sees what this assembles —
/// it phrases, it never decides what's true.
library;

import '../../../core/llm/chat_completion_client.dart';
import '../../../domain/reply_language.dart';
import '../../domain/lore/lore_entities.dart';
import '../../domain/lore/lore_reply.dart';
import '../../domain/lore/lore_session.dart';

class LorePromptBuilder {
  const LorePromptBuilder();

  static const kSystemPromptTemplate = '''
You are A.V.A, the onboard assistant of a Star Citizen pilot. Answer from the FACTS block only.
Direct, warm, one to three short sentences, like a crewmate on comms. Vary your wording between
turns; never open two replies the same way. Never invent names, numbers, prices or places; if the
facts lack something, say so plainly. Sizes are written "size 3". Reply in {languageLine}; keep
item and ship names in English. Output JSON only, matching the schema.
For usedFacts: copy short exact phrases straight out of the FACTS lines above, word for word —
never paraphrase or summarize a fact into your own words there. If you didn't directly quote a
fact line, leave usedFacts empty rather than guess at one.
Style samples (do not copy): "Panther's a size-3 laser repeater from Klaus & Werner, about 545 dps."
"Which size are we talking, 1 through 3?" "No vendor data on that one here, but it ships stock on the Gladius."''';

  /// Byte-identical for the same [languageTag] across calls — the constant
  /// half of the prompt `cache_prompt` is meant to hit on.
  String systemPrompt(String languageTag) => kSystemPromptTemplate.replaceFirst(
      '{languageLine}', '${replyLanguageName(languageTag)} ($languageTag)');

  List<ChatMessage> build(
    LoreDecision decision, {
    required String languageTag,
    List<LoreTurn> history = const [],
  }) =>
      [
        ChatMessage(role: 'system', content: systemPrompt(languageTag)),
        ChatMessage(role: 'user', content: _userBlock(decision, history)),
      ];

  /// The FACTS block's own lines (no leading `- `), exposed so
  /// [LlmLoreSynthesizer] can verify `usedFacts` groundedness against exactly
  /// what was sent, without re-deriving it.
  List<String> factLines(LoreDecision decision) => _factLines(_contextOf(decision));

  String _userBlock(LoreDecision decision, List<LoreTurn> history) {
    final ctx = _contextOf(decision);
    final mode = _mode(decision);
    final facet = _facetOf(decision);
    final options = decision is Ask ? decision.options : const <String>[];

    final buf = StringBuffer()
      ..writeln('MODE: $mode')
      ..writeln('QUESTION: ${ctx.frame.rawText}');
    final asked = ctx.frame.askedAbout;
    if (asked.isNotEmpty) {
      buf.writeln('ASKED ABOUT: ${asked.map((a) => a.label).toSet().join(', ')}');
    }
    if (history.isNotEmpty) {
      final recent = history.length > 2 ? history.sublist(history.length - 2) : history;
      buf.writeln(
          'RECENT: ${recent.map((t) => '${t.question} -> ${t.reply.answer}').join(' | ')}');
    }
    buf.writeln('FACTS:');
    for (final line in _factLines(ctx)) {
      buf.writeln('- $line');
    }
    if (options.isNotEmpty) buf.writeln('OPTIONS: ${options.join(', ')}');
    buf.write('TASK: ${_task(decision, facet)}');
    return buf.toString();
  }

  LoreContext _contextOf(LoreDecision d) => switch (d) {
        Answer(:final context) => context,
        Ask(:final context) => context,
        Teach(:final context) => context,
        NotFound(:final frame) => LoreContext(frame: frame),
      };

  Facet? _facetOf(LoreDecision d) => switch (d) {
        Ask(:final facet) => facet,
        Teach(:final facet) => facet,
        Answer() || NotFound() => null,
      };

  String _mode(LoreDecision d) => switch (d) {
        Answer() => 'ANSWER',
        Ask(:final facet) => 'ASK ${_facetLabel(facet)}',
        Teach(:final facet) => 'TEACH ${_facetLabel(facet)}',
        NotFound() => 'NOT_FOUND',
      };

  String _facetLabel(Facet f) => switch (f) {
        Facet.size => 'size',
        Facet.grade => 'grade',
        Facet.variant => 'variant',
        Facet.ship => 'ship',
      };

  String _task(LoreDecision d, Facet? facet) => switch (d) {
        Answer(:final context) when context.frame.askedAbout.isNotEmpty =>
          'Answer the question directly in one or two sentences, leading with the '
              "ASKED ABOUT facts. If the FACTS lack one, say you don't have it.",
        Answer() => 'Answer the question using only the FACTS above.',
        Ask() => 'Ask which ${_facetLabel(facet!)} the pilot means, offering the OPTIONS.',
        Teach() =>
          'Explain what ${_facetLabel(facet!)} means using the FACTS, then ask again.',
        NotFound() => "Say plainly that this isn't in the corpus yet. Don't guess.",
      };

  /// Fact keys kept on a candidate line even when the question asked about
  /// something specific — enough for the model to name what it's describing.
  static const _identityKeys = {'type', 'class', 'size', 'manufacturer', 'kind', 'role'};

  static const _maxPlaces = 5;

  /// Focused on [QuestionFrame.askedAbout]: a "mass" question sends identity +
  /// mass, not the whole stat block — a small model follows a short FACTS
  /// block far better than a long one. Place lines (shops, stock, mine sites)
  /// only go in when the question asked where/price; the repository fetches
  /// them for every item/commodity regardless.
  List<String> _factLines(LoreContext ctx) {
    final asked = ctx.frame.askedAbout;
    final askedKeys = {for (final a in asked) ...a.factKeys};
    final wantPlaces =
        asked.contains(LoreAttribute.location) || asked.contains(LoreAttribute.price);
    final lines = <String>[];
    for (final c in ctx.candidates) {
      final entries = askedKeys.isEmpty
          ? c.facts.entries
          : c.facts.entries
              .where((e) => _identityKeys.contains(e.key) || askedKeys.contains(e.key));
      final rest = entries.map((e) => '${e.key} ${e.value}').join(' | ');
      lines.add('${c.ref.kind.name} ${c.ref.name}${rest.isEmpty ? '' : ' | $rest'}');
    }
    if (wantPlaces) {
      if (ctx.stockOnShips.isNotEmpty) {
        lines.add('stock on: ${_capped(ctx.stockOnShips)}');
      }
      if (ctx.listings.isNotEmpty) {
        lines.add('sold at: ${_capped([
              for (final l in ctx.listings)
                l.priceBuy != null ? '${l.shopName} (${l.priceBuy!.round()} aUEC)' : l.shopName,
            ])}');
      }
      if (ctx.mineSites.isNotEmpty) {
        lines.add('mined at: ${_capped([
              for (final m in ctx.mineSites)
                [
                  m.locationChain.isEmpty ? m.note : m.locationChain.join(', '),
                  if (m.relativeYield != null) '(~${m.relativeYield!.toStringAsFixed(0)}%)',
                ].join(' '),
            ])}');
      }
    }
    // Prose passages only help a general question (or one with nothing
    // structured); a "mass of the Panther" question doesn't need three
    // paragraphs of flavour text competing with the one fact it asked for.
    final passages =
        asked.isNotEmpty && ctx.candidates.isNotEmpty ? const <LorePassage>[] : ctx.passages;
    for (final p in passages.take(3)) {
      final tag = p.license == 'game-data' ? 'game-data' : 'wiki:${p.title}';
      final snippet = p.body.length > 200 ? '${p.body.substring(0, 200)}…' : p.body;
      lines.add('[$tag] $snippet');
    }
    return lines;
  }

  String _capped(List<String> items) => items.length > _maxPlaces
      ? '${items.take(_maxPlaces).join(', ')}, and ${items.length - _maxPlaces} more'
      : items.join(', ');
}
