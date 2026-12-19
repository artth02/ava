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
  test('a ranking retrieval gave up on, with nothing found, is not found', () {
    const frame = QuestionFrame(
      rawText: "what's the fastest way to earn credits",
      kind: QuestionKind.describe,
      ranking: Ranking(LoreAttribute.speed, RankOrder.highest,
          word: 'fastest', scopeWords: 'way earn credits'),
    );
    final ctx = LoreContext(frame: frame.copyWith(dropRanking: true));
    expect(LoreSession().decide(frame, ctx), isA<NotFound>());
  });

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

    test('understandingOf names a group by what it is, not "16 candidates"', () {
      const hornet = EntityHit(
          ref: EntityRef(kind: EntityKind.ship, id: 'group:ship:hornet', name: 'Hornet'),
          family: 'group:ship:hornet',
          score: 0.7,
          matchedText: 'hornet');
      final frame = QuestionFrame(
          rawText: "what's the hornet's radar signature",
          kind: QuestionKind.describe,
          entityHits: const [hornet],
          attributes: const {LoreAttribute.radarSignature});
      final ctx = LoreContext(
          frame: frame, candidates: [gun('F7A Hornet Mk I', '0', '-'), gun('F7C Hornet Mk II', '0', '-')]);
      expect(understandingOf(Answer(ctx)),
          'about: radar signature · entity: Hornet (2 variants) · intent: describe');
    });

    test('understandingOf lists every further entity hit and the words it took — '
        'a stray "range" -> Ranger match was invisible in the trace', () {
      EntityHit hit(String name, String words) => EntityHit(
          ref: EntityRef(kind: EntityKind.item, id: name, name: name),
          score: 1,
          matchedText: words);
      final frame = QuestionFrame(
        rawText: "what's the range of the panther repeater",
        kind: QuestionKind.describe,
        entityHits: [hit('Panther', 'panther repeater'), hit('Ranger', 'range')],
      );
      final ctx = LoreContext(frame: frame, candidates: [gun('Panther', '3', '200 kg')]);
      expect(understandingOf(Answer(ctx)),
          'about: general · entity: Panther (item) · also matched: Ranger ("range") · '
          'intent: describe');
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

  group('rankings', () {
    const ranking = Ranking(LoreAttribute.mass, RankOrder.highest, word: 'heaviest', implied: true);
    final frame = QuestionFrame(rawText: 'x', kind: QuestionKind.describe, ranking: ranking);

    test('a ranking is answered, never turned into "which size?"', () {
      final ctx = LoreContext(
        frame: frame,
        candidates: [_candidate('a', size: '1'), _candidate('b', size: '3')],
        missingFacets: const [Facet.size],
        rankScope: 'laser repeaters',
      );
      expect(LoreSession().decide(frame, ctx), isA<Answer>());
    });

    test('an empty ranking is still answered (the template says what it lacks)', () {
      expect(LoreSession().decide(frame, LoreContext(frame: frame)), isA<Answer>());
    });

    test('the trace line names the ranking and its scope', () {
      final line = understandingOf(
          Answer(LoreContext(frame: frame, candidates: [_candidate('a')], rankScope: 'ships')));
      expect(line, endsWith('· rank: highest mass · scope: ships'));
    });
  });

  group('where are you: offers and asks', () {
    const iron = LoreCandidate(ref: EntityRef(kind: EntityKind.commodity, id: 'Iron', name: 'Iron'));
    const lorville = EntityRef(kind: EntityKind.location, id: 'starmap_lorville', name: 'Lorville');
    const lorvilleHit = EntityHit(ref: lorville, score: 1, matchedText: 'lorville');
    const gladiusHit = EntityHit(
        ref: EntityRef(kind: EntityKind.ship, id: 'AEGS_Gladius', name: 'Gladius'),
        score: 1,
        matchedText: 'gladius');
    List<MineSite> sites(int n) => [
          for (var i = 0; i < n; i++)
            MineSite(path: PlacePath.named(['Site $i', 'Pyro']), note: '', method: SiteMethod.ship),
        ];
    LoreContext where(int sitesCount, {EntityRef? near, bool nearest = false}) {
      final frame = QuestionFrame(
        rawText: 'where is iron',
        kind: QuestionKind.whereToMine,
        near: near,
        wantsNearest: nearest,
      );
      return LoreContext(frame: frame, candidates: const [iron], mineSites: sites(sitesCount));
    }

    test('more sites than an answer names: answer, then offer the closest', () {
      final ctx = where(kMaxPlacesNamed + 1);
      final d = LoreSession().decide(ctx.frame, ctx);
      expect(d, isA<Answer>().having((a) => a.offer, 'offer', OfferActivity.mine));
    });

    test('no offer when every site is named or a place is already known', () {
      final few = where(kMaxPlacesNamed);
      expect((LoreSession().decide(few.frame, few) as Answer).offer, isNull);
      final near = where(kMaxPlacesNamed + 1, near: lorville);
      expect((LoreSession().decide(near.frame, near) as Answer).offer, isNull);
    });

    test('harvest-only sites offer to collect, not mine', () {
      final frame = const QuestionFrame(rawText: 'x', kind: QuestionKind.whereToMine);
      final ctx = LoreContext(frame: frame, candidates: const [iron], mineSites: [
        for (var i = 0; i < kMaxPlacesNamed + 1; i++)
          MineSite(path: PlacePath.named(['Site $i', 'Pyro']), note: '', method: SiteMethod.harvest),
      ]);
      expect(offerFor(frame, ctx), OfferActivity.collect);
    });

    test('"closest" with no known place asks where the pilot is', () {
      final ctx = where(2, nearest: true);
      expect(LoreSession().decide(ctx.frame, ctx), isA<AskLocation>());
    });

    test('an offer claims a place or a yes/no, and nothing else', () {
      final session = LoreSession();
      final ctx = where(kMaxPlacesNamed + 1);
      session.commit(session.decide(ctx.frame, ctx), _dummyReply());
      expect(session.hasOffer, isTrue);
      expect(session.claims("I'm at Lorville", const [lorvilleHit]), isTrue);
      expect(session.claims('no thanks', const []), isTrue);
      expect(session.claims('yes', const []), isTrue);
      expect(session.claims('landing gear down', const []), isFalse);
      expect(session.claims("what's the Gladius's speed", const [gladiusHit]), isFalse);
    });

    test('a required ask claims everything, like a slot ask', () {
      final session = LoreSession();
      final ctx = where(2, nearest: true);
      session.commit(session.decide(ctx.frame, ctx), _dummyReply());
      expect(session.isPending, isTrue);
      expect(session.hasOffer, isFalse);
      expect(session.claims('landing gear down', const []), isTrue);
    });

    test('with no call word, an offer or a required ask only takes a place', () {
      for (final nearest in [false, true]) {
        final session = LoreSession();
        final ctx = where(nearest ? 2 : kMaxPlacesNamed + 1, nearest: nearest);
        session.commit(session.decide(ctx.frame, ctx), _dummyReply());
        expect(session.isPending, isTrue);
        expect(session.claimsUnaddressed("I'm at Lorville", const [lorvilleHit]), isTrue);
        for (final chatter in ['yes', 'no thanks', 'cancel', 'landing gear down']) {
          expect(session.claimsUnaddressed(chatter, const []), isFalse, reason: chatter);
        }
      }
    });

    test('with no call word, a slot ask only takes one of its options', () {
      final session = LoreSession();
      final frame = _frame();
      session.commit(session.decide(frame, _ambiguousCtx(frame)), _dummyReply());
      expect(session.state, isA<AwaitingSlot>());
      expect(session.claimsUnaddressed('size three', const []), isTrue);
      expect(session.claimsUnaddressed('three', const []), isTrue);
      expect(session.claimsUnaddressed("ok let's go", const []), isFalse);
      expect(session.claimsUnaddressed('cancel', const []), isFalse);
      expect(LoreSession().claimsUnaddressed('size three', const []), isFalse); // idle
    });

    test('talkedWithin: a turn just now counts, an old one does not', () {
      var now = DateTime(2026, 9, 26, 12);
      final session = LoreSession(now: () => now);
      expect(session.talkedWithin(kUnaddressedWindow), isFalse); // nothing said yet
      final ctx = where(kMaxPlacesNamed);
      session.commit(session.decide(ctx.frame, ctx), _dummyReply());
      now = now.add(kUnaddressedWindow);
      expect(session.talkedWithin(kUnaddressedWindow), isTrue);
      now = now.add(const Duration(seconds: 1));
      expect(session.talkedWithin(kUnaddressedWindow), isFalse);
    });

    test('accept: a place answers, no declines, yes re-asks, noise drops an offer', () {
      const parser = QuestionParser();
      LoreSession offered() {
        final s = LoreSession();
        final ctx = where(kMaxPlacesNamed + 1);
        s.commit(s.decide(ctx.frame, ctx), _dummyReply());
        return s;
      }

      final given = offered().accept("I'm at Lorville", parser, hits: const [lorvilleHit]);
      expect(given, isA<LocationGiven>().having((g) => g.location, 'location', lorville));

      final declined = offered();
      expect(declined.accept('nope', parser), isA<Declined>());
      expect(declined.isPending, isFalse);

      expect(offered().accept('yes please', parser), isA<Affirmed>());

      final dropped = offered();
      expect(dropped.accept('landing gear down', parser), isA<NotForMe>());
      expect(dropped.isPending, isFalse);
    });

    test('the pilot location is kept until replaced, and only a location', () {
      final session = LoreSession()..rememberLocation(lorville);
      expect(session.pilotLocation, lorville);
      session.cancel();
      expect(session.pilotLocation, lorville);
      expect(() => session.rememberLocation(gladiusHit.ref), throwsArgumentError);
      session.reset();
      expect(session.pilotLocation, isNull);
    });

    test('understandingOf names the reference place and the follow-up', () {
      final ctx = where(kMaxPlacesNamed + 1);
      expect(understandingOf(Answer(ctx, offer: OfferActivity.mine)), endsWith('· follow-up: closest spots'));
      final near = where(2, near: lorville);
      expect(understandingOf(Answer(near)), contains('· near: Lorville'));
    });
  });

  group('lastSubject: what the conversation is about', () {
    const aluminum = EntityHit(
        ref: EntityRef(kind: EntityKind.commodity, id: 'Aluminum', name: 'Aluminum'),
        score: 1,
        matchedText: 'aluminium');
    const pyro4 = EntityRef(kind: EntityKind.location, id: 'strata_py4', name: 'Pyro IV');
    LoreContext about(List<EntityHit> hits, {Ranking? ranking, List<LoreCandidate> candidates = const []}) =>
        LoreContext(
          frame: QuestionFrame(
              rawText: 'x', kind: QuestionKind.describe, entityHits: hits, ranking: ranking),
          candidates: candidates,
        );

    test('an answer sets it: the subject named, never the place', () {
      final session = LoreSession();
      const place = EntityHit(ref: pyro4, score: 1, matchedText: 'pyro iv');
      session.commit(Answer(about(const [place, aluminum])), _dummyReply());
      expect(session.lastSubject?.ref, aluminum.ref);
    });

    test('a ranking with no named subject: its top entry', () {
      final session = LoreSession();
      session.commit(
          Answer(about(const [],
              ranking: const Ranking(LoreAttribute.speed, RankOrder.highest, word: 'fastest'),
              candidates: [_candidate('arrow'), _candidate('gladius')])),
          _dummyReply());
      expect(session.lastSubject?.ref.id, 'arrow');
    });

    test('noting a place keeps it; it expires after kSubjectMemory; reset clears it', () {
      var now = DateTime(2026, 1, 1, 12);
      final session = LoreSession(now: () => now);
      session.commit(Answer(about(const [aluminum])), _dummyReply());
      session.commit(
          const Noted(QuestionFrame(rawText: "I'm at Pyro IV", kind: QuestionKind.statesLocation), pyro4,
              PlacePath.none),
          _dummyReply());
      expect(session.lastSubject?.ref, aluminum.ref);

      now = now.add(kSubjectMemory + const Duration(seconds: 1));
      expect(session.lastSubject, isNull, reason: 'much later, "then?" is not about aluminum');

      session.commit(Answer(about(const [aluminum])), _dummyReply());
      session.reset();
      expect(session.lastSubject, isNull);
    });

    test('the trace says when the subject was carried', () {
      final carried = LoreContext(
        frame: const QuestionFrame(
            rawText: "What's the best system then?",
            kind: QuestionKind.describe,
            entityHits: [aluminum],
            carried: true),
        candidates: [
          const LoreCandidate(ref: EntityRef(kind: EntityKind.commodity, id: 'Aluminum', name: 'Aluminum')),
        ],
      );
      expect(understandingOf(Answer(carried)), contains('· carried: Aluminum (from earlier)'));
    });
  });

  group('conversation memory: what was named, what was asked', () {
    LoreCandidate ship(String name) => LoreCandidate(ref: EntityRef(kind: EntityKind.ship, id: name, name: name));
    const speed = Ranking(LoreAttribute.speed, RankOrder.highest, word: 'fastest');

    test("a ranking's entries are what \"the second one\" points at, in order", () {
      final session = LoreSession();
      session.commit(
          Answer(LoreContext(
              frame: const QuestionFrame(rawText: 'fastest light fighter', kind: QuestionKind.describe, ranking: speed),
              candidates: [ship('Arrow'), ship('Gladius'), ship('Aurora MR')])),
          _dummyReply());
      expect(session.mentionedAt(1)?.ref.name, 'Gladius');
      expect(session.mentionedAt(-1)?.ref.name, 'Aurora MR');
      expect(session.mentionedAt(3), isNull);
      expect(session.lastQuestion?.ranking, isNotNull);
    });

    test('a comparison names its sides; an answer about one thing keeps them', () {
      final session = LoreSession();
      session.commit(
          Answer(LoreContext(
              frame: const QuestionFrame(
                  rawText: 'gladius or arrow', kind: QuestionKind.describe, comparison: Comparison()),
              candidates: [ship('Gladius'), ship('Arrow')])),
          _dummyReply());
      session.commit(
          Answer(LoreContext(
              frame: const QuestionFrame(rawText: 'tell me about the arrow', kind: QuestionKind.describe),
              candidates: [ship('Arrow')])),
          _dummyReply());
      expect(session.mentioned.map((h) => h.ref.name), ['Gladius', 'Arrow']);
      expect(session.lastQuestion?.rawText, 'tell me about the arrow');
    });

    test('it all expires after kSubjectMemory', () {
      var now = DateTime(2026, 1, 1, 12);
      final session = LoreSession(now: () => now);
      session.commit(
          Answer(LoreContext(
              frame: const QuestionFrame(rawText: 'x', kind: QuestionKind.describe, ranking: speed),
              candidates: [ship('Arrow'), ship('Gladius')])),
          _dummyReply());
      now = now.add(kSubjectMemory + const Duration(seconds: 1));
      expect(session.mentioned, isEmpty);
      expect(session.lastQuestion, isNull);
    });

    test('"that\'s all" ends the conversation until the next lore turn', () {
      var now = DateTime(2026, 1, 1, 12);
      final session = LoreSession(now: () => now);
      final answer = Answer(LoreContext(
          frame: const QuestionFrame(rawText: 'x', kind: QuestionKind.describe), candidates: [ship('Arrow')]));
      session.commit(answer, _dummyReply());
      expect(session.talkedWithin(kUnaddressedWindow), isTrue);
      session.endConversation();
      expect(session.talkedWithin(kUnaddressedWindow), isFalse);
      now = now.add(const Duration(seconds: 5));
      session.commit(answer, _dummyReply());
      expect(session.talkedWithin(kUnaddressedWindow), isTrue);
    });

    test('the trace names both sides of a comparison', () {
      final understood = understandingOf(Answer(LoreContext(
          frame: const QuestionFrame(
              rawText: 'x',
              kind: QuestionKind.describe,
              comparison: Comparison(attribute: LoreAttribute.speed, word: 'faster')),
          candidates: [ship('Gladius'), ship('Arrow')])));
      expect(understood, contains('entity: Gladius vs Arrow'));
      expect(understood, contains('compare: speed, faster'));
    });
  });
}
