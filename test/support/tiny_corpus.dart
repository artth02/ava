/// The smallest game data that answers something, as stage 1 hands it to the
/// builder, and a stand-in for the product site that serves it.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ava/game/data/lore/ingest/chunk_builder.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/data/lore/ingest/corpus_manifest.dart';
import 'package:ava/game/data/lore/ingest/corpus_writer.dart';
import 'package:ava/game/data/lore/ingest/draft_json.dart';
import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/data/lore/ingest/site_index.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

const kTinyVersion = '4.10.3-LIVE.13165946';

Future<List<Uint8List>> tinyEmbed(List<String> texts) async =>
    [for (final _ in texts) Float32List(kEmbeddingDimensions).buffer.asUint8List()];

/// One ship, one gun, one ore, one planet.
Map<String, dynamic> tinyGame({String gun = 'Panther Repeater', String version = kTinyVersion}) {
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
Map<String, dynamic> tinyOnline({String article = 'An article.', double price = 12500, String? placeGuide}) {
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
    'corpusVersion': kCorpusVersion, 'part': 'online', 'gameVersion': kTinyVersion,
    'builtAt': '2026-12-18T11:00:00Z', 'textsAt': '2026-12-01T00:00:00Z',
    'placeGuide': ?placeGuide,
    ...onlinePartJson(draft, [
      ChunkDraft(
          kind: 'prose', title: 'Vanduul', body: article, sourceRef: 'galactapedia:1', license: kLicenseCigText),
    ]),
  };
}

/// The product site's `data/` folder, answered from memory: an index with an
/// ETag, files that can be asked for in part, and what can go wrong.
class FakeSite {
  FakeSite(this._work);

  final Directory _work;
  final _files = <String, Uint8List>{};
  final _entries = <DataFile, SiteEntry>{};
  var _index = '{}';
  var _edition = 0;

  /// Every request, newest last: "index.json", "files/… bytes=100-".
  final requests = <String>[];

  /// Nothing answers.
  bool offline = false;

  /// The connection drops after this many bytes of each file.
  int? cutAfter;

  /// Files come whole even when a part is asked for.
  bool ignoresRange = false;

  /// The bytes sent for a file, when not its own.
  Uint8List Function(Uint8List)? tamper;

  /// Held back until completed, when set.
  Future<void>? hold;

  late final http.Client client = MockClient.streaming(_answer);

  /// Builds [json] (`tinyGame`, `tinyOnline`) and puts it on the site in place
  /// of the last of its kind. [broken] changes the database before it is
  /// published, hashes and all: a bad build that got past the gate.
  Future<CorpusBuildManifest> publish(Map<String, dynamic> json,
      {void Function(File database)? broken, int? schema}) async {
    final built = await writeCorpusPart(json, outDir: _work.path, modelHash: 'm' * 64, embed: tinyEmbed);
    final dir = Directory(p.join(_work.path, 'site'))..createSync();
    if (json['part'] == 'game') {
      final copy = File(p.join(_work.path, 'game-live.sqlite')).copySync(p.join(dir.path, 'game.sqlite'));
      broken?.call(copy);
      _serve(DataFile.game, copy, built, schema);
    } else {
      final prices = File(p.join(dir.path, 'prices.sqlite')), articles = File(p.join(dir.path, 'articles.sqlite'));
      splitOnlineHalf(p.join(_work.path, 'online.sqlite'), prices: prices.path, articles: articles.path);
      broken?.call(prices);
      _serve(DataFile.online, prices, built, schema);
      _serve(DataFile.articles, articles, built, schema);
    }
    _edition++;
    _index = jsonEncode(siteIndex([for (final kind in DataFile.values) ?_entries[kind]], generatedAt: DateTime.now()));
    return built;
  }

  void _serve(DataFile kind, File database, CorpusBuildManifest built, int? schema) {
    final bytes = database.readAsBytesSync();
    final packed = Uint8List.fromList(gzip.encode(bytes));
    final hash = '${sha256.convert(packed)}';
    final path = siteFilePath(hash);
    _files[path] = packed;
    _entries[kind] = (
      kind: kind,
      build: schema == null ? built : CorpusBuildManifest.fromJson({...built.toJson(), 'schemaVersion': schema}),
      file: (path: path, sha256: hash, bytes: packed.length),
      database: (sha256: '${sha256.convert(bytes)}', bytes: bytes.length),
    );
  }

  /// The whole download of a kind, compressed.
  int sizeOf(DataFile kind) => _entries[kind]!.file.bytes;

  /// Serves [body] as the index.
  void misanswerIndex(String body) {
    _edition++;
    _index = body;
  }

  Future<http.StreamedResponse> _answer(http.BaseRequest request, http.ByteStream _) async {
    final path = request.url.pathSegments.skipWhile((s) => s != 'data').skip(1).join('/');
    final range = request.headers['Range'];
    requests.add([path, ?range].join(' '));
    if (offline) throw http.ClientException('Failed host lookup');
    if (path == 'index.json') {
      final etag = '"$_edition"';
      if (_edition == 0) return http.StreamedResponse(const Stream.empty(), 404);
      if (request.headers['If-None-Match'] == etag) return http.StreamedResponse(const Stream.empty(), 304);
      return http.StreamedResponse(Stream.value(utf8.encode(_index)), 200, headers: {'etag': etag});
    }
    final own = _files[path];
    if (own == null) return http.StreamedResponse(const Stream.empty(), 404);
    final all = tamper?.call(own) ?? own;
    final from = range == null || ignoresRange ? 0 : int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!);
    Stream<List<int>> body() async* {
      final rest = Uint8List.sublistView(all, from);
      final cut = cutAfter;
      if (hold case final hold?) {
        yield Uint8List.sublistView(rest, 0, rest.length ~/ 2);
        await hold;
        yield Uint8List.sublistView(rest, rest.length ~/ 2);
      } else if (cut != null && cut < rest.length) {
        yield Uint8List.sublistView(rest, 0, cut);
        throw http.ClientException('Connection closed while receiving data');
      } else {
        yield rest;
      }
    }

    return http.StreamedResponse(body(), from > 0 ? 206 : 200,
        headers: {if (from > 0) 'content-range': 'bytes $from-${all.length - 1}/${all.length}'});
  }
}
