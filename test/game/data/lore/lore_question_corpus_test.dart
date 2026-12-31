import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ava/core/text/normalize.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_open.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/domain/lore/place_guide.dart';
import 'package:ava/game/domain/lore/retrieval_metrics.dart';
import 'package:ava/game/domain/lore/question_parser.dart';
import 'package:ava/game/domain/usecases/ask_lore.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../../support/split_universe.dart';
import '../../../support/universe_fixtures.dart';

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
/// Or a folder holding the two files a build makes (build/corpus).
/// The files are copied to a temp dir first, so the live corpus is never
/// touched. No embedder here: structured answers only, no prose passages.
/// `AVA_LORE_VERBOSE=1` prints the fixture run's report as well.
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
      await _runCorpus(db, corpus.cast<Map<String, dynamic>>(),
          verbose: Platform.environment['AVA_LORE_VERBOSE'] != null);
    } finally {
      await db.close();
    }
  });

  // The corpus is two files in the app: the same rows must answer the same
  // from either shape, and neither file may change by being read.
  test('fixture corpus: two files answer exactly like one', () async {
    final tmp = Directory.systemTemp.createTempSync('ava_lore_split');
    try {
      final whole = File(p.join(tmp.path, 'whole.sqlite'));
      final db = UniverseDatabase(NativeDatabase(whole));
      await _seedFixture(db);
      await db.close();
      await _expectSameFromHalves(whole, tmp, corpus.cast<Map<String, dynamic>>());
    } finally {
      tmp.deleteSync(recursive: true);
    }
  });

  // A universe.sqlite, or a folder holding game-live.sqlite and online.sqlite.
  final realPath = Platform.environment['AVA_LORE_DB'];
  final real = realPath == null ? null : universeFilesAt(realPath);
  final skipReal = real == null
      ? 'set AVA_LORE_DB to a build folder (or a universe.sqlite) to run against the real corpus'
      : false;
  test('real corpus (AVA_LORE_DB): every non-gap question is answered as expected', () async {
    final tmp = Directory.systemTemp.createTempSync('ava_lore_eval');
    try {
      final db = await openUniverse(copyUniverse(real!, tmp));
      try {
        await _runCorpus(db, corpus.cast<Map<String, dynamic>>(), verbose: true, real: true);
      } finally {
        await db.close();
      }
    } finally {
      tmp.deleteSync(recursive: true);
    }
  }, skip: skipReal, timeout: const Timeout(Duration(minutes: 2)));

  test('real corpus (AVA_LORE_DB): every place note is about a listed place', () async {
    final tmp = Directory.systemTemp.createTempSync('ava_lore_places');
    try {
      final db = await openUniverse(copyUniverse(real!, tmp));
      try {
        final listed = {for (final l in await db.allLocations()) l.nameNorm};
        final lost = [
          for (final note in _places().notes)
            if (!listed.contains(normalizeName(note.parent ?? note.name))) note.name,
        ];
        expect(lost, isEmpty, reason: 'sc_places.json names places the data no longer has');

        // The fixture has no numbered planets: how they're said is checked here.
        final repo = DriftLoreRepository(db, places: _places());
        await repo.warmUp();
        for (final (said, meant) in [
          ('Nyx 1', 'Nyx I'),
          ('Nyx one', 'Nyx I'),
          ('Nyx', 'Nyx'),
          ('Stanton 1', 'Hurston'),
          ('Pyro 2', 'Monox'),
          ('Delamar', 'Delamar'),
        ]) {
          expect(repo.resolveEntities('tell me about $said').firstOrNull?.ref.name, meant,
              reason: said);
        }
      } finally {
        await db.close();
      }
    } finally {
      tmp.deleteSync(recursive: true);
    }
  }, skip: skipReal, timeout: const Timeout(Duration(minutes: 2)));

  test('real corpus (AVA_LORE_DB): every ship is found by its game name', () async {
    final tmp = Directory.systemTemp.createTempSync('ava_lore_ships');
    try {
      final db = await openUniverse(copyUniverse(real!, tmp));
      try {
        final repo = DriftLoreRepository(db);
        await repo.warmUp();
        final ships = await db.select(db.ships).get();
        expect(ships, isNotEmpty);
        final byId = {for (final s in ships) s.id: s.nameNorm};
        // Another ship of the very same name counts: the Idris-P is in the data
        // three times.
        final lost = [
          for (final s in ships)
            if (!repo
                .resolveEntities(s.name, limit: 50)
                .any((h) => h.ref.kind == EntityKind.ship && byId[h.ref.id] == s.nameNorm))
              s.name,
        ];
        expect(lost, isEmpty);
      } finally {
        await db.close();
      }
    } finally {
      tmp.deleteSync(recursive: true);
    }
  }, skip: skipReal);

  test('single-file corpus (AVA_LORE_DB): two files answer exactly like one', () async {
    final tmp = Directory.systemTemp.createTempSync('ava_lore_split');
    try {
      final copy = copyUniverse(real!, tmp);
      await _expectSameFromHalves(File(copy.single!), tmp, corpus.cast<Map<String, dynamic>>());
    } finally {
      tmp.deleteSync(recursive: true);
    }
  },
      skip: skipReal != false ? skipReal : (real!.single == null ? 'AVA_LORE_DB is already two files' : false),
      timeout: const Timeout(Duration(minutes: 2)));
}

Future<void> _expectSameFromHalves(File whole, Directory dir, List<Map<String, dynamic>> cases) async {
  final files = await splitUniverse(whole.path, dir);
  String hashes() => [
        for (final f in [files.game!, files.online!]) '${sha256.convert(File(f).readAsBytesSync())}',
      ].join(' ');
  final before = hashes();

  final one = await openUniverse(UniverseFiles.single(whole.path));
  final String fromOne;
  try {
    fromOne = await _runCorpus(one, cases, verbose: false);
  } finally {
    await one.close();
  }
  final two = await openUniverse(files);
  final String fromTwo;
  try {
    expect(await two.allLocations(), hasLength((await two.customSelect(
        'SELECT (SELECT COUNT(*) FROM main.locations) + (SELECT COUNT(*) FROM online.locations) AS n').getSingle())
        .read<int>('n')));
    fromTwo = await _runCorpus(two, cases, verbose: false);
  } finally {
    await two.close();
  }
  final a = fromOne.split('\n');
  final b = fromTwo.split('\n');
  expect([
    for (var i = 0; i < a.length; i++)
      if (i >= b.length || a[i] != b[i]) 'one: ${a[i].trim()}\n two: ${i < b.length ? b[i].trim() : '(nothing)'}',
  ], isEmpty, reason: 'answers that differ between one file and two');
  expect(hashes(), before, reason: 'reading must not change either file');
}

/// The place guide the app answers with.
PlaceGuide _places() =>
    PlaceGuide.fromJson(File('assets/game/data/sc_places.json').readAsStringSync());

/// Returns the report: every question, what was understood and the answer.
/// [expected] with its numbers open: the wording and units a patch can't
/// change. A number that is part of a name or a size ("CF-337", "size 3")
/// stays as it is.
RegExp _anyNumbers(String expected) {
  final number = RegExp(r'(?<![A-Za-z0-9]|[A-Za-z0-9]-|[Ss]ize )\d+(?:,\d{3})*(?:\.\d+)?(?!\w)');
  final out = StringBuffer();
  var from = 0;
  for (final m in number.allMatches(expected)) {
    out
      ..write(RegExp.escape(expected.substring(from, m.start)))
      ..write(r'\d+(?:,\d{3})*(?:\.\d+)?');
    from = m.end;
  }
  out.write(RegExp.escape(expected.substring(from)));
  return RegExp(out.toString());
}

Future<String> _runCorpus(UniverseDatabase db, List<Map<String, dynamic>> cases,
    {required bool verbose, bool real = false}) async {
  final repo = DriftLoreRepository(db, places: _places());
  await repo.warmUp();
  final failures = <String>[];
  final moved = <String>[];
  final report = StringBuffer();

  for (final c in cases) {
    final ask = c['ask'] as String;
    final gap = c['gap'] == true;
    final lore = AskLore(
      repository: repo,
      session: LoreSession(),
      synthesizer: TemplateLoreSynthesizer(random: Random(0)),
    );

    // The question, then any follow-up turns ("then"), each through the
    // same path the ask field uses: a pending clarification continues, else
    // it's a fresh question.
    final turns = [c, ...((c['then'] as List?) ?? const []).cast<Map<String, dynamic>>()];
    final problems = <String>[];
    final lines = <String>[];
    for (final (i, turn) in turns.indexed) {
      final say = i == 0 ? ask : turn['say'] as String;
      final reply = i == 0
          ? await lore.ask(say, languageTag: 'en-US')
          : lore.session.isPending
              ? await lore.continueSession(say, languageTag: 'en-US')
              : await lore.ask(say, languageTag: 'en-US');
      if (i > 0) lines.add('       then:       $say');
      if (reply == null) {
        problems.add('no reply to "$say"');
        break;
      }
      lines
        ..add('       understood: ${reply.understood}')
        ..add('       answer:     ${reply.answer}');
      problems.addAll(_check(turn, reply.answer, reply.understood, moved: real ? (was) => moved.add('$say: was "$was", now "${reply.answer}"') : null));
    }

    final status = problems.isEmpty ? 'PASS' : (gap ? 'GAP ' : 'FAIL');
    report.writeln('[$status] $ask');
    lines.forEach(report.writeln);
    for (final p in problems) {
      report.writeln('       -> $p');
    }
    if (problems.isNotEmpty && !gap) failures.add(ask);
  }

  if (verbose || failures.isNotEmpty) {
    // ignore: avoid_print
    print(report);
  }
  // Every stat phrase keeps its meaning next to a named ship — even one that
  // is some entity's name ("armor", "hydrogen fuel" are commodities) or one
  // edit from one ("range" fuzzy-matched the Ranger).
  const parser = QuestionParser();
  final lost = <String>[];
  for (final a in LoreAttribute.values.where((a) => a.measures.isNotEmpty)) {
    for (final p in a.phrases) {
      final q = "What's the Gladius's $p?";
      final frame = parser.parse(q, entityHits: repo.resolveEntities(q));
      if (!frame.askedAbout.contains(a) || frame.entityHits.firstOrNull?.ref.name != 'Gladius') {
        lost.add('"$p" (${a.name}): about ${frame.askedAbout.map((x) => x.name).toList()}, '
            'hits ${frame.entityHits.map((h) => h.ref.name).toList()}');
      }
    }
  }
  // What the lookup finds, apart from how the answer is worded: a case with
  // `retrieves` names what its candidates must hold.
  const asking = QuestionParser();
  final scored = <RetrievalCase>[];
  for (final c in cases) {
    if (c['retrieves'] is! List || c['gap'] == true) continue;
    final ask = c['ask'] as String;
    final frame = asking.parse(ask, entityHits: repo.resolveEntities(ask));
    final ctx = await repo.retrieve(frame);
    scored.add(RetrievalCase(
      ask,
      [for (final cand in ctx.candidates) cand.ref.name],
      (c['retrieves'] as List).cast<String>().toSet(),
    ));
  }
  final retrieval = RetrievalReport(scored);
  if (verbose) {
    // ignore: avoid_print
    print('retrieval: $retrieval');
  }
  // Read by the quality gate (`brokenQuestions`): everything that failed, and
  // that nothing was left to ask.
  final broken = [
    ...failures,
    for (final m in retrieval.misses) 'lookup: ${m.ask}',
    for (final l in lost) 'phrase: $l',
  ];
  // ignore: avoid_print
  print([for (final x in broken) '[BROKEN] $x', for (final m in moved) '[MOVED] ${m.replaceAll('\n', ' ')}', '[ASKED] ${cases.length} questions'].join('\n'));
  expect(scored, isNotEmpty, reason: 'no case says what it retrieves');
  expect([for (final m in retrieval.misses) '${m.ask}: found ${m.found}, needed ${m.relevant}'],
      isEmpty,
      reason: 'questions whose lookup missed something it needed ($retrieval)');

  expect([...failures, ...lost], isEmpty,
      reason: 'failed questions (see the report above), then stat phrases lost next to a named ship');
  return '';
}

/// What [answer] got wrong against one corpus turn's expectations: `about`
/// (optional on follow-up turns), `contains`, `notContains`, `order`.
///
/// Real data moves with every patch, so there a number may be any number
/// ([moved] is told of each that isn't the one expected). The fixture's data
/// never changes: its answers hold the exact ones.
List<String> _check(Map<String, dynamic> turn, String answer, String? understood, {void Function(String was)? moved}) {
  final problems = <String>[];
  if (turn['about'] case final List<dynamic> about) {
    final wantAbout = about.cast<String>().toSet();
    final gotAbout = RegExp(r'about: ([^·]+) ·')
            .firstMatch(understood ?? '')
            ?.group(1)
            ?.split(', ')
            .where((s) => s != 'general')
            .toSet() ??
        <String>{};
    if (!_sameSet(wantAbout, gotAbout)) {
      problems.add('understood ${gotAbout.toList()}, expected ${wantAbout.toList()}');
    }
  }
  for (final s in ((turn['contains'] as List?) ?? const []).cast<String>()) {
    if (answer.contains(s)) continue;
    if (moved != null && _anyNumbers(s).hasMatch(answer)) {
      moved(s);
    } else {
      problems.add('missing "$s"');
    }
  }
  for (final s in ((turn['notContains'] as List?) ?? const []).cast<String>()) {
    if (answer.contains(s)) problems.add('should not say "$s"');
  }
  var from = 0;
  for (final s in ((turn['order'] as List?) ?? const []).cast<String>()) {
    final at = answer.indexOf(s, from);
    if (at < 0) {
      problems.add('"$s" missing or out of order');
      break;
    }
    from = at + s.length;
  }
  return problems;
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

  Future<void> gun(String id, String name, int size, int mass, {String maker = 'KLWE'}) async {
    await db.into(db.items).insert(ItemsCompanion.insert(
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
            description: 'A laser repeater.',
          ));
    await putMeasures(db, EntityKind.item, id, {
      Measure.dps: 545.6,
      Measure.mass: mass,
      Measure.rateOfFire: 750,
      Measure.range: 1924,
    });
  }

  await gun('KLWE_LaserRepeater_S1', 'CF-117 Bulldog Repeater', 1, 120);
  await gun('KLWE_LaserRepeater_S2', 'CF-227 Badger Repeater', 2, 160);
  await gun('KLWE_LaserRepeater_S3', 'CF-337 Panther Repeater', 3, 200);
  await gun('KLWE_LaserRepeater_S3_mr01', 'CF-337 Panther "Hazard-Zone" Repeater', 3, 200);
  // A second maker's laser repeater family — the real-corpus bug where the
  // "laser repeater" alias kept only one maker only shows up with two.
  await gun('AOPOA_LaserRepeater_S3', 'Yeng’tu Repeater', 3, 150, maker: 'AOPOA');
  // One edit from "range": found live, "what's the range of the Panther
  // Repeater" fuzzy-matched it and lost the attribute.
  await db.into(db.manufacturers).insert(ManufacturersCompanion.insert(id: 'TARS', name: 'Tarsus'));
  await db.into(db.items).insert(ItemsCompanion.insert(
        id: 'QDRV_TARS_S03_Ranger_SCItem',
        name: 'Ranger',
        nameNorm: 'ranger',
        family: 'TARS:QuantumDrive:UNDEFINED',
        kind: ItemKind.quantumDrive.name,
        type: 'QuantumDrive',
        manufacturerId: const Value('TARS'),
        size: const Value(3),
        description: 'Rely on the Ranger to guide you through the stars.',
      ));

  // Personal gear, with the live 4.10 values.
  await db.into(db.manufacturers).insert(ManufacturersCompanion.insert(id: 'BEHR', name: 'Behring'));
  await db.into(db.items).insert(ItemsCompanion.insert(
        id: 'rrs_armor_heavy_core_01',
        name: 'Palatino Core',
        nameNorm: 'palatino core',
        family: 'RRS:Char_Armor_Torso:Heavy',
        kind: ItemKind.armor.name,
        type: 'Char_Armor_Torso',
        subType: const Value('Heavy'),
        description: 'Heavy body armor.',
      ));
  await putMeasures(db, EntityKind.item, 'rrs_armor_heavy_core_01', {
    Measure.damageReduction: 40,
    Measure.stunReduction: 60,
    Measure.gforceResistance: -50,
    Measure.temperatureMin: -70,
    Measure.temperatureMax: 100,
  });
  await db.into(db.items).insert(ItemsCompanion.insert(
        id: 'behr_rifle_ballistic_01',
        name: 'P4-AR Rifle',
        nameNorm: 'p4 ar rifle',
        family: 'BEHR:WeaponPersonal:AssaultRifle',
        kind: ItemKind.fpsWeapon.name,
        type: 'WeaponPersonal',
        subType: const Value('Medium'),
        manufacturerId: const Value('BEHR'),
        description: 'An assault rifle.',
      ));
  await putMeasures(db, EntityKind.item, 'behr_rifle_ballistic_01', {
    Measure.dps: 162,
    Measure.spreadMin: 0.18,
    Measure.spreadMax: 5,
    Measure.projectileSpeed: 550,
  });

  await db.into(db.ships).insert(ShipsCompanion.insert(
        id: 'AEGS_Gladius',
        name: 'Gladius',
        nameNorm: 'gladius',
        manufacturerId: const Value('AEGS'),
        role: 'Light Fighter',
        description: 'A fast, agile fighter.',
        hardpointSummary: '3x S3 weapon',
      ));
  await putMeasures(db, EntityKind.ship, 'AEGS_Gladius', {
    Measure.speedScm: 226,
    Measure.speedMax: 1193,
    Measure.shieldHp: 6336,
    Measure.hullHp: 6110,
  });
  for (final port in ['hardpoint_weapon_left', 'hardpoint_weapon_right']) {
    await db.into(db.shipLoadouts).insert(ShipLoadoutsCompanion.insert(
          shipId: 'AEGS_Gladius', itemId: 'KLWE_LaserRepeater_S3', port: port));
  }

  await db.into(db.commodities).insert(CommoditiesCompanion.insert(
        id: 'Iron',
        name: 'Iron',
        nameNorm: 'iron',
        kind: 'mineral',
      ));
  await putMeasures(db, EntityKind.commodity, 'Iron', {
    Measure.miningInstability: 50.0,
    Measure.miningResistance: -0.4,
    Measure.scannerSignal: 4270.0,
    Measure.rarity: 'Common',
  });
  Future<void> ship(String id, String name, String role, Map<Measure, Object> stats) async {
    await db.into(db.ships).insert(ShipsCompanion.insert(
          id: id,
          name: name,
          nameNorm: name.toLowerCase(),
          manufacturerId: const Value('AEGS'),
          role: role,
          description: '',
          hardpointSummary: '',
        ));
    await putMeasures(db, EntityKind.ship, id, stats);
  }

  await putMeasures(db, EntityKind.ship, 'AEGS_Gladius', {
    Measure.length: 21,
    Measure.width: 17.5,
    Measure.height: 5.5,
    Measure.mass: 55646,
    // Stock totals the API computes for the pilot (live 4.10).
    Measure.dps: 1944.5,
    Measure.dpsSustained: 1186.9,
    Measure.alphaDamage: 119.4,
    // Flight and ops (live 4.10).
    Measure.speedBoost: 520,
    Measure.agilityPitch: 68,
    Measure.agilityYaw: 52,
    Measure.agilityRoll: 200,
    Measure.hydrogenFuel: 1.6,
    Measure.quantumFuel: 0.6,
    Measure.quantumRange: 32223415682,
    Measure.armorHp: 3300,
    Measure.insuranceClaim: 5.83,
  });
  // Commodities named like stats: "armor" / "hydrogen fuel" next to a named
  // ship are the stat.
  for (final (id, name) in [('Armor', 'Armor'), ('HydrogenFuel', 'Hydrogen Fuel'), ('Hydrogen', 'Hydrogen')]) {
    await db.into(db.commodities).insert(CommoditiesCompanion.insert(
        id: id, name: name, nameNorm: name.toLowerCase(), kind: 'trade'));
  }

  // Seven real Hornet variants (live values): "the Hornet" names none of them
  // and has more distinct radar signatures than a comparison lists.
  for (final (id, name, speed, ir, idle, max) in [
    ('ANVL_Hornet_F7A_Mk1', 'F7A Hornet Mk I', 1146, 5459, 18288, 36933),
    ('ANVL_Hornet_F7A_Mk2', 'F7A Hornet Mk II', 1146, 9652, 27541, 45079),
    ('ANVL_Hornet_F7C', 'F7C Hornet Mk I', 1150, 5215, 14253, 32898),
    ('ANVL_Hornet_F7C_Mk2', 'F7C Hornet Mk II', 1150, 8252, 30708, 48246),
    ('ANVL_Hornet_F7C_Wildfire', 'F7C Hornet Wildfire Mk I', 1150, 4920, 16170, 34815),
    ('ANVL_Hornet_F7CM_Mk2', 'F7C-M Super Hornet Mk II', 1125, 9169, 23171, 40709),
    ('ANVL_Hornet_F7CS_Mk2', 'F7C-S Hornet Ghost Mk II', 1150, 1693, 6083, 11123),
  ]) {
    await db.into(db.ships).insert(ShipsCompanion.insert(
          id: id,
          name: name,
          nameNorm: name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
              .replaceAll(RegExp(r'\s+'), ' ').trim(),
          manufacturerId: const Value('AEGS'),
          role: 'Medium Fighter',
          description: '',
          hardpointSummary: '',
        ));
    await putMeasures(db, EntityKind.ship, id, {
      Measure.speedMax: speed,
      Measure.speedScm: 220,
      Measure.emissionIr: ir,
      Measure.emissionEmIdle: idle,
      Measure.emissionEmMax: max,
    });
  }
  await putMeasures(db, EntityKind.ship, 'ANVL_Hornet_F7C_Mk2', {Measure.quantumRange: 98749177090});

  await ship('RSI_Aurora_MR', 'Aurora MR', 'Starter / Light Fighter',
      {Measure.speedMax: 1140, Measure.speedScm: 200, Measure.cargoScu: 3});
  await ship('ANVL_Arrow', 'Arrow', 'Light Fighter',
      {Measure.speedMax: 1236, Measure.speedScm: 250, Measure.mass: 35564, Measure.length: 16});
  await ship('MISC_Hull_C', 'Hull C', 'Heavy Freight',
      {Measure.speedMax: 900, Measure.speedScm: 100, Measure.cargoScu: 4608});

  await db.into(db.commodities).insert(CommoditiesCompanion.insert(
        id: 'Agricium', name: 'Agricium', nameNorm: 'agricium', kind: 'trade'));
  await db.into(db.locations).insert(
      LocationsCompanion.insert(id: 'NYX', name: 'Nyx', nameNorm: 'nyx', kind: 'system'));
  for (final (terminal, name, place, placeName, buy, sell) in [
    ('terminal-802', 'Admin - Stanton Gateway (Nyx)', 'starmap_stanton-gateway', 'Stanton Gateway', null, 10000.0),
    ('terminal-830', "Admin - People's Service Station Alpha", 'starmap_pssa',
        "People's Service Station Alpha", null, 9900.0),
    ('terminal-778', 'Levski', 'starmap_levski', 'Levski', 8379.0, null),
  ]) {
    await db.into(db.locations).insert(LocationsCompanion.insert(
          id: place,
          name: placeName,
          nameNorm: placeName.toLowerCase(),
          kind: 'station',
          parentId: const Value('NYX'),
        ));
    await db.into(db.shops).insert(
        ShopsCompanion.insert(id: terminal, name: name, locationId: Value(place)));
    await db.into(db.shopInventory).insert(ShopInventoryCompanion.insert(
          shopId: terminal,
          itemId: 'Agricium',
          priceBuy: Value(buy),
          priceSell: Value(sell),
        ));
  }

  // A ship for sale, for price rankings.
  await db.into(db.shopInventory).insert(ShopInventoryCompanion.insert(
        shopId: 'terminal-778', itemId: 'ANVL_Arrow', priceBuy: const Value(1500000)));

  // A shield and a missile with their component stats (live 4.10 values).
  for (final (code, name) in [('BEHR', 'Behring'), ('TALN', 'Talon')]) {
    await db.into(db.manufacturers).insertOnConflictUpdate(
        ManufacturersCompanion.insert(id: code, name: name));
  }
  for (final (id, name, kind, type, family, size, maker, stats) in [
    ('SHLD_BEHR_S01_6SA_SCItem', "6SA 'Arbiter'", ItemKind.shield, 'Shield', 'BEHR:Shield:Generic', 1,
        'BEHR', <Measure, Object>{Measure.shieldHp: 3000, Measure.shieldRegen: 600}),
    ('MISL_S04_CS_TALN_Assailant', 'Assailant IV Missile', ItemKind.missile, 'Missile',
        'TALN:Missile:Missile', 4, 'TALN', <Measure, Object>{
          Measure.missileDamage: 6500,
          Measure.lockTime: 1.3,
          Measure.lockRange: 25000,
          Measure.missileSpeed: 686,
          Measure.missileTracking: 'cross-section',
        }),
  ]) {
    await db.into(db.items).insert(ItemsCompanion.insert(
          id: id,
          name: name,
          nameNorm: name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
              .replaceAll(RegExp(r'\s+'), ' ').trim(),
          family: family,
          kind: kind.name,
          type: type,
          manufacturerId: Value(maker),
          size: Value(size),
          description: '$name.',
        ));
    await putMeasures(db, EntityKind.item, id, stats);
  }

  // Item and ship terminals (live 4.10 prices): the corpus had none before.
  await db.into(db.locations).insert(LocationsCompanion.insert(
      id: 'STANTON', name: 'Stanton', nameNorm: 'stanton', kind: 'system'));
  // Stanton as the Strata tree has it: moons under their planet, belts and
  // Lagrange fields under the system.
  for (final (id, name, kind, parent) in [
    ('strata_hur', 'Hurston', 'planet', 'STANTON'),
    ('strata_arc', 'ArcCorp', 'planet', 'STANTON'),
    ('strata_mic', 'MicroTech', 'planet', 'STANTON'),
    ('strata_cru', 'Crusader', 'planet', 'STANTON'),
    ('strata_yel', 'Yela', 'moon', 'strata_cru'),
    ('strata_yelb', 'Yela Belt', 'ring', 'strata_yel'),
    ('strata_mag', 'Magda', 'moon', 'strata_hur'),
    ('strata_lyr', 'Lyria', 'moon', 'strata_arc'),
    ('strata_cal', 'Calliope', 'moon', 'strata_mic'),
    ('strata_aaron_halo', 'Aaron Halo', 'asteroid_belt', 'STANTON'),
    ('strata_lag_type_b', 'L-Point Field (Type B)', 'lagrange_field', 'STANTON'),
    ('starmap_lorville', 'Lorville', 'landingzone', 'strata_hur'),
    ('strata_hur-l2', 'HUR-L2', 'lagrange', 'strata_hur'),
    ('starmap_hur-l2-faithful-dream-station', 'HUR-L2 Faithful Dream Station', 'station', 'strata_hur-l2'),
    ('starmap_new-babbage', 'New Babbage', 'landingzone', 'strata_mic'),
    ('starmap_port-tressler', 'Port Tressler', 'station', 'strata_mic'),
    ('starmap_pyro-gateway', 'Pyro Gateway', 'station', 'NYX'),
  ]) {
    await db.into(db.locations).insert(LocationsCompanion.insert(
        id: id, name: name, nameNorm: normalizeName(name), kind: kind, parentId: Value(parent)));
  }
  await db.into(db.ships).insert(ShipsCompanion.insert(
        id: 'DRAK_Cutlass_Black',
        name: 'Cutlass Black',
        nameNorm: 'cutlass black',
        role: 'Medium Freight / Gun Ship',
        description: '',
        hardpointSummary: '',
      ));
  for (final (terminal, name, place, item, buy, rent) in [
    ('terminal-790', "Teach's Item Shop - Levski", 'starmap_levski', 'KLWE_LaserRepeater_S3', 42715.0, null),
    ('terminal-148', 'Admin - HUR-L2', 'starmap_hur-l2-faithful-dream-station', 'KLWE_LaserRepeater_S3', 42715.0, null),
    ('terminal-160', 'Cubby Blast - New Babbage', 'starmap_new-babbage', 'KLWE_LaserRepeater_S3', 36308.0, null),
    ('terminal-772', 'Ship Weapons - Pyro Gateway', 'starmap_pyro-gateway', 'KLWE_LaserRepeater_S3', 42715.0, null),
    ('terminal-149', 'New Deal - Teasa Spaceport - Lorville', 'starmap_lorville', 'ANVL_Hornet_F7C_Mk2', 4650340.0, null),
    ('terminal-773', 'Vantage Rentals - Pyro Gateway (Nyx)', 'starmap_pyro-gateway', 'DRAK_Cutlass_Black', null, 52920.0),
    ('terminal-789', "Teach's Rentals - Levski", 'starmap_levski', 'DRAK_Cutlass_Black', null, 52920.0),
  ]) {
    await db.into(db.shops).insertOnConflictUpdate(
        ShopsCompanion.insert(id: terminal, name: name, locationId: Value(place)));
    await db.into(db.shopInventory).insert(ShopInventoryCompanion.insert(
          shopId: terminal,
          itemId: item,
          priceBuy: Value(buy),
          priceRent: Value(rent),
        ));
  }

  // Wiki id "Quantanium", name "Quantainium": Strata's spelling of the id is
  // what joined it (commodityJoinKeys).
  await db.into(db.commodities).insert(CommoditiesCompanion.insert(
        id: 'Quantanium', name: 'Quantainium', nameNorm: 'quantainium', kind: 'mineral'));
  await putMeasures(db, EntityKind.commodity, 'Quantanium', {
    Measure.miningInstability: 950.0,
    Measure.rarity: 'Legendary',
  });

  await db.into(db.commodities).insert(CommoditiesCompanion.insert(
        id: 'ShipAmmoSize3',
        name: 'Ship Ammunition - Size 3',
        nameNorm: 'ship ammunition size 3',
        kind: 'trade',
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
          method: 'ship',
          yieldPercent: Value(pct.toDouble()),
          note: 'Ship mining, ~${pct.toStringAsFixed(1)}% relative yield.',
        ));
  }
  await db.into(db.mineableSites).insert(MineableSitesCompanion.insert(
        commodityId: 'Quantanium',
        locationId: 'strata_blo',
        method: 'ship', yieldPercent: const Value(4.2), note: 'Ship mining, ~4.2% relative yield.',
      ));
  // Aluminum as the live data has it: most of it in Stanton, one site in
  // each of Pyro and Nyx — "What's the best system then?" ranks them.
  await db.into(db.commodities).insert(CommoditiesCompanion.insert(
        id: 'Aluminum', name: 'Aluminum', nameNorm: 'aluminum', kind: 'trade'));
  for (final (id, name, kind, parent) in [
    ('strata_py4', 'Pyro IV', 'planet', 'PYRO'),
    ('strata_ter', 'Terminus', 'planet', 'PYRO'),
    ('strata_ter_belt', 'Terminus Belt', 'ring', 'strata_ter'),
    ('strata_nyx_keeger', 'Keeger Belt', 'asteroid_belt', 'NYX'),
  ]) {
    await db.into(db.locations).insert(LocationsCompanion.insert(
        id: id, name: name, nameNorm: normalizeName(name), kind: kind, parentId: Value(parent)));
  }
  for (final (id, pct) in [
    ('strata_hur', 44.0),
    ('strata_mag', 34.8),
    ('strata_ter_belt', 14.9),
    ('strata_nyx_keeger', 20.8),
  ]) {
    await db.into(db.mineableSites).insert(MineableSitesCompanion.insert(
          commodityId: 'Aluminum',
          locationId: id,
          method: 'ship',
          yieldPercent: Value(pct.toDouble()),
          note: 'Ship mining, ~${pct.toStringAsFixed(1)}% relative yield.',
        ));
  }

  // Tungsten as the live data has it: three Pyro sites and one in Stanton,
  // all ~28.5% — a tie that once hid Stanton from "None in Nyx. …".
  await db.into(db.commodities).insert(CommoditiesCompanion.insert(
        id: 'Tungsten', name: 'Tungsten', nameNorm: 'tungsten', kind: 'mineral'));
  for (final (id, name, kind, parent) in [
    ('strata_py5', 'Pyro V', 'planet', 'PYRO'),
    ('strata_adir', 'Adir', 'moon', 'strata_py5'),
    ('strata_fairo', 'Fairo', 'moon', 'strata_py5'),
    ('strata_pyro_inner_2', 'Pyro Inner Belt (Type 2)', 'asteroid_cluster', 'PYRO'),
    ('strata_lag_type_f', 'L-Point Field (Type F)', 'lagrange_field', 'STANTON'),
  ]) {
    await db.into(db.locations).insert(LocationsCompanion.insert(
        id: id, name: name, nameNorm: normalizeName(name), kind: kind, parentId: Value(parent)));
  }
  for (final id in ['strata_adir', 'strata_fairo', 'strata_pyro_inner_2', 'strata_lag_type_f']) {
    await db.into(db.mineableSites).insert(MineableSitesCompanion.insert(
          commodityId: 'Tungsten', locationId: id, method: 'ship', yieldPercent: const Value(28.5), note: 'Ship mining, ~28.5% relative yield.'));
  }

  // More iron than an answer names (live yields): the overview and the
  // "closest spots" follow-up need a real spread.
  for (final (id, pct) in [
    ('strata_mag', 34.8),
    ('strata_lyr', 34.8),
    ('strata_cal', 32.7),
    ('strata_yelb', 20.5),
    ('strata_lag_type_b', 17.9),
    ('strata_aaron_halo', 10.3),
  ]) {
    await db.into(db.mineableSites).insert(MineableSitesCompanion.insert(
          commodityId: 'Iron',
          locationId: id,
          method: 'ship',
          yieldPercent: Value(pct.toDouble()),
          note: 'Ship mining, ~${pct.toStringAsFixed(1)}% relative yield.',
        ));
  }

  // Blueprints, as the real corpus has them: one for a ship gun we know
  // (reached through the item), one for FPS gear we don't (a name of its own).
  await db.into(db.manufacturers).insert(ManufacturersCompanion.insert(id: 'AMRS', name: 'Amon & Reese'));
  await db.into(db.items).insert(ItemsCompanion.insert(
        id: 'AMRS_LaserCannon_S1',
        name: 'Omnisky III Cannon',
        nameNorm: 'omnisky iii cannon',
        family: 'AMRS:WeaponGun:LaserCannon',
        kind: ItemKind.weaponGun.name,
        type: 'WeaponGun',
        manufacturerId: const Value('AMRS'),
        size: const Value(1),
        description: 'A laser cannon.',
      ));
  for (final (id, name, item, type) in [
    ('bp-omnisky', 'Omnisky III Cannon', 'AMRS_LaserCannon_S1', 'Weapon Gun'),
    ('bp-killshot', 'Killshot Rifle', null, 'FPS Weapon'),
  ]) {
    await db.into(db.blueprints).insert(BlueprintsCompanion.insert(
          id: id,
          name: name,
          nameNorm: name.toLowerCase(),
          outputItemId: Value(item),
          outputType: type,
          craftSeconds: const Value(540),
          defaultAvailable: false,
        ));
  }
  for (final (name, count, scu) in [('Agricium', null, 0.36), ('Hadanite', 7, null)]) {
    await db.into(db.blueprintIngredients).insert(BlueprintIngredientsCompanion.insert(
        blueprintId: 'bp-omnisky',
        name: name,
        kind: scu == null ? 'item' : 'resource',
        quantity: Value(count),
        quantityScu: Value(scu)));
  }
  await db.into(db.missions).insert(MissionsCompanion.insert(
      id: 'm-challenge', title: 'A Challenging Contract', giver: const Value('Vaughn'), illegal: true));
  await db.into(db.blueprintDrops).insert(BlueprintDropsCompanion.insert(
      blueprintId: 'bp-killshot', missionId: 'm-challenge', poolId: 'p1', dropChance: 1, poolSize: 12));

  // Found-at data as the wiki's commodity detail has it (live 4.10): a plant,
  // an ore mined by hand, remains in caves, and a creature drop with no place.
  for (final (id, name, kind, parent) in [
    ('strata_abe', 'Aberdeen', 'moon', 'strata_hur'),
    ('strata_ign', 'Ignis', 'moon', 'PYRO'),
    ('strata_fue', 'Fuego', 'moon', 'PYRO'),
  ]) {
    await db.into(db.locations).insert(LocationsCompanion.insert(
        id: id, name: name, nameNorm: normalizeName(name), kind: kind, parentId: Value(parent)));
  }
  for (final (id, name, kind) in [
    ('Pitambu', 'Pitambu', 'harvestable'),
    ('Hadanite', 'Hadanite', 'mineral'),
    ('RantaDung', 'Ranta Dung', 'remains'),
    ('KopionHorn', 'Kopion Horn', 'trade'),
  ]) {
    await db.into(db.commodities).insert(CommoditiesCompanion.insert(
        id: id, name: name, nameNorm: normalizeName(name), kind: kind));
  }
  Future<void> site(String commodity, String location, String method, String note) =>
      db.into(db.mineableSites).insert(MineableSitesCompanion.insert(
          commodityId: commodity, locationId: location, method: method, note: note));
  await site('Pitambu', 'strata_hur', 'harvest', 'Harvested.');
  await site('Pitambu', 'strata_mic', 'harvest', 'Harvested.');
  await site('Hadanite', 'strata_abe', 'hand', 'Hand mining.');
  // Kopion Horn has no place in any source, only terminals that buy it.
  await db.into(db.shopInventory).insert(ShopInventoryCompanion.insert(
      shopId: 'terminal-790', itemId: 'KopionHorn', priceSell: const Value(44000)));
  for (var k = 1; k <= 7; k++) {
    final id = 'starmap_cave_$k';
    await db.into(db.locations).insert(LocationsCompanion.insert(
        id: id,
        name: 'Cave Outpost $k',
        nameNorm: 'cave outpost $k',
        kind: 'outpost',
        parentId: Value(k.isOdd ? 'strata_ign' : 'strata_fue')));
    await site('RantaDung', id, 'remains', 'Found as remains.');
  }
}
