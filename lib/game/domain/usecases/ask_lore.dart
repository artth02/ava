/// Orchestrates one lore turn: parse -> resolve entities -> retrieve ->
/// decide -> synthesize -> commit (`docs/lore-rag-plan.md` §5). The only
/// place that resolves [QuestionParser]'s bare frame against the repository —
/// the parser itself has no DB access.
library;

import '../lore/lore_entities.dart';
import '../lore/lore_reply.dart';
import '../lore/lore_session.dart';
import '../lore/question_parser.dart';

class AskLore {
  AskLore({
    required this.repository,
    required this.session,
    required this.synthesizer,
    this.parser = const QuestionParser(),
  });

  final LoreRepository repository;
  final LoreSession session;
  final LoreAnswerSynthesizer synthesizer;
  final QuestionParser parser;

  /// A fresh question — not a follow-up to a pending clarification.
  Future<LoreReply> ask(
    String text, {
    required String languageTag,
    String? addressedCall,
    int? turnSeed,
  }) async {
    await repository.warmUp();
    final frame = parser.parse(
      text,
      addressedCall: addressedCall,
      entityHits: repository.resolveEntities(text),
    );

    final ctx = await repository.retrieve(frame);
    final decision = session.decide(frame, ctx);
    final reply = await synthesizer.synthesize(
      decision,
      languageTag: languageTag,
      turnSeed: turnSeed,
      history: session.history,
    );
    session.commit(decision, reply);
    return reply;
  }

  /// A follow-up while [LoreSession.isPending]. Returns `null` when there is
  /// nothing pending to continue (caller should fall back to [ask]).
  Future<LoreReply?> continueSession(
    String text, {
    required String languageTag,
    int? turnSeed,
  }) async {
    if (!session.isPending) return null;
    final step = session.accept(text, parser);

    switch (step) {
      case SlotFilled(:final frame):
        final ctx = await repository.retrieve(frame);
        final decision = session.decide(frame, ctx);
        final reply = await synthesizer.synthesize(
          decision,
          languageTag: languageTag,
          turnSeed: turnSeed,
          history: session.history,
        );
        session.commit(decision, reply);
        return reply;

      case FacetUnknown(:final frame):
        final state = session.state;
        final facet = state is AwaitingSlot ? state.facet : Facet.size;
        final ctx = state is AwaitingSlot ? state.context : await repository.retrieve(frame);
        final decision = Teach(facet, ctx);
        final reply = await synthesizer.synthesize(
          decision,
          languageTag: languageTag,
          turnSeed: turnSeed,
          history: session.history,
        );
        session.commit(decision, reply);
        return reply;

      case NewQuestion(:final text):
        return ask(text, languageTag: languageTag, turnSeed: turnSeed);

      case Cancelled():
        return LoreReply(
          answer: 'No problem — cancelled.',
          languageTag: languageTag,
          mode: LoreReplyMode.template,
          outcome: LoreOutcome.cancelled,
        );

      case Unparsed(:final attempts):
        if (attempts < 2) return null; // caller re-prompts, session stays pending
        final state = session.state;
        if (state is! AwaitingSlot) return null;
        final decision = Answer(state.context);
        final reply = await synthesizer.synthesize(
          decision,
          languageTag: languageTag,
          turnSeed: turnSeed,
          history: session.history,
        );
        session.commit(decision, reply);
        return reply;
    }
  }
}
