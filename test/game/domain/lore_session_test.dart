import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/domain/lore/question_parser.dart';
import 'package:flutter_test/flutter_test.dart';

QuestionFrame _frame({Map<Facet, String> slots = const {}}) => QuestionFrame(
      rawText: 'what size is the panther repeater',
      kind: QuestionKind.describe,
      slots: slots,
    );

LoreCandidate _candidate(String id, {String? size, String? grade}) => LoreCandidate(
      ref: EntityRef(kind: EntityKind.item, id: id, name: id),
      facetValues: {Facet.size: size, Facet.grade: grade},
    );

/// `LoreSession.decide` is pure — it trusts `missingFacets` as the repository
/// already computed it, rather than recomputing it from `candidates`. Every
/// fixture below uses two candidates that genuinely differ on size, so they
/// all go through this helper instead of restating `missingFacets` by hand.
LoreContext _ambiguousCtx(QuestionFrame frame) => LoreContext(
      frame: frame,
      candidates: [_candidate('a', size: '1'), _candidate('b', size: '3')],
      missingFacets: const [Facet.size],
    );

LoreReply _dummyReply() => const LoreReply(
      answer: 'x',
      languageTag: 'en-US',
      mode: LoreReplyMode.template,
      outcome: LoreOutcome.answered,
    );

void main() {
  group('decide: answering across variants', () {
    QuestionFrame asking(Set<LoreAttribute> attrs, {QuestionKind kind = QuestionKind.describe}) =>
        QuestionFrame(rawText: 'x', kind: kind, attributes: attrs);
    LoreCandidate gun(String id, String size, String mass) => LoreCandidate(
          ref: EntityRef(kind: EntityKind.item, id: id, name: id),
          facts: {'mass': mass},
          facetValues: {Facet.size: size},
        );

    test('a fact question over a small family answers instead of asking', () {
      final frame = asking({LoreAttribute.mass});
      final ctx = LoreContext(
        frame: frame,
        candidates: [gun('a', '1', '120 kg'), gun('b', '3', '200 kg')],
        missingFacets: const [Facet.size],
      );
      expect(LoreSession().decide(frame, ctx), isA<Answer>());
    });

    test('too many distinct values still asks which size', () {
      final frame = asking({LoreAttribute.mass});
      final ctx = LoreContext(
        frame: frame,
        candidates: [
          for (var i = 0; i < kMaxComparisonGroups + 1; i++) gun('g$i', '$i', '${i * 10} kg'),
        ],
        missingFacets: const [Facet.size],
      );
      expect(LoreSession().decide(frame, ctx), isA<Ask>());
    });

    test('a place-only question ("where do I buy a laser repeater") still asks '
        '— eleven shop lists is not a short answer', () {
      final frame = asking({LoreAttribute.location, LoreAttribute.price},
          kind: QuestionKind.howToGet);
      expect(LoreSession().decide(frame, _ambiguousCtx(frame)), isA<Ask>());
    });

    test('understandingOf names the attribute, the entity and the intent', () {
      final frame = asking({LoreAttribute.mass});
      final ctx = LoreContext(frame: frame, candidates: [gun('Panther', '3', '200 kg')]);
      expect(understandingOf(Answer(ctx)),
          'about: mass · entity: Panther (item) · intent: describe');
    });
  });

  group('decide', () {
    test('empty context is NotFound', () {
      final session = LoreSession();
      final ctx = LoreContext(frame: _frame());
      expect(session.decide(_frame(), ctx), isA<NotFound>());
    });

    test('a single candidate is answered directly', () {
      final session = LoreSession();
      final ctx = LoreContext(frame: _frame(), candidates: [_candidate('s3')]);
      expect(session.decide(_frame(), ctx), isA<Answer>());
    });

    test('multiple candidates with no missing facets are answered', () {
      final session = LoreSession();
      final ctx = LoreContext(
        frame: _frame(),
        candidates: [_candidate('a', size: '3'), _candidate('b', size: '3')],
      );
      expect(session.decide(_frame(), ctx), isA<Answer>());
    });

    test('missing facet already marked unknown teaches instead of asking', () {
      final session = LoreSession();
      final frame = QuestionFrame(
        rawText: "i don't know the size",
        kind: QuestionKind.describe,
        unknownFacets: const {Facet.size},
      );
      final d = session.decide(frame, _ambiguousCtx(frame));
      expect(d, isA<Teach>());
      expect((d as Teach).facet, Facet.size);
    });

    test('a differing facet not yet asked about triggers Ask', () {
      final session = LoreSession();
      final d = session.decide(_frame(), _ambiguousCtx(_frame()));
      expect(d, isA<Ask>());
      expect((d as Ask).facet, Facet.size);
      expect(d.options, unorderedEquals(['1', '3']));
    });

    test('exhausting asks falls back to answering across variants', () {
      final session = LoreSession(maxAsks: 1);
      final ctx = _ambiguousCtx(_frame());

      // First decide asks and commit() records the ask.
      final first = session.decide(_frame(), ctx);
      expect(first, isA<Ask>());
      session.commit(first, _dummyReply());

      // Second decide for the same still-ambiguous context has exhausted its
      // one allowed ask and must answer instead.
      final second = session.decide(_frame(), ctx);
      expect(second, isA<Answer>());
    });

    test('a slot already filled is not asked again', () {
      final session = LoreSession();
      final frame = _frame(slots: {Facet.size: '3'});
      final ctx = LoreContext(
        frame: frame,
        candidates: [_candidate('a', size: '3'), _candidate('b', size: '3')],
      );
      expect(session.decide(frame, ctx), isA<Answer>());
    });
  });

  group('accept', () {
    test('cancel word ends the session', () {
      final session = LoreSession();
      final ask = session.decide(_frame(), _ambiguousCtx(_frame())) as Ask;
      session.commit(ask, _dummyReply());
      expect(session.isPending, isTrue);

      final step = session.accept('never mind', const QuestionParser());
      expect(step, isA<Cancelled>());
      expect(session.isPending, isFalse);
    });

    test('an unknown marker maps to FacetUnknown', () {
      final session = LoreSession();
      session.commit(
          session.decide(_frame(), _ambiguousCtx(_frame())) as Ask, _dummyReply());

      final step = session.accept("i don't know", const QuestionParser());
      expect(step, isA<FacetUnknown>());
    });

    test('a matching option fills the slot', () {
      final session = LoreSession();
      session.commit(
          session.decide(_frame(), _ambiguousCtx(_frame())) as Ask, _dummyReply());

      final step = session.accept('three', const QuestionParser());
      expect(step, isA<SlotFilled>());
      expect((step as SlotFilled).frame.slots[Facet.size], '3');
    });

    test('a fresh question mid-session is NewQuestion', () {
      final session = LoreSession();
      session.commit(
          session.decide(_frame(), _ambiguousCtx(_frame())) as Ask, _dummyReply());

      final step = session.accept('where do i buy quantainium', const QuestionParser());
      expect(step, isA<NewQuestion>());
    });

    test('unparsable input increments attempts', () {
      final session = LoreSession();
      session.commit(
          session.decide(_frame(), _ambiguousCtx(_frame())) as Ask, _dummyReply());

      final step = session.accept('mumble mumble', const QuestionParser());
      expect(step, isA<Unparsed>());
      expect((step as Unparsed).attempts, 1);
    });

    test('a session past its timeout expires to Idle', () {
      var now = DateTime(2026, 1, 1, 12, 0, 0);
      final session = LoreSession(now: () => now, timeout: const Duration(seconds: 90));
      session.commit(
          session.decide(_frame(), _ambiguousCtx(_frame())) as Ask, _dummyReply());
      expect(session.isPending, isTrue);

      now = now.add(const Duration(seconds: 91));
      expect(session.isPending, isFalse);
      expect(session.state, isA<Idle>());
    });
  });

  test('a follow-up answer is appended to history', () {
    final session = LoreSession();
    final ctx = LoreContext(frame: _frame(), candidates: [_candidate('a')]);
    session.commit(session.decide(_frame(), ctx), _dummyReply());
    expect(session.history, hasLength(1));
    expect(session.history.single.question, _frame().rawText);
  });
}
