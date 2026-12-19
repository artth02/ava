import 'dart:io';
import 'dart:math';

import 'package:ava/core/text/normalize.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/domain/lore/place_guide.dart';
import 'package:ava/game/domain/usecases/ask_lore.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

Future<UniverseDatabase> _seed() async {
  final db = UniverseDatabase(NativeDatabase.memory());
  for (final (id, name, kind, parent) in [
    ('STANTON', 'Stanton', 'system', null),
    ('hurston', 'Hurston', 'planet', 'STANTON'),
    ('green', 'Green', 'planet', 'STANTON'),
    ('lorville', 'Lorville', 'landingzone', 'hurston'),
    ('arial', 'Arial', 'moon', 'hurston'),
    ('NYX', 'Nyx', 'system', null),
    ('nx1', 'Nyx I', 'planet', 'NYX'),
  ]) {
    await db.into(db.locations).insert(LocationsCompanion.insert(
        id: id, name: name, nameNorm: normalizeName(name), kind: kind, parentId: Value(parent)));
  }
  await db.into(db.commodities).insert(CommoditiesCompanion.insert(
      id: 'Tin', name: 'Tin', nameNorm: 'tin', kind: 'metal'));
  await db.into(db.mineableSites).insert(MineableSitesCompanion.insert(
      commodityId: 'Tin', locationId: 'hurston', method: 'ship', note: 'Hurston'));
  return db;
}


void main() {
  late UniverseDatabase db;
  late DriftLoreRepository repo;

  setUp(() async {
    db = await _seed();
    repo = DriftLoreRepository(db,
        places: PlaceGuide.fromJson('''
{"uncounted": ["Green"], "places": [
  {"name": "Nyx", "line": "Nyx is a dark system."},
  {"name": "Nyx I", "line": "Nyx I has no core."},
  {"name": "Hurston", "aliases": ["Stanton I"], "line": "Hurston is polluted."},
  {"name": "Delamar", "kind": "asteroid", "parent": "Nyx", "line": "Delamar holds Levski."},
  {"name": "Vuur", "kind": "moon", "parent": "Pyro", "line": "Not in this data."}
]}'''));
    await repo.warmUp();
  });
  tearDown(() => db.close());

  Future<String> ask(String question) async {
    final lore = AskLore(
        repository: repo,
        session: LoreSession(),
        synthesizer: TemplateLoreSynthesizer(random: Random(0)));
    return (await lore.ask(question, languageTag: 'en-US')).answer;
  }

  test('a numbered place is heard with a digit, a word or a numeral', () async {
    for (final said in ['Nyx 1', 'Nyx one', 'Nyx I']) {
      expect(await ask('tell me about $said'), contains('Nyx I has no core.'), reason: said);
    }
    expect(await ask('tell me about Nyx'), contains('Nyx is a dark system.'));
  });

  test('another name means the place it stands for', () async {
    for (final said in ['Stanton 1', 'Stanton one', 'Stanton I']) {
      expect(await ask('tell me about $said'), contains('Hurston is polluted.'), reason: said);
    }
  });

  test('a place answers with its line and what the data says is there', () async {
    expect(await ask('tell me about Hurston'),
        contains('Hurston is polluted. It has Lorville and 1 moon. You can mine Tin there.'));
    expect(await ask('tell me about Stanton'),
        contains('Stanton is a system. It has 1 planet.'), reason: 'Green is not counted');
    expect(await ask('tell me about Lorville'), contains('Lorville is a landing zone.'));
  });

  test('a place only the guide knows is found, under its parent', () async {
    expect(await ask('tell me about Delamar'), contains('Delamar holds Levski.'));
    final delamar = repo.resolveEntities('Delamar').single.ref;
    expect(repo.placeOf(delamar.id).names, ['Delamar', 'Nyx']);
    expect(repo.resolveEntities('Vuur'), isEmpty, reason: 'its system is not in this data');
  });

  test('the shipped guide is readable', () {
    final guide =
        PlaceGuide.fromJson(File('assets/game/data/sc_places.json').readAsStringSync());
    expect(guide.notes.length, greaterThan(40));
  });

  test('a guide with a gap or a name twice is refused', () {
    for (final bad in [
      '{"places": [{"name": "Nyx", "line": ""}]}',
      '{"places": [{"name": "Delamar", "kind": "asteroid", "line": "x"}]}',
      '{"places": [{"name": "A", "line": "x"}, {"name": "B", "aliases": ["a"], "line": "y"}]}',
      '{"places": {}}',
    ]) {
      expect(() => PlaceGuide.fromJson(bad), throwsFormatException, reason: bad);
    }
    expect(const PlaceGuide.none().notes, isEmpty);
    expect(numberedForms('pyro iv'), ['pyro 4', 'pyro four']);
    expect(numberedForms('hurston'), isEmpty);
  });
}
