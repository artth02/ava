import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/exploration.dart';
import 'package:flutter_test/flutter_test.dart';

ListResult _result({
  int total = 12,
  String label = 'FPS weapon blueprints',
  String? heading,
  ListFacet? breakdownFacet,
  List<({String label, int count})> breakdown = const [],
  List<ListFacet> next = const [],
  int? starts,
  List<String> unmatched = const [],
  ({String label, int total})? broader,
}) =>
    ListResult(
      query: const ListQuery(ListKind.blueprint),
      label: label,
      entries: [
        for (var i = 0; i < total; i++)
          ListEntry(id: '$i', name: 'Rifle $i', keyText: heading == null ? null : '${100 - i} DPS'),
      ],
      sortHeading: heading,
      breakdownFacet: breakdownFacet,
      breakdown: breakdown,
      nextFacets: next,
      startCount: starts,
      unmatched: unmatched,
      broader: broader,
    );

void main() {
  test('a big mixed list: how it breaks down, and what to narrow by', () {
    final r = listReply(_result(
      total: 1606,
      label: 'blueprints',
      breakdownFacet: ListFacet.type,
      breakdown: const [(label: 'helmet', count: 219), (label: 'torso armor', count: 216)],
      next: const [ListFacet.giver],
      starts: 8,
    ));
    expect(r.text, 'There are 1,606 blueprints: 219 helmets, 216 torso armor and 1,171 others.');
    expect(r.followUp, 'Want a type, a mission giver or the 8 you start with?');
  });

  test('breakdowns by giver, maker and role read as such', () {
    String rows(ListFacet f, String label) => listReply(_result(
          total: 20,
          breakdownFacet: f,
          breakdown: [(label: label, count: 12), (label: label, count: 1)],
        )).text;
    expect(rows(ListFacet.giver, 'Vaughn'), contains('12 from Vaughn'));
    expect(rows(ListFacet.maker, 'Drake'), contains('12 by Drake'));
    expect(rows(ListFacet.role, 'light fighter'), contains('12 light fighters, 1 light fighter'));
    expect(rows(ListFacet.role, 'medium freight'), contains('12 medium freight ships'));
  });

  test('a list with one key stat: the strongest, with the stat, and "more"', () {
    final r = listReply(_result(heading: 'Hardest hitting', next: const [ListFacet.maker]));
    expect(r.text,
        '12 FPS weapon blueprints. Hardest hitting: Rifle 0 (100 DPS), Rifle 1 (99 DPS), '
        'Rifle 2 (98 DPS), Rifle 3 (97 DPS), Rifle 4 (96 DPS) and 7 more.');
    expect(r.followUp, 'Say "more" for the next 5, or narrow it by a maker.');
  });

  test('five or fewer: all of them; one: that one', () {
    expect(listReply(_result(total: 3)).text, '3 FPS weapon blueprints: Rifle 0, Rifle 1 and Rifle 2.');
    expect(listReply(_result(total: 3)).followUp, isNull);
    expect(listReply(_result(total: 1, label: 'blueprints from Vaughn missions')).text,
        'Blueprints from Vaughn missions: only Rifle 0.');
  });

  test('pages: where they are in the list, and the end of it', () {
    final all = _result(heading: 'Hardest hitting');
    final second = listReply(all.atPage(5));
    expect(second.text, startsWith('6-10 of 12: Rifle 5 (95 DPS)'));
    expect(second.followUp, 'Say "more" for the next 2.');
    final third = listReply(all.atPage(10));
    expect(third.followUp, "That's all of them.");
    expect(listReply(all.atPage(12)).text, "That's all 12 FPS weapon blueprints.");
  });

  test('nothing found: says so, and what the wider list has', () {
    final r = listReply(_result(
        total: 0,
        label: 'size 5 Drake laser repeaters',
        broader: (label: 'size 5 laser repeaters', total: 4)));
    expect(r.text, "I don't have any size 5 Drake laser repeaters. There are 4 size 5 laser repeaters.");
    expect(r.hedged, isTrue);
  });

  test('a word it doesn\'t know is said, not silently dropped', () {
    expect(listReply(_result(total: 3, label: 'ships', unmatched: const ['zorblax'])).text,
        startsWith('I don\'t know "zorblax". 3 ships:'));
  });

  test('nothing named at all: it asks what to list', () {
    final r = listReply(const ListResult(
        query: ListQuery(ListKind.item), label: '', entries: [], namesNothing: true));
    expect(r.text, startsWith('What should I list?'));
  });
}
