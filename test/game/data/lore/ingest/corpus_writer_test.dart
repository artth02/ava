import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_open.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/data/lore/ingest/chunk_builder.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/data/lore/ingest/corpus_manifest.dart';
import 'package:ava/game/data/lore/ingest/corpus_writer.dart';
import 'package:ava/game/data/lore/ingest/draft_json.dart';
import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/data/lore/ingest/game_part_reader.dart';
import 'package:ava/game/data/lore/ingest/online_seed.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/domain/usecases/ask_lore.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _version = '4.10.3-LIVE.13165946';

/// One ship, one gun, one ore, one planet.
Map<String, dynamic> _game({String gun = 'Panther Repeater', String version = _version}) {
  final draft = CorpusDraft(
    manufacturers: const [ManufacturerDraft(id: 'AEGS', name: 'Aegis Dynamics')],
    items: [
      ItemDraft(
          id: 'GUN_S3', name: gun, nameNorm: gun.toLowerCase(), family: 'KLWE:WeaponGun:LaserRepeater',
          kind: 'weaponGun', type: 'WeaponGun', size: 3, description: 'A gun.'),
    ],
    ships: const [
      ShipDraft(
          id: 'AEGS_Gladius', name: 'Gladius', nameNorm: 'gladius', manufacturerId: 'AEGS',
          role: 'Light Fighter', description: 'A fighter.', hardpointSummary: '3x S3 weapon'),
    ],
    commodities: const [CommodityDraft(id: 'iron', name: 'Iron', nameNorm: 'iron', kind: 'Metal')],
    locations: const [
      LocationDraft(id: 'ST', name: 'Stanton', nameNorm: 'stanton', kind: 'system'),
      LocationDraft(id: 'hurston', name: 'Hurston', nameNorm: 'hurston', kind: 'planet', parentId: 'ST'),
    ],
    attributes: [
      AttributeDraft(
          entityKind: EntityKind.ship, entityId: 'AEGS_Gladius', measure: Measure.mass, value: MeasureValue.number(48000)),
    ],
    gameIds: const [
      GameIdDraft(EntityKind.item, 'GUN_S3', GameIdType.uuid, 'uuid-gun'),
      GameIdDraft(EntityKind.ship, 'AEGS_Gladius', GameIdType.className, 'AEGS_Gladius'),
    ],
  );
  return {
    'corpusVersion': kCorpusVersion, 'part': 'game', 'channel': 'live', 'gameVersion': version,
    'sourceRevision': 'b' * 40, 'builtAt': '2026-12-18T10:00:00Z', 'warnings': const <String>[],
    ...gamePartJson(draft, buildGameChunks(draft)),
  };
}

/// What the online half adds: a terminal, a price, a belt only miners name,
/// and one row for an item the game half doesn't have (another day's build).
Map<String, dynamic> _online({String article = 'An article.', double price = 12500}) {
  final draft = CorpusDraft(
    locations: const [
      LocationDraft(id: 'belt', name: 'Halo Belt', nameNorm: 'halo belt', kind: 'asteroid_belt', parentId: 'ST'),
    ],
    shops: const [ShopDraft(id: 'terminal-1', name: 'Admin - Lorville', locationId: 'hurston')],
    shopInventory: [
      ShopInventoryDraft(shopId: 'terminal-1', itemId: 'GUN_S3', priceBuy: price),
      const ShopInventoryDraft(shopId: 'terminal-1', itemId: 'NEXT_PATCH_GUN', priceBuy: 1),
    ],
    mineableSites: const [
      MineableSiteDraft(commodityId: 'iron', locationId: 'belt', method: SiteMethod.ship, yieldPercent: 40, note: ''),
    ],
  );
  return {
    'corpusVersion': kCorpusVersion, 'part': 'online', 'gameVersion': _version,
    'builtAt': '2026-12-18T11:00:00Z', 'textsAt': '2026-12-01T00:00:00Z',
    ...onlinePartJson(draft, [
      ChunkDraft(
          kind: 'prose', title: 'Vanduul', body: article, sourceRef: 'galactapedia:1', license: kLicenseCigText),
    ]),
  };
}

void main() {
  late Directory tmp;
  late List<String> embedded;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ava_parts');
    embedded = [];
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<List<Uint8List>> embed(List<String> texts) async {
    embedded.addAll(texts);
    return [for (final _ in texts) Float32List(kEmbeddingDimensions).buffer.asUint8List()];
  }

  Future<CorpusBuildManifest> build(Map<String, dynamic> json) =>
      writeCorpusPart(json, outDir: tmp.path, modelHash: 'm' * 64, embed: embed);

  Future<String> ask(UniverseDatabase db, String question) async {
    final repo = DriftLoreRepository(db);
    await repo.warmUp();
    final lore = AskLore(
        repository: repo, session: LoreSession(), synthesizer: TemplateLoreSynthesizer(withOpeners: false));
    return (await lore.ask(question, languageTag: 'en-US')).answer;
  }

  Future<String> answerFrom(UniverseFiles files, String question) async {
    final db = await openUniverse(files);
    try {
      return await ask(db, question);
    } finally {
      await db.close();
    }
  }

  test('each half holds its own tables, says what it is, and the two answer together', () async {
    final game = await build(_game());
    final online = await build(_online());
    expect(game.buildId, startsWith('game-live-$_version-'));
    expect((game.p4Change, game.sourceRevision), (13165946, 'b' * 40));
    expect(online.buildId, startsWith('online-'));
    expect(online.channel, isNull);
    expect(game.counts.keys, isNot(contains('shop_inventory')));
    expect(online.counts, containsPair('shop_inventory', 2));
    expect(game.counts, containsPair('game_ids', 2));
    final saved = CorpusBuildManifest.parse(File(p.join(tmp.path, 'game-live.json')).readAsStringSync());
    expect((saved.part, saved.sha256, saved.buildId), (UniversePart.game, game.sha256, game.buildId));

    final files = universeFilesAt(tmp.path)!;
    expect(await answerFrom(files, 'where can I buy a Panther Repeater?'), contains('12,500 aUEC'));
    expect(await answerFrom(files, 'where can I mine iron?'), contains('Halo Belt'));
    expect(await answerFrom(files, 'how heavy is the Gladius?'), contains('48'));
  });

  test('with no online half the game answers stand, and prices are "not yet"', () async {
    await build(_game());
    final files = universeFilesAt(tmp.path)!;
    expect(files.hasOnline, isFalse);
    expect(await answerFrom(files, 'how heavy is the Gladius?'), contains('48'));
    expect(await answerFrom(files, 'where can I buy a Panther Repeater?'),
        contains("yet: prices and mining spots aren't installed"));
    expect(await answerFrom(files, 'where can I mine iron?'), contains(" yet: prices and mining spots aren't"));
  });

  test('a price build needs no model: the article keeps its embedding; a new text asks for one', () async {
    await build(_online());
    embedded.clear();
    final again = await writeCorpusPart(_online(price: 99), outDir: tmp.path);
    expect((again.chunksEmbedded, again.chunksReused), (0, 1));
    expect(File(p.join(tmp.path, 'online.previous.sqlite')).existsSync(), isTrue);

    final before = File(p.join(tmp.path, 'online.sqlite')).readAsBytesSync();
    await expectLater(writeCorpusPart(_online(article: 'Rewritten.'), outDir: tmp.path),
        throwsA(isA<NeedsEmbeddingModel>()));
    expect(File(p.join(tmp.path, 'online.sqlite')).readAsBytesSync(), before, reason: 'nothing touched');
    await build(_online(article: 'Rewritten.'));
    expect(embedded, ['Vanduul\n\nRewritten.']);
  });

  test('a price change leaves the game half\'s text, and so its embeddings, alone', () async {
    await build(_game());
    expect(embedded, hasLength(3));
    embedded.clear();
    await build(_game(gun: 'Panther Repeater Mk II'));
    expect(embedded.single, startsWith('Panther Repeater Mk II'));
  });

  test('rows of another corpus version, or a half that misnames its channel, are refused', () async {
    await expectLater(build(_game()..['corpusVersion'] = 1), throwsStateError);
    await expectLater(build(_game()..remove('channel')), throwsStateError);
    await expectLater(build(_online()..['channel'] = 'live'), throwsStateError);
  });

  test('combined, they are the single file released apps download, with the same answers', () async {
    await build(_game());
    await build(_online());
    final manifest = await combineCorpusParts(tmp.path);
    expect(manifest.schemaVersion, UniverseDatabase.kSchemaVersion);
    expect(manifest.part, isNull);
    final json = jsonDecode(File(p.join(tmp.path, 'corpus.json')).readAsStringSync()) as Map<String, dynamic>;
    expect(json.containsKey('part'), isFalse, reason: 'exactly what apps already out read');

    final db = UniverseDatabase(NativeDatabase(File(p.join(tmp.path, 'universe.sqlite'))));
    try {
      expect((await db.corpusMeta())['chunkCount'], '4');
      expect((await db.corpusMeta())['gameVersion'], _version);
      expect(await ask(db, 'where can I buy a Panther Repeater?'), contains('12,500 aUEC'));
      expect(await ask(db, 'where can I mine iron?'), contains('Halo Belt'));
    } finally {
      await db.close();
    }
  });

  test('joining the same halves again is not a newer build: the app would offer it as an update', () async {
    final game = await build(_game());
    final online = await build(_online());
    final newer = game.dbBuiltAt.isAfter(online.dbBuiltAt) ? game.dbBuiltAt : online.dbBuiltAt;
    expect((await combineCorpusParts(tmp.path)).dbBuiltAt, newer);
    expect((await combineCorpusParts(tmp.path)).dbBuiltAt, newer);
  });

  test('an online half says when its articles and prices are from, and whether anything changed', () async {
    await build(_game());
    final first = await build(_online());
    expect(first.textsAt, isNotNull);
    expect(CorpusBuildManifest.parse(first.encode()).textsAt, first.textsAt);
    final now = p.join(tmp.path, 'online.sqlite');
    final before = p.join(tmp.path, 'online.previous.sqlite');

    await build(_online()..['builtAt'] = '2026-12-19T10:00:00Z');
    expect(sameOnlineData(now, before), isTrue, reason: 'only the build\'s own time differs');
    final moved = _online();
    (moved['shopInventory'] as List).first['priceBuy'] = 1;
    await build(moved);
    expect(sameOnlineData(now, before), isFalse);
    await build(moved..['textsAt'] = '2027-01-19T10:00:00Z');
    expect(sameOnlineData(now, before), isFalse, reason: 'or the articles would be fetched again every day');
  });

  test('the online build reads the game half back: names, uuids, places', () async {
    await build(_game());
    final game = readGamePart(p.join(tmp.path, 'game-live.sqlite'));
    expect(game.gameVersion, _version);
    expect(game.uexTargets.item('uuid-gun', 'whatever'), 'GUN_S3');
    expect(game.idsOf(EntityKind.ship), {'AEGS_Gladius'});
    expect(game.draft.locations.map((l) => l.id), ['ST', 'hurston']);

    await build(_online());
    final texts = readOnlineTexts(p.join(tmp.path, 'online.sqlite'));
    expect(texts.chunks.single.title, 'Vanduul');
    expect(texts.textsAt, DateTime.utc(2026, 12));
  });

  test('the seed survives the trip through JSON', () {
    final seed = OnlineSeed(
      gameVersion: _version,
      terminals: const {90: 'area18'},
      foundAt: const [MineableSiteDraft(commodityId: 'iron', locationId: 'hurston', method: SiteMethod.hand, note: 'n')],
      images: [ImageDraft(entityKind: EntityKind.ship, entityId: 'AEGS_Gladius', url: 'https://x/y.jpg', source: 's')],
    );
    expect(OnlineSeed.fromJson(jsonDecode(jsonEncode(const OnlineSeed(
            gameVersion: 'v', terminals: {}, foundAt: [], images: [], pricedAs: {'gargant': 'POD_B'}).toJson()))
        as Map<String, dynamic>).pricedAs, {'gargant': 'POD_B'});
    final back = OnlineSeed.fromJson(jsonDecode(jsonEncode(seed.toJson())) as Map<String, dynamic>);
    expect(back.terminals, seed.terminals);
    expect((back.foundAt.single.method, back.foundAt.single.note), (SiteMethod.hand, 'n'));
    expect(back.images.single.url, 'https://x/y.jpg');
  });

  group('expectGameVersion', () {
    test('one record from another version fails the build and is named', () {
      expectGameVersion(_version, [{'version': _version}], 'item');
      expect(
          () => expectGameVersion(_version, [
                {'version': _version},
                {'version': '4.10.2-LIVE.1', 'name': 'Old Gun'},
              ], 'item'),
          throwsA(isA<StateError>().having((e) => e.message, 'message', contains('Old Gun'))));
      expect(() => expectGameVersion(_version, [{'name': 'No version'}], 'item'), throwsStateError);
    });
  });
}
