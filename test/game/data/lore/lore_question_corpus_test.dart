import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/domain/usecases/ask_lore.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// End-to-end guard for lore answers: every question in
/// `test/fixtures/lore_question_corpus.json` goes through the real pipeline
/// (parser -> EntityIndex -> DriftLoreRepository -> LoreSession -> template)
/// and is checked for what the reply must / must not say.
///
/// Runs against a small real-shaped fixture DB every time. To check the same
/// questions against the **real** corpus (the tool for tracking down a bad
/// live answer):
///
///   $env:AVA_LORE_DB = "$env:APPDATA\com.ava\ava\universe\universe.sqlite"
///   flutter test test/game/data/lore/lore_question_corpus_test.dart
///
/// The file is copied to a temp dir first, so the live corpus is never
/// touched. No embedder here: structured answers only, no prose passages.
///
/// `"gap": true` cases are known misses — reported, never failing — so the
/// corpus only ratchets upward: fix the pipeline, then drop the flag.
void main() {
  final corpus = (jsonDecode(File('test/fixtures/lore_question_corpus.json')
          .readAsStringSync()) as Map<String, dynamic>)['cases']
      as List<dynamic>;

  test('fixture corpus: every non-gap question is answered as expected', () async {
    final db = UniverseDatabase(NativeDatabase.memory());
    await _seedFixture(db);
    try {
      await _runCorpus(db, corpus.cast<Map<String, dynamic>>(), verbose: false);
    } finally {
      await db.close();
    }
  });

  final realPath = Platform.environment['AVA_LORE_DB'];
  test('real corpus (AVA_LORE_DB): every non-gap question is answered as expected',
      () async {
    final tmp = Directory.systemTemp.createTempSync('ava_lore_eval');
    final copy = File('${tmp.path}${Platform.pathSeparator}universe.sqlite');
    File(realPath!).copySync(copy.path);
    final db = UniverseDatabase(NativeDatabase(copy));
    try {
      await _runCorpus(db, corpus.cast<Map<String, dynamic>>(), verbose: true);
    } finally {
      await db.close();
      tmp.deleteSync(recursive: true);
    }
  },
      skip: realPath == null || !File(realPath).existsSync()
          ? 'set AVA_LORE_DB to a universe.sqlite to run against the real corpus'
          : false,
      timeout: const Timeout(Duration(minutes: 2)));
}

Future<void> _runCorpus(UniverseDatabase db, List<Map<String, dynamic>> cases,
    {required bool verbose}) async {
  final repo = DriftLoreRepository(db);
  await repo.warmUp();
  final failures = <String>[];
  final report = StringBuffer();

  for (final c in cases) {
    final ask = c['ask'] as String;
    final gap = c['gap'] == true;
    final lore = AskLore(
      repository: repo,
      session: LoreSession(),
      synthesizer: TemplateLoreSynthesizer(random: Random(0)),
    );
    final reply = await lore.ask(ask, languageTag: 'en-US');

    final problems = <String>[];
    final wantAbout = (c['about'] as List).cast<String>().toSet();
    final gotAbout = RegExp(r'about: ([^·]+) ·')
            .firstMatch(reply.understood ?? '')
            ?.group(1)
            ?.split(', ')
            .where((s) => s != 'general')
            .toSet() ??
        <String>{};
    if (!_sameSet(wantAbout, gotAbout)) {
      problems.add('understood ${gotAbout.toList()}, expected ${wantAbout.toList()}');
    }
    for (final s in (c['contains'] as List).cast<String>()) {
      if (!reply.answer.contains(s)) problems.add('missing "$s"');
    }
    for (final s in (c['notContains'] as List).cast<String>()) {
      if (reply.answer.contains(s)) problems.add('should not say "$s"');
    }

    final status = problems.isEmpty ? 'PASS' : (gap ? 'GAP ' : 'FAIL');
    report
      ..writeln('[$status] $ask')
      ..writeln('       understood: ${reply.understood}')
      ..writeln('       answer:     ${reply.answer}');
    for (final p in problems) {
      report.writeln('       -> $p');
    }
    if (problems.isNotEmpty && !gap) failures.add(ask);
  }

  if (verbose || failures.isNotEmpty) {
    // ignore: avoid_print
    print(report);
  }
  expect(failures, isEmpty, reason: 'see the report above');
}

bool _sameSet(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);

/// Real-shaped rows (names, numbers and id formats as the live corpus has
/// them) — just enough of each table for every corpus question.
Future<void> _seedFixture(UniverseDatabase db) async {
  await db.into(db.manufacturers).insert(
      ManufacturersCompanion.insert(id: 'KLWE', name: 'Klaus & Werner'));
  await db.into(db.manufacturers).insert(
      ManufacturersCompanion.insert(id: 'AEGS', name: 'Aegis Dynamics'));

  await db.into(db.manufacturers).insert(ManufacturersCompanion.insert(id: 'AOPOA', name: 'Aopoa'));

  Future<void> gun(String id, String name, int size, int mass, {String maker = 'KLWE'}) =>
      db.into(db.items).insert(ItemsCompanion.insert(
            id: id,
            name: name,
            nameNorm: name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
                .replaceAll(RegExp(r'\s+'), ' ').trim(),
            family: '$maker:WeaponGun:LaserRepeater',
            kind: ItemKind.weaponGun.name,
            type: 'WeaponGun',
            subType: const Value('Gun'),
            manufacturerId: Value(maker),
            size: Value(size),
            grade: const Value('A'),
            dps: const Value(545.6),
            description: 'A laser repeater.',
            specsJson: '{"mass":$mass,"rpm":750,"range":1924,"rarity":null}',
          ));
  await gun('KLWE_LaserRepeater_S1', 'CF-117 Bulldog Repeater', 1, 120);
  await gun('KLWE_LaserRepeater_S2', 'CF-227 Badger Repeater', 2, 160);
  await gun('KLWE_LaserRepeater_S3', 'CF-337 Panther Repeater', 3, 200);
  await gun('KLWE_LaserRepeater_S3_mr01', 'CF-337 Panther "Hazard-Zone" Repeater', 3, 200);
  // A second maker's laser repeater family — the real-corpus bug where the
  // "laser repeater" alias kept only one maker only shows up with two.
  await gun('AOPOA_LaserRepeater_S3', 'Yeng’tu Repeater', 3, 150, maker: 'AOPOA');

  await db.into(db.ships).insert(ShipsCompanion.insert(
        id: 'AEGS_Gladius',
        name: 'Gladius',
        nameNorm: 'gladius',
        manufacturerId: const Value('AEGS'),
        role: 'Light Fighter',
        description: 'A fast, agile fighter.',
        hardpointSummary: '3x S3 weapon',
        specsJson: '{"speed_scm":226,"speed_max":1193,"shield_hp":6336,"health":6110}',
      ));
  for (final port in ['hardpoint_weapon_left', 'hardpoint_weapon_right']) {
    await db.into(db.shipLoadouts).insert(ShipLoadoutsCompanion.insert(
          shipId: 'AEGS_Gladius', itemId: 'KLWE_LaserRepeater_S3', port: port));
  }

  await db.into(db.commodities).insert(CommoditiesCompanion.insert(
        id: 'Iron',
        name: 'Iron',
        nameNorm: 'iron',
        kind: 'mineral',
        specsJson: '{"commodity_groups":["Metal"],"mining_instability":50.0,'
            '"mining_resistance":-0.4,"scanner_signal":4270.0}',
      ));
  await db.into(db.commodities).insert(CommoditiesCompanion.insert(
        id: 'ShipAmmoSize3',
        name: 'Ship Ammunition - Size 3',
        nameNorm: 'ship ammunition size 3',
        kind: 'trade',
        specsJson: '{"commodity_groups":["ProcessedGoods"]}',
      ));

  await db.into(db.locations).insert(
      LocationsCompanion.insert(id: 'PYRO', name: 'Pyro', nameNorm: 'pyro', kind: 'system'));
  for (final (id, name, pct) in [
    ('strata_blo', 'Bloom', 35.0),
    ('strata_py1', 'Pyro I', 32.7),
  ]) {
    await db.into(db.locations).insert(LocationsCompanion.insert(
          id: id,
          name: name,
          nameNorm: name.toLowerCase(),
          kind: 'planet',
          parentId: const Value('PYRO'),
        ));
    await db.into(db.mineableSites).insert(MineableSitesCompanion.insert(
          commodityId: 'Iron',
          locationId: id,
          note: 'Ship mining, ~${pct.toStringAsFixed(1)}% relative yield.',
        ));
  }
}
