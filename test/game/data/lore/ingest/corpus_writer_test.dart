import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/installed_data.dart';
import 'package:ava/game/data/db/universe_open.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/data/lore/ingest/corpus_writer.dart';
import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/data/lore/ingest/game_part_reader.dart';
import 'package:ava/game/data/lore/ingest/online_seed.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/domain/lore/place_guide.dart';
import 'package:ava/game/domain/usecases/ask_lore.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../../../support/tiny_corpus.dart';

void main() {
  late Directory tmp;
  late List<String> embedded;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ava_parts');
    embedded = [];
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<List<Uint8List>> embed(List<String> texts) {
    embedded.addAll(texts);
    return tinyEmbed(texts);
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
    final game = await build(tinyGame());
    final online = await build(tinyOnline());
    expect(game.buildId, startsWith('game-live-$kTinyVersion-'));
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
    await build(tinyGame());
    final files = universeFilesAt(tmp.path)!;
    expect(files.hasOnline, isFalse);
    expect(await answerFrom(files, 'how heavy is the Gladius?'), contains('48'));
    expect(await answerFrom(files, 'where can I buy a Panther Repeater?'),
        contains("yet: prices and mining spots aren't installed"));
    expect(await answerFrom(files, 'where can I mine iron?'), contains(" yet: prices and mining spots aren't"));
  });

  test('a price build needs no model: the article keeps its embedding; a new text asks for one', () async {
    await build(tinyOnline());
    embedded.clear();
    final again = await writeCorpusPart(tinyOnline(price: 99), outDir: tmp.path);
    expect((again.chunksEmbedded, again.chunksReused), (0, 1));
    expect(File(p.join(tmp.path, 'online.previous.sqlite')).existsSync(), isTrue);

    final before = File(p.join(tmp.path, 'online.sqlite')).readAsBytesSync();
    await expectLater(writeCorpusPart(tinyOnline(article: 'Rewritten.'), outDir: tmp.path),
        throwsA(isA<NeedsEmbeddingModel>()));
    expect(File(p.join(tmp.path, 'online.sqlite')).readAsBytesSync(), before, reason: 'nothing touched');
    await build(tinyOnline(article: 'Rewritten.'));
    expect(embedded, ['Vanduul\n\nRewritten.']);
  });

  test('a price change leaves the game half\'s text, and so its embeddings, alone', () async {
    await build(tinyGame());
    expect(embedded, hasLength(3));
    embedded.clear();
    await build(tinyGame(gun: 'Panther Repeater Mk II'));
    expect(embedded.single, startsWith('Panther Repeater Mk II'));
  });

  test('rows of another corpus version, or a half that misnames its channel, are refused', () async {
    await expectLater(build(tinyGame()..['corpusVersion'] = 1), throwsStateError);
    await expectLater(build(tinyGame()..remove('channel')), throwsStateError);
    await expectLater(build(tinyOnline()..['channel'] = 'live'), throwsStateError);
  });

  test('combined, they are the single file released apps download, with the same answers', () async {
    await build(tinyGame());
    await build(tinyOnline());
    final manifest = await combineCorpusParts(tmp.path);
    expect(manifest.schemaVersion, UniverseDatabase.kSchemaVersion);
    expect(manifest.part, isNull);
    final json = jsonDecode(File(p.join(tmp.path, 'corpus.json')).readAsStringSync()) as Map<String, dynamic>;
    expect(json.containsKey('part'), isFalse, reason: 'exactly what apps already out read');

    final db = UniverseDatabase(NativeDatabase(File(p.join(tmp.path, 'universe.sqlite'))));
    try {
      expect((await db.corpusMeta())['chunkCount'], '4');
      expect((await db.corpusMeta())['gameVersion'], kTinyVersion);
      expect(await ask(db, 'where can I buy a Panther Repeater?'), contains('12,500 aUEC'));
      expect(await ask(db, 'where can I mine iron?'), contains('Halo Belt'));
    } finally {
      await db.close();
    }
  });

  test('joining the same halves again is not a newer build: the app would offer it as an update', () async {
    final game = await build(tinyGame());
    final online = await build(tinyOnline());
    final newer = game.dbBuiltAt.isAfter(online.dbBuiltAt) ? game.dbBuiltAt : online.dbBuiltAt;
    expect((await combineCorpusParts(tmp.path)).dbBuiltAt, newer);
    expect((await combineCorpusParts(tmp.path)).dbBuiltAt, newer);
  });

  test('an online half says when its articles and prices are from, and whether anything changed', () async {
    await build(tinyGame());
    final first = await build(tinyOnline());
    expect(first.textsAt, isNotNull);
    expect(CorpusBuildManifest.parse(first.encode()).textsAt, first.textsAt);
    final now = p.join(tmp.path, 'online.sqlite');
    final before = p.join(tmp.path, 'online.previous.sqlite');

    await build(tinyOnline()..['builtAt'] = '2026-12-19T10:00:00Z');
    expect(sameOnlineData(now, before), isTrue, reason: 'only the build\'s own time differs');
    final moved = tinyOnline();
    (moved['shopInventory'] as List).first['priceBuy'] = 1;
    await build(moved);
    expect(sameOnlineData(now, before), isFalse);
    await build(moved..['textsAt'] = '2027-01-19T10:00:00Z');
    expect(sameOnlineData(now, before), isFalse, reason: 'or the articles would be fetched again every day');
  });

  test('place lines ride with the prices: same format, a new line publishes, the app reads it', () async {
    String guide(String line) =>
        jsonEncode({'places': [{'name': 'Hurston', 'line': line}]});
    String at(String name) => p.join(tmp.path, name);
    final bundled = PlaceGuide.fromJson(guide('The app\'s own line.'));
    Future<String> about(UniverseFiles files) async {
      final db = await openUniverse(files);
      try {
        final repo = DriftLoreRepository(db, places: bundled);
        await repo.warmUp();
        final lore = AskLore(
            repository: repo, session: LoreSession(), synthesizer: TemplateLoreSynthesizer(withOpeners: false));
        return (await lore.ask('tell me about Hurston', languageTag: 'en-US')).answer;
      } finally {
        await db.close();
      }
    }

    await build(tinyGame());
    await build(tinyOnline());
    expect(await about(universeFilesAt(tmp.path)!), contains('The app\'s own line.'),
        reason: 'data without lines: the bundled copy');

    final online = await build(tinyOnline(placeGuide: guide('A line from the data.')));
    // Apps already out only download their own format number.
    expect(online.schemaVersion, UniverseDatabase.kOnlineSchemaVersion);
    expect(sameOnlineData(at('online.sqlite'), at('online.previous.sqlite')), isFalse);
    expect(await about(universeFilesAt(tmp.path)!), contains('A line from the data.'));

    splitOnlineHalf(at('online.sqlite'), prices: at('prices.sqlite'), articles: at('articles.sqlite'));
    expect(
        await about(UniverseFiles.parts(
            game: at('game-live.sqlite'), online: at('prices.sqlite'), articles: at('articles.sqlite'))),
        contains('A line from the data.'),
        reason: 'the downloaded prices file carries them');

    await combineCorpusParts(tmp.path);
    expect(await about(UniverseFiles.single(at('universe.sqlite'))), contains('A line from the data.'));

    await build(tinyOnline(placeGuide: guide('A new line.')));
    expect(sameOnlineData(at('online.sqlite'), at('online.previous.sqlite')), isFalse,
        reason: 'an edited line alone is worth publishing');
  });

  test('split for the site: prices and articles, nothing lost, and new prices leave the articles\' file alone', () async {
    await build(tinyGame());
    String at(String name) => p.join(tmp.path, name);
    Future<String> split(Map<String, dynamic> json) async {
      await build(json);
      splitOnlineHalf(at('online.sqlite'), prices: at('prices.sqlite'), articles: at('articles.sqlite'));
      return '${sha256.convert(File(at('articles.sqlite')).readAsBytesSync())}';
    }

    final articles = await split(tinyOnline());
    final files = UniverseFiles.parts(
        game: at('game-live.sqlite'), online: at('prices.sqlite'), articles: at('articles.sqlite'));
    expect(await answerFrom(files, 'where can I buy a Panther Repeater?'), contains('12,500 aUEC'));
    Future<(String?, int)> texts(UniverseFiles files) async {
      final db = await openUniverse(files);
      try {
        final n = (await db.customSelect('SELECT id FROM lore_chunks').get()).length;
        return ((await db.corpusMeta())['chunkCount'], n);
      } finally {
        await db.close();
      }
    }

    expect(await texts(files), ('4', 4));
    expect(await texts(files.replacing(DataFile.online, at('online.sqlite'))), ('4', 4),
        reason: 'an online half with its own articles doesn\'t get them twice');
    expect(await texts(UniverseFiles.parts(game: files.game!, articles: files.articles)), ('4', 4));

    expect(await split(tinyOnline(price: 99)), articles);
    expect(await split(tinyOnline(article: 'Rewritten.')), isNot(articles));
  });

  test('the online build reads the game half back: names, uuids, places', () async {
    await build(tinyGame());
    final game = readGamePart(p.join(tmp.path, 'game-live.sqlite'));
    expect(game.gameVersion, kTinyVersion);
    expect(game.uexTargets.item('uuid-gun', 'whatever'), 'GUN_S3');
    expect(game.idsOf(EntityKind.ship), {'AEGS_Gladius'});
    expect(game.draft.locations.map((l) => l.id), ['ST', 'hurston']);

    await build(tinyOnline());
    final texts = readOnlineTexts(p.join(tmp.path, 'online.sqlite'));
    expect(texts.chunks.single.title, 'Vanduul');
    expect(texts.textsAt, DateTime.utc(2026, 12));
  });

  test('how much of each field a game half has, by kind: what the gate compares with the last one', () async {
    await build(tinyGame());
    final fill = readFieldFill(p.join(tmp.path, 'game-live.sqlite'));
    expect(fill['weaponGun.size'], (filled: 1, rows: 1));
    expect(fill['weaponGun.grade'], (filled: 0, rows: 1));
    expect(fill['weaponGun.uuid'], (filled: 1, rows: 1));
    expect(fill['ship.role'], (filled: 1, rows: 1));
    expect(fill['ship.career'], (filled: 0, rows: 1));
    expect(fill['ship.mass'], (filled: 1, rows: 1));
  });

  test('the seed survives the trip through JSON', () {
    final seed = OnlineSeed(
      gameVersion: kTinyVersion,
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
      expectGameVersion(kTinyVersion, [{'version': kTinyVersion}], 'item');
      expect(
          () => expectGameVersion(kTinyVersion, [
                {'version': kTinyVersion},
                {'version': '4.10.2-LIVE.1', 'name': 'Old Gun'},
              ], 'item'),
          throwsA(isA<StateError>().having((e) => e.message, 'message', contains('Old Gun'))));
      expect(() => expectGameVersion(kTinyVersion, [{'name': 'No version'}], 'item'), throwsStateError);
    });
  });
}
