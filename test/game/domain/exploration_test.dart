import 'package:ava/game/domain/lore/exploration.dart';
import 'package:flutter_test/flutter_test.dart';

Explorable _gun(String id, String name, {required int size, String maker = 'KLWE', double? dps, String? grade}) =>
    Explorable(
      kind: ListKind.item,
      id: id,
      name: name,
      grade: grade,
      facets: {
        ListFacet.type: {'WeaponGun'},
        ListFacet.size: {'$size'},
        ListFacet.maker: {maker},
      },
      sort: {'dps': ?dps},
    );

final _index = ExplorationIndex(
  byKind: {
    ListKind.item: [
      _gun('p3', 'CF-337 Panther Repeater', size: 3, dps: 545.6),
      _gun('b2', 'CF-227 Badger Repeater', size: 2, dps: 328.1),
      _gun('a3', 'Attrition-3 Repeater', size: 3, maker: 'HRST', dps: 501.7),
      _gun('x3', 'Unrated Gun', size: 3, maker: 'HRST', grade: 'A'),
      const Explorable(
        kind: ListKind.item,
        id: 's1',
        name: 'AllStop',
        facets: {
          ListFacet.type: {'Shield'},
          ListFacet.size: {'1'},
          ListFacet.maker: {'GODI'},
        },
      ),
    ],
  },
  labels: {
    (ListFacet.maker, 'KLWE'): 'Klaus & Werner',
    (ListFacet.maker, 'HRST'): 'Hurston Dynamics',
    (ListFacet.type, 'WeaponGun'): 'ship weapon',
  },
  terms: const [
    ListTerm(ListKind.item, 'klaus werner', FacetValue(ListFacet.maker, {'KLWE'}, 'Klaus & Werner')),
    ListTerm(ListKind.item, 'hurston dynamic', FacetValue(ListFacet.maker, {'HRST'}, 'Hurston Dynamics')),
    ListTerm(ListKind.item, 'hurston', FacetValue(ListFacet.maker, {'HRST'}, 'Hurston Dynamics')),
    ListTerm(ListKind.item, 'weapon', FacetValue(ListFacet.type, {'WeaponGun'}, 'weapons')),
    ListTerm(ListKind.item, 'shield', FacetValue(ListFacet.type, {'Shield'}, 'shields')),
  ],
);

void main() {
  group('words', () {
    test('plurals become singular, words that only end in s stay', () {
      expect(singularWords('blueprints ores gases batteries glasses'), 'blueprint ore gas battery glass');
      expect(singularWords('what does it have'), 'what does it have');
      expect(singularWords('remains of animals'), 'remains of animal');
    });

    test('the kind a list question names: its first kind noun, else a category or role', () {
      expect(firstListNoun('helmet blueprints')?.kind, ListKind.blueprint);
      expect(firstListNoun('which missions give blueprints')?.kind, ListKind.mission);
      expect(firstListNoun('ship weapons')?.kind, ListKind.item, reason: 'a kind noun inside a category');
      expect(firstListNoun('light fighters')?.kind, ListKind.ship);
      expect(firstListNoun('what moons does hurston have')?.kind, ListKind.location);
      expect(firstListNoun('ores in pyro')?.kind, ListKind.commodity);
      expect(firstListNoun('the weather today'), isNull);
    });

    test('a named place filters each kind on its own facet', () {
      expect(placeFacetFor(ListKind.commodity, null), ListFacet.place);
      expect(placeFacetFor(ListKind.commodity, ListVerb.sell), ListFacet.boughtAt);
      expect(placeFacetFor(ListKind.item, ListVerb.buy), ListFacet.soldAt);
      expect(placeFacetFor(ListKind.location, null), ListFacet.place);
      expect(placeFacetFor(ListKind.blueprint, null), isNull);
    });
  });

  group('the index', () {
    test('filters keep what has one of each facet\'s values; strongest first on the key, '
        'then grade, then name', () {
      final ids = [
        for (final e in _index.run(const ListQuery(ListKind.item,
            filters: {ListFacet.size: {'3'}}, sortKey: 'dps')))
          e.id,
      ];
      expect(ids, ['p3', 'a3', 'x3'], reason: 'no DPS on record: after the rated ones');
      expect([for (final e in _index.run(const ListQuery(ListKind.item))) e.id],
          ['x3', 's1', 'a3', 'b2', 'p3'], reason: 'no key: grade A first, then by name');
    });

    test('a breakdown counts what the set has, biggest first, with labels', () {
      final rows = _index.breakdown(_index.all(ListKind.item), ListFacet.maker);
      expect([for (final r in rows) (r.label, r.count)],
          [('Hurston Dynamics', 2), ('Klaus & Werner', 2), ('GODI', 1)]);
    });

    test('words resolve to facet values, longest phrase first; the rest is left over', () {
      final r = _index.resolve(ListKind.item, 'list the hurston dynamics weapons please');
      expect([for (final v in r.values) v.facet], [ListFacet.maker, ListFacet.type]);
      expect([for (final v in r.values) v.values], [
        {'HRST'},
        {'WeaponGun'},
      ]);
      expect(r.rest, ['list', 'the', 'please']);
      final both = _index.resolve(ListKind.item, 'weapons and shields');
      expect(both.values.single.values, {'WeaponGun', 'Shield'}, reason: 'two of one facet: either');
    });

    test('narrowers: only values the set has, never one that keeps all of it', () {
      final guns = _index.run(const ListQuery(ListKind.item, filters: {
        ListFacet.type: {'WeaponGun'},
      }));
      final n = _index.narrowersFor(ListKind.item, guns, {ListFacet.maker, ListFacet.type});
      expect(n.keys.toSet(), {'klaus werner', 'hurston dynamic', 'hurston'});
      expect(n['hurston']!.values, {'HRST'});
    });
  });

  group('a list result', () {
    ListResult result(int total, {String? heading, bool overview = false, List<({String label, int count})> breakdown = const []}) =>
        ListResult(
          query: const ListQuery(ListKind.item),
          label: 'items',
          entries: [for (var i = 0; i < total; i++) ListEntry(id: '$i', name: 'Item $i')],
          sortHeading: heading,
          breakdown: breakdown,
          breakdownFacet: breakdown.isEmpty ? null : ListFacet.type,
          overview: overview,
        );
    const split = [(label: 'helmet', count: 6), (label: 'arm armor', count: 6)];

    test('a big mixed list is an overview; a sorted or short one shows a page', () {
      expect(result(12, breakdown: split).showsEntries, isFalse);
      expect(result(12, breakdown: split, heading: 'Fastest').showsEntries, isTrue);
      expect(result(12, breakdown: split, heading: 'Fastest', overview: true).showsEntries, isFalse,
          reason: '"what kinds of…" wants the breakdown');
      expect(result(4, breakdown: split).showsEntries, isTrue);
    });

    test('pages run on from where the last one stopped; "more" after an overview starts at the top', () {
      final first = result(12, heading: 'Fastest');
      expect([for (final e in first.page) e.id], ['0', '1', '2', '3', '4']);
      expect(first.nextFrom, 5);
      final second = first.atPage(first.nextFrom);
      expect([for (final e in second.page) e.id], ['5', '6', '7', '8', '9']);
      final last = second.atPage(10);
      expect([for (final e in last.page) e.id], ['10', '11']);
      expect(last.atPage(12).page, isEmpty);
      final overview = result(12, breakdown: split);
      expect(overview.page, isEmpty);
      expect([for (final e in overview.atPage(overview.nextFrom).page) e.id], ['0', '1', '2', '3', '4']);
    });
  });
}
