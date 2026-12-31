/// Orchestrates one lore turn: parse -> resolve entities -> retrieve ->
/// decide -> synthesize -> commit (`docs/lore-rag-plan.md` §5). The only
/// place that resolves [QuestionParser]'s bare frame against the repository —
/// the parser itself has no DB access.
///
/// Every turn is timed stage by stage into [LoreReply.stages], so the trace
/// dialog shows where a slow or CPU-heavy answer spent its time.
library;

import '../../../core/text/normalize.dart';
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
    return (await _ask(text, _resolve(text, hits, turn), turn,
        languageTag: languageTag, addressedCall: addressedCall, turnSeed: turnSeed))!;
  }

  /// [ask], for speech that may not be meant for A.V.A (no call word, in a
  /// conversation): null, and nothing remembered, when there's nothing to
  /// say about it, instead of "I don't have anything on that".
  Future<LoreReply?> askIfAnswerable(
    String text, {
    required String languageTag,
    int? turnSeed,
    List<EntityHit>? hits,
    TraceRecorder? trace,
  }) async {
    final turn = _Turn(trace);
    await repository.warmUp();
    return _ask(text, _resolve(text, hits, turn), turn,
        languageTag: languageTag, turnSeed: turnSeed, quiet: true);
  }

  Future<LoreReply?> _ask(
    String text,
    List<EntityHit> hits,
    _Turn turn, {
    required String languageTag,
    String? addressedCall,
    int? turnSeed,
    bool quiet = false,
  }) async {
    final trace = turn.trace;
    var frame = trace.stepSync(
      'Understand',
      () => _inConversation(
          text, parser.parse(text, addressedCall: addressedCall, entityHits: hits), hits, addressedCall),
      detail: (f) => [
        f.kind.name,
        if (f.carried) 'about ${f.entityHits.first.ref.name} (carried)',
        if (f.carriedQuestion) 'question carried',
        if (f.comparison != null) 'comparing ${f.entityHits.map((h) => h.ref.name).join(' and ')}',
      ].join(', '),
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
    final decision = _decide(frame, ctx, trace);
    if (quiet && decision is NotFound) return null;
    return _run(decision, turn, languageTag: languageTag, turnSeed: turnSeed);
  }

  /// [said] read against the conversation so far: what it points back at
  /// replaces what it leaves out. First match wins:
  ///  - "the second one", "the last one": that entry of what the last answer
  ///    named ([LoreSession.mentioned]);
  ///  - "which one is slower?", "which has more shields?": a comparison of
  ///    what the last answer named;
  ///  - "and the Arrow?", "no, I meant the Aurora MR", "what about in Nyx?"
  ///    ([QuestionFrame.elliptical]): the last question, about what it names;
  ///  - "what's its mass?", "the best system then?" ([QuestionFrame.followsUp]):
  ///    about the last subject.
  QuestionFrame _inConversation(
      String text, QuestionFrame said, List<EntityHit> hits, String? addressedCall) {
    if (addressedCall != null) return said;
    final namesSubject = hits.any((h) => h.ref.kind != EntityKind.location);
    if (!namesSubject) {
      if (ordinalReference(text) case final ordinal?) {
        if (session.mentionedAt(ordinal) case final entry?) {
          return parser.parse(text, entityHits: hits, carriedSubject: entry);
        }
      }
      final named = session.mentioned;
      if (named.length >= 2 && _pointsAtThem.hasMatch(normalizeName(text)) && comparisonCue(normalizeName(text))) {
        final compared = parser.parse(text, entityHits: [...named.take(kMaxRanked), ...hits]);
        if (compared.comparison != null) return compared;
      }
    }
    if (said.elliptical && said.kind != QuestionKind.statesLocation) {
      if (session.lastQuestion case final last?) {
        if (_reasked(text, said, last) case final again?) return again;
      }
    }
    // "What do we have there?", "what does this planet have?": the place just
    // answered about, whatever the subject was (iron near Hurston is still
    // about iron for "what's its yield?").
    if (said.followsUp && !hits.any((h) => h.ref.kind == EntityKind.location) &&
        pointsAtPlace(normalizeName(text))) {
      if (session.lastPlace case final place?) {
        return parser.parse(text, entityHits: hits, carriedSubject: place);
      }
    }
    final subject = said.followsUp ? session.lastSubject : null;
    return subject == null ? said : parser.parse(text, entityHits: hits, carriedSubject: subject);
  }

  /// "Which one", "them", "both": a follow-up about the things just named.
  static final _pointsAtThem = RegExp(r'\b(?:which|one|ones|them|they|both|those|these|either)\b');

  /// [last] asked again: about what [said] names, or relative to the place
  /// it names. Null when that doesn't fit [last] (a place, but [last] wasn't
  /// about places).
  QuestionFrame? _reasked(String text, QuestionFrame said, QuestionFrame last) {
    final subjects = said.entityHits.where((h) => h.ref.kind != EntityKind.location).toList();
    final place = said.near ??
        (subjects.isEmpty ? said.entityHits.where((h) => h.ref.kind == EntityKind.location).firstOrNull?.ref : null);
    if (subjects.isEmpty) {
      // "What about in Nyx?": the same answer, relative to Nyx.
      if (place == null || !last.asksAboutPlaces || last.entityHits.isEmpty) return null;
      return QuestionFrame(
        rawText: text,
        kind: last.kind,
        entityHits: last.entityHits,
        attributes: last.attributes,
        ranking: last.ranking,
        priceSide: last.priceSide,
        near: place,
        carriedQuestion: true,
      );
    }
    // A place ranking ranks the new thing's places too ("best place to mine
    // iron", "and aluminum?"); a measure ranking or a comparison asked about
    // one thing is that thing's value.
    final ranking = last.ranking;
    final placeRanking = ranking != null && ranking.byPlace;
    return QuestionFrame(
      rawText: text,
      kind: last.kind,
      entityHits: subjects,
      attributes: last.attributes,
      ranking: placeRanking ? ranking : null,
      priceSide: last.priceSide,
      near: place ?? (last.asksAboutPlaces ? last.near : null),
      wantsNearest: last.wantsNearest,
      carriedQuestion: true,
    );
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
        return _fixed(_kDeclined[_fixedCount++ % _kDeclined.length], turn, languageTag);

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
        return _fixed(_kCancelled[_fixedCount++ % _kCancelled.length], turn, languageTag);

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

  /// "No" to an offer, and a cancelled ask: said a little differently each
  /// time ("Okay." stays in every decline, tests and pilots key on it).
  static const _kDeclined = ['Okay.', 'Okay, never mind.', 'Okay, maybe later.'];
  static const _kCancelled = ['No problem, cancelled.', 'Cancelled.', 'Okay, dropped it.'];
  int _fixedCount = 0;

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
