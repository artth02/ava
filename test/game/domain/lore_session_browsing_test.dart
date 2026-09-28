import 'package:ava/game/domain/lore/exploration.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/domain/lore/question_parser.dart';
import 'package:flutter_test/flutter_test.dart';

const _reply = LoreReply(
  answer: 'x',
  languageTag: 'en-US',
  mode: LoreReplyMode.template,
  outcome: LoreOutcome.answered,
);

/// "List some blueprints": 12 of them, narrowable to helmets or Vaughn's.
LoreContext _list({int total = 12, bool narrowable = true}) {
  const query = ListQuery(ListKind.blueprint);
  final frame = QuestionFrame(
    rawText: 'list some blueprints',
    kind: QuestionKind.describe,
    listing: const ListRequest(kind: ListKind.blueprint),
  );
  return LoreContext(
    frame: frame,
    list: ListResult(
      query: query,
      label: 'blueprints',
      entries: [for (var i = 0; i < total; i++) ListEntry(id: 'b$i', name: 'Blueprint $i')],
      sortHeading: 'Hardest hitting',
      narrowers: narrowable
          ? const {
              'helmet': FacetValue(ListFacet.type, {'Helmet (Armor)'}, 'helmet'),
              'vaughn': FacetValue(ListFacet.giver, {'Vaughn'}, 'Vaughn'),
            }
          : const {},
    ),
  );
}

const _pyro = EntityHit(
    ref: EntityRef(kind: EntityKind.location, id: 'PYRO', name: 'Pyro'), score: 1, matchedText: 'pyro');

void main() {
  test('a list is always answered, even an empty one', () {
    final session = LoreSession();
    final ctx = _list(total: 0);
    expect(session.decide(ctx.frame, ctx), isA<Answer>());
  });

  test('after a list answer the session is browsing: an optional offer', () {
    final session = LoreSession();
    final ctx = _list();
    session.commit(Answer(ctx), _reply);
    expect(session.state, isA<Browsing>());
    expect(session.isPending, isTrue);
    expect(session.hasOffer, isTrue);
    expect(session.lastSubject, isNull, reason: 'a list has no one subject');
  });

  test('a short list with nothing to narrow leaves nothing open', () {
    final session = LoreSession();
    session.commit(Answer(_list(total: 3, narrowable: false)), _reply);
    expect(session.state, isA<Answered>());
  });

  test('browsing takes "more", a narrowing phrase or a place; anything else drops it', () {
    final session = LoreSession();
    session.commit(Answer(_list()), _reply);
    expect(session.claims('more', const []), isTrue);
    expect(session.claims('show me more', const []), isTrue);
    expect(session.claims('what else', const []), isTrue);
    expect(session.claims('just the helmets', const []), isTrue);
    expect(session.claims('landing gear down', const []), isFalse);
    // Without the call word: "more" or a narrowing only.
    expect(session.claimsUnaddressed('more', const []), isTrue);
    expect(session.claimsUnaddressed('the vaughn ones', const []), isTrue);
    expect(session.claimsUnaddressed('what a day', const []), isFalse);
  });

  test('"more" is the next page of the same list', () {
    final session = LoreSession();
    session.commit(Answer(_list()), _reply);
    final step = session.accept('more', const QuestionParser());
    final paged = (step as ListPaged).context.list!;
    expect((paged.from, paged.paging), (5, true));
    expect([for (final e in paged.page) e.id], ['b5', 'b6', 'b7', 'b8', 'b9']);
    session.commit(Answer(step.context), _reply);
    expect(session.state, isA<Browsing>(), reason: 'two left');
  });

  test('a narrowing phrase answers the same list narrowed', () {
    final session = LoreSession();
    session.commit(Answer(_list()), _reply);
    final step = session.accept('just the helmets', const QuestionParser()) as ListNarrowed;
    final query = step.frame.listing!.query!;
    expect(query.kind, ListKind.blueprint);
    expect(query.filters[ListFacet.type], {'Helmet (Armor)'});
    expect(query.labels[ListFacet.type], 'helmet');
  });

  test('a place narrows a list that has one to narrow by', () {
    final session = LoreSession();
    final ctx = _list();
    final withPlace = LoreContext(
      frame: ctx.frame,
      list: ListResult(
        query: const ListQuery(ListKind.commodity),
        label: 'ores',
        entries: ctx.list!.entries,
        placeFacet: ListFacet.place,
      ),
    );
    session.commit(Answer(withPlace), _reply);
    expect(session.claims('in Pyro', const [_pyro]), isTrue);
    final step = session.accept('in Pyro', const QuestionParser(), hits: const [_pyro]) as ListNarrowed;
    expect(step.frame.listing!.query!.filters[ListFacet.place], {'PYRO'});
  });

  test('a new question, a no, or chatter ends browsing', () {
    final session = LoreSession();
    session.commit(Answer(_list()), _reply);
    expect(session.accept('where can I mine iron?', const QuestionParser()), isA<NewQuestion>());
    session.commit(Answer(_list()), _reply);
    expect(session.accept('no thanks', const QuestionParser()), isA<Declined>());
    expect(session.state, isA<Idle>());
    session.commit(Answer(_list()), _reply);
    expect(session.accept('raise the gear', const QuestionParser()), isA<NotForMe>());
  });

  test('the trace says it was a list, how big, and on what it sorted', () {
    final ctx = _list();
    expect(understandingOf(Answer(ctx)), startsWith('intent: list · set: 12 blueprints'));
  });
}
