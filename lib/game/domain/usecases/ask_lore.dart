/// Orchestrates one lore turn: parse -> resolve entities -> retrieve ->
/// decide -> synthesize -> commit (`docs/lore-rag-plan.md` §5). The only
/// place that resolves [QuestionParser]'s bare frame against the repository —
/// the parser itself has no DB access.
///
/// Every turn is timed stage by stage into [LoreReply.stages], so the trace
/// dialog shows where a slow or CPU-heavy answer spent its time.
library;

import '../../../core/trace/command_trace.dart';
import '../lore/lore_entities.dart';
import '../lore/lore_reply.dart';
import '../lore/lore_session.dart';
import '../lore/proximity.dart';
import '../lore/question_parser.dart';

/// "3 hits: Stanton, Crusader".
String describeHits(List<EntityHit> hits) => hits.isEmpty
    ? 'no names'
    : '${hits.length} ${hits.length == 1 ? 'hit' : 'hits'}: ${hits.map((h) => h.ref.name).join(', ')}';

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

  /// A fresh question — not a follow-up to a pending clarification. [hits]
  /// are [text]'s entities when the caller already resolved them (routing
  /// needs them first), and [trace] holds whatever the caller timed.
  Future<LoreReply> ask(
    String text, {
    required String languageTag,
    String? addressedCall,
    int? turnSeed,
    List<EntityHit>? hits,
    TraceRecorder? trace,
  }) async {
    final turn = _Turn(trace);
    await repository.warmUp();
    return _ask(text, _resolve(text, hits, turn), turn,
        languageTag: languageTag, addressedCall: addressedCall, turnSeed: turnSeed);
  }

  Future<LoreReply> _ask(
    String text,
    List<EntityHit> hits,
    _Turn turn, {
    required String languageTag,
    String? addressedCall,
    int? turnSeed,
  }) async {
    final trace = turn.trace;
    var frame = trace.stepSync(
      'Understand',
      () {
        final said = parser.parse(text, addressedCall: addressedCall, entityHits: hits);
        // "What's the best system then?" names nothing: it's about what the
        // conversation was about.
        final subject = said.followsUp ? session.lastSubject : null;
        return subject == null
            ? said
            : parser.parse(text,
                addressedCall: addressedCall, entityHits: hits, carriedSubject: subject);
      },
      detail: (f) => f.carried ? '${f.kind.name}, about ${f.entityHits.first.ref.name} (carried)' : f.kind.name,
    );

    // "I'm at Lorville": remembered, acknowledged, nothing to look up.
    if (frame.kind == QuestionKind.statesLocation) {
      final place = frame.near!;
      session.rememberLocation(place);
      return _run(Noted(frame, place, repository.placeOf(place.id)), turn,
          languageTag: languageTag, turnSeed: turnSeed);
    }
    // "I'm at Lorville, where can I sell iron?" says where the pilot is too.
    // A place only named in the question ("mine iron near Hurston") is where
    // that answer is relative to, not where the pilot is.
    if (frame.near case final place? when opensWithPilotPlace(text)) {
      session.rememberLocation(place);
    }
    if (frame.near == null && frame.asksAboutPlaces) {
      if (session.pilotLocation case final place?) frame = frame.copyWith(near: place);
    }

    final ctx = await repository.retrieve(frame, trace: trace);
    return _run(_decide(frame, ctx, trace), turn, languageTag: languageTag, turnSeed: turnSeed);
  }

  /// A follow-up while [LoreSession.isPending]. Returns `null` when there is
  /// nothing pending to continue (caller should fall back to [ask]).
  Future<LoreReply?> continueSession(
    String text, {
    required String languageTag,
    int? turnSeed,
    List<EntityHit>? hits,
    TraceRecorder? trace,
  }) async {
    if (!session.isPending) return null;
    final turn = _Turn(trace);
    await repository.warmUp();
    final resolved = _resolve(text, hits, turn);
    final step = turn.trace.stepSync('Understand', () => session.accept(text, parser, hits: resolved),
        detail: (s) => s.runtimeType.toString());

    switch (step) {
      case SlotFilled(:final frame):
        final ctx = await repository.retrieve(frame, trace: turn.trace);
        return _run(_decide(frame, ctx, turn.trace), turn,
            languageTag: languageTag, turnSeed: turnSeed);

      case LocationGiven(:final frame, :final location, :final context):
        session.rememberLocation(location);
        final near = frame.copyWith(near: location);
        final ctx = context.withOrigin(near, repository.placeOf(location.id));
        return _run(_decide(near, ctx, turn.trace), turn,
            languageTag: languageTag, turnSeed: turnSeed);

      case Affirmed(:final context):
        return _run(AskLocation(context), turn, languageTag: languageTag, turnSeed: turnSeed);

      case ListPaged(:final context):
        return _run(Answer(context), turn, languageTag: languageTag, turnSeed: turnSeed);

      case ListNarrowed(:final frame):
        final ctx = await repository.retrieve(frame, trace: turn.trace);
        return _run(_decide(frame, ctx, turn.trace), turn,
            languageTag: languageTag, turnSeed: turnSeed);

      case Declined():
        return _fixed('Okay.', turn, languageTag);

      case NotForMe(:final text):
        return _ask(text, resolved, turn, languageTag: languageTag, turnSeed: turnSeed);

      case FacetUnknown(:final frame):
        final state = session.state;
        final facet = state is AwaitingSlot ? state.facet : Facet.size;
        final ctx = state is AwaitingSlot
            ? state.context
            : await repository.retrieve(frame, trace: turn.trace);
        return _run(Teach(facet, ctx), turn, languageTag: languageTag, turnSeed: turnSeed);

      case NewQuestion(:final text):
        return _ask(text, resolved, turn, languageTag: languageTag, turnSeed: turnSeed);

      case Cancelled():
        return _fixed('No problem, cancelled.', turn, languageTag);

      case Unparsed(:final attempts):
        if (attempts < 2) return null; // caller re-prompts, session stays pending
        final state = session.state;
        final context = switch (state) {
          AwaitingSlot(:final context) => context,
          AwaitingLocation(:final context) => context,
          _ => null,
        };
        if (context == null) return null;
        // Two misses: answer as best it can without the missing detail.
        return _run(Answer(context), turn, languageTag: languageTag, turnSeed: turnSeed);
    }
  }

  /// [hits] when the caller resolved them already, else resolved (and timed)
  /// here — the most specific place named first either way, since the
  /// parser and the session take the first place as the one meant.
  List<EntityHit> _resolve(String text, List<EntityHit>? hits, _Turn turn) => mostSpecificPlaceFirst(
      hits ??
          turn.trace.stepSync('Resolve names', () => repository.resolveEntities(text),
              detail: describeHits),
      repository.placeOf);

  LoreDecision _decide(QuestionFrame frame, LoreContext ctx, TraceRecorder trace) =>
      trace.stepSync('Decide', () => session.decide(frame, ctx),
          detail: (d) => d.runtimeType.toString());

  LoreReply _fixed(String answer, _Turn turn, String languageTag) => LoreReply(
        answer: answer,
        languageTag: languageTag,
        mode: LoreReplyMode.template,
        outcome: LoreOutcome.cancelled,
      ).withTurnStages(turn.trace.steps, turn.elapsed);

  Future<LoreReply> _run(LoreDecision decision, _Turn turn,
      {required String languageTag, int? turnSeed}) async {
    final reply = (await synthesizer.synthesize(
      decision,
      languageTag: languageTag,
      turnSeed: turnSeed,
      history: session.history,
    ))
        .withTurnStages(turn.trace.steps, turn.elapsed);
    session.commit(decision, reply);
    return reply;
  }
}

/// One turn's recorder and wall clock. Stages the caller recorded before
/// handing the turn over (routing resolves the names first) count toward
/// [elapsed] by their recorded durations.
class _Turn {
  _Turn(TraceRecorder? trace)
      : trace = trace ?? TraceRecorder(),
        _before = Duration(
            milliseconds: (trace?.steps ?? const <TraceStep>[])
                .fold<int>(0, (sum, s) => sum + (s.durationMs ?? 0)));

  final TraceRecorder trace;
  final Duration _before;
  final Stopwatch _clock = Stopwatch()..start();

  Duration get elapsed => _before + _clock.elapsed;
}
