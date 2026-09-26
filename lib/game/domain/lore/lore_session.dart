/// The ask/answer/teach dialogue state machine (`docs/lore-rag-plan.md` §4).
/// Deterministic — [LoreSession.decide] never guesses at truth, it only
/// decides *how* to phrase what [LoreContext] already found; the LLM (or
/// template) synthesizer downstream never picks the facts, only the words.
library;

import 'lore_entities.dart';
import 'lore_reply.dart';
import 'question_parser.dart';

sealed class LoreSessionState {
  const LoreSessionState();
}

class Idle extends LoreSessionState {
  const Idle();
}

class AwaitingSlot extends LoreSessionState {
  const AwaitingSlot({
    required this.frame,
    required this.context,
    required this.facet,
    required this.options,
    required this.askedAt,
    required this.attempts,
  });

  final QuestionFrame frame;
  final LoreContext context;
  final Facet facet;
  final List<String> options;
  final DateTime askedAt;
  final int attempts;
}

class Answered extends LoreSessionState {
  const Answered({required this.frame, required this.context, required this.at});

  final QuestionFrame frame;
  final LoreContext context;
  final DateTime at;
}

sealed class LoreDecision {
  const LoreDecision();
}

class Answer extends LoreDecision {
  const Answer(this.context);
  final LoreContext context;
}

class Ask extends LoreDecision {
  const Ask(this.facet, this.options, this.context);
  final Facet facet;
  final List<String> options;
  final LoreContext context;
}

class Teach extends LoreDecision {
  const Teach(this.facet, this.context);
  final Facet facet;
  final LoreContext context;
}

class NotFound extends LoreDecision {
  const NotFound(this.frame);
  final QuestionFrame frame;
}

sealed class SessionStep {
  const SessionStep();
}

class SlotFilled extends SessionStep {
  const SlotFilled(this.frame);
  final QuestionFrame frame;
}

class FacetUnknown extends SessionStep {
  const FacetUnknown(this.frame);
  final QuestionFrame frame;
}

class NewQuestion extends SessionStep {
  const NewQuestion(this.text);
  final String text;
}

class Cancelled extends SessionStep {
  const Cancelled();
}

class Unparsed extends SessionStep {
  const Unparsed(this.attempts);
  final int attempts;
}

/// English explainers for [Teach] — read out (or shown) when the pilot says
/// they don't know a facet rather than picking one.
const Map<Facet, String> kFacetExplainers = {
  Facet.size: 'Weapon size must match the hardpoint size. Check the '
      "ship's loadout in the mobiGlas Vehicle Loadout Manager.",
  Facet.grade: 'Grade is the component quality tier: A is best, D is the '
      'stock baseline. Higher grades usually cost more and weigh more.',
  Facet.variant: 'Some ships ship in more than one variant. Check which one '
      'you own in mobiGlas before I can be specific.',
  Facet.ship: "I need to know which ship you mean. Say its name and I'll "
      'pick it up from there.',
};

/// Most distinct values an attribute may take across a family before the
/// answer stops being a short comparison and asking "which size?" is better.
const int kMaxComparisonGroups = 6;

/// True when [frame] asks for a specific fact and that fact's values across
/// [LoreContext.candidates] collapse to a short list ("mass of a laser
/// repeater" -> six sizes, six weights) — answering all of them beats making
/// the pilot pick a size first. Place-only questions ("where do I buy a laser
/// repeater") still ask: eleven shop lists is not a short answer.
bool answersAcrossVariants(QuestionFrame frame, LoreContext ctx) {
  final factAttrs = frame.askedAbout.where((a) => a.isFact).toList();
  if (factAttrs.isEmpty || ctx.candidates.length <= 1) return false;
  for (final attr in factAttrs) {
    final values = {for (final c in ctx.candidates) attr.valueIn(c.facts)};
    if (values.length > kMaxComparisonGroups) return false;
  }
  return true;
}

/// One-line "what the pipeline understood" for the trace dialog —
/// `about: mass · entity: CF-337 Panther Repeater (item) · intent: describe`,
/// plus `· also matched: …` for every further entity hit and `· rank:
/// highest speed · scope: light fighters` for a ranking.
String understandingOf(LoreDecision decision) {
  final (frame, ctx) = switch (decision) {
    Answer(:final context) => (context.frame, context),
    Ask(:final context) => (context.frame, context),
    Teach(:final context) => (context.frame, context),
    NotFound(:final frame) => (frame, null),
  };
  final candidates = ctx?.candidates ?? const <LoreCandidate>[];
  final asked = frame.askedAbout;
  final about = asked.isEmpty
      ? 'general'
      : (asked.map((a) => a.label).toSet().toList()..sort()).join(', ');
  final top = frame.entityHits.firstOrNull;
  final entity = switch (candidates.length) {
    0 => top == null ? 'none found' : '${top.ref.name} (no record)',
    1 => '${candidates.single.ref.name} (${candidates.single.ref.kind.name})',
    // A family or group hit ("laser repeater", "Hornet") names what the
    // candidates are; a ranking's candidates are just its top few.
    _ when frame.ranking == null && top != null && top.family != null && top.ref.id == top.family =>
      '${top.ref.name} (${candidates.length} variants)',
    _ => '${candidates.length} candidates',
  };
  // Every other name the question's words matched — a stray one ("range" ->
  // the Ranger) also blanks those words out of attribute matching.
  final others = frame.entityHits.skip(1).map((h) => '${h.ref.name} ("${h.matchedText}")');
  final also = others.isEmpty ? '' : ' · also matched: ${others.join(', ')}';
  final ranking = frame.ranking;
  final rank = ranking == null ? '' : ' · rank: ${ranking.describe}';
  final scope = ctx?.rankScope == null ? '' : ' · scope: ${ctx!.rankScope}';
  return 'about: $about · entity: $entity$also · intent: ${frame.kind.name}$rank$scope';
}

class LoreSession {
  LoreSession({
    DateTime Function() now = DateTime.now,
    this.timeout = const Duration(seconds: 90),
    this.maxAsks = 2,
    this.historyLength = 6,
  }) : _now = now;

  final DateTime Function() _now;
  final Duration timeout;
  final int maxAsks;
  final int historyLength;

  LoreSessionState _state = const Idle();
  final List<LoreTurn> _history = [];

  /// How many times this session has already asked about the *current*
  /// pending question — reset whenever a fresh [decide] starts a new ask.
  int _asksForCurrentQuestion = 0;

  LoreSessionState get state => _expireIfNeeded();
  bool get isPending => _expireIfNeeded() is AwaitingSlot;
  List<LoreTurn> get history => List.unmodifiable(_history);

  LoreSessionState _expireIfNeeded() {
    final s = _state;
    if (s is AwaitingSlot && _now().difference(s.askedAt) > timeout) {
      _state = const Idle();
    }
    return _state;
  }

  /// Pure decision over [frame]/[ctx] — see the table in `docs/lore-rag-plan.md` §4.
  LoreDecision decide(QuestionFrame frame, LoreContext ctx) {
    // A ranking is its own answer — even an empty one says honestly what
    // it couldn't rank, instead of a generic "nothing on that".
    if (frame.ranking != null) return Answer(ctx);
    if (ctx.isEmpty) return NotFound(frame);
    if (ctx.candidates.length <= 1) return Answer(ctx);
    if (ctx.missingFacets.isEmpty) return Answer(ctx);
    if (answersAcrossVariants(frame, ctx)) return Answer(ctx);

    final facet = ctx.missingFacets.first;
    if (frame.unknownFacets.contains(facet)) return Teach(facet, ctx);

    if (_asksForCurrentQuestion < maxAsks) {
      final options = ctx.candidates
          .map((c) => c.facetValues[facet])
          .whereType<String>()
          .toSet()
          .toList(growable: false);
      return Ask(facet, options, ctx);
    }

    // Asks exhausted for this question — answer across every variant rather
    // than loop forever.
    return Answer(ctx);
  }

  /// Only meaningful while [isPending]. Classifies [utterance] against the
  /// pending [AwaitingSlot] and advances local ask-count bookkeeping.
  SessionStep accept(String utterance, QuestionParser parser) {
    final s = _expireIfNeeded();
    if (s is! AwaitingSlot) {
      return Unparsed(0);
    }

    if (isCancelWord(utterance)) {
      _state = const Idle();
      _asksForCurrentQuestion = 0;
      return const Cancelled();
    }

    if (hasUnknownMarker(utterance)) {
      return FacetUnknown(s.frame);
    }

    final slotValue = _matchOption(utterance, s.facet, s.options);
    if (slotValue != null) {
      final merged = <Facet, String>{...s.frame.slots, s.facet: slotValue};
      return SlotFilled(s.frame.copyWith(slots: merged));
    }

    if (isQuestionShaped(utterance)) {
      return NewQuestion(utterance);
    }

    final attempts = s.attempts + 1;
    _state = AwaitingSlot(
      frame: s.frame,
      context: s.context,
      facet: s.facet,
      options: s.options,
      askedAt: s.askedAt,
      attempts: attempts,
    );
    return Unparsed(attempts);
  }

  /// A bare answer ("three", "S3", "3") carries no "size"/"grade" keyword of
  /// its own for [QuestionParser]'s slot regex to anchor on — prefixing the
  /// facet's keyword lets the same regex resolve it without a second parser.
  String? _matchOption(String utterance, Facet facet, List<String> options) {
    final prefix = switch (facet) {
      Facet.size => 'size',
      Facet.grade => 'grade',
      Facet.variant || Facet.ship => null,
    };
    if (prefix != null) {
      final parsed = const QuestionParser().parse('$prefix $utterance').slots[facet];
      if (parsed != null && options.contains(parsed)) return parsed;
    }

    final n = utterance.toLowerCase();
    for (final o in options) {
      if (n.contains(o.toLowerCase())) return o;
    }
    return null;
  }

  /// Applies [decision] to session state and appends the turn to [history].
  void commit(LoreDecision decision, LoreReply reply) {
    final now = _now();
    switch (decision) {
      case Answer(:final context):
        _state = Answered(frame: context.frame, context: context, at: now);
        _asksForCurrentQuestion = 0;
      case Ask(:final facet, :final options, :final context):
        _asksForCurrentQuestion++;
        _state = AwaitingSlot(
          frame: context.frame,
          context: context,
          facet: facet,
          options: options,
          askedAt: now,
          attempts: 0,
        );
      case Teach():
        // Teaching doesn't itself advance the ask count — the pilot still
        // owes an answer to the same facet next turn.
        break;
      case NotFound():
        _state = const Idle();
        _asksForCurrentQuestion = 0;
    }

    final question = switch (decision) {
      Answer(:final context) => context.frame.rawText,
      Ask(:final context) => context.frame.rawText,
      Teach(:final context) => context.frame.rawText,
      NotFound(:final frame) => frame.rawText,
    };
    _history.add(LoreTurn(question: question, reply: reply, at: now));
    while (_history.length > historyLength) {
      _history.removeAt(0);
    }
  }

  void cancel() {
    _state = const Idle();
    _asksForCurrentQuestion = 0;
  }

  void reset() {
    _state = const Idle();
    _asksForCurrentQuestion = 0;
    _history.clear();
  }
}
