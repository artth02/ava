import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/data/lore/corpus_update.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:ava/presentation/providers/game_data_providers.dart';
import 'package:ava/presentation/providers/lore_providers.dart';
import 'package:ava/presentation/screens/tactical/chat_view.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

import '../support/app_harness.dart';

/// Enough of a database for the app to call it ready: its SQLite header says
/// it was built with the app's schema. Two megabytes, so progress shows.
final Uint8List _db = () {
  final bytes = Uint8List(2000000)..setAll(0, 'SQLite format 3\u0000'.codeUnits);
  ByteData.sublistView(bytes).setInt32(60, UniverseDatabase.kSchemaVersion, Endian.big);
  return bytes;
}();

CorpusBuildManifest _manifest({int schema = UniverseDatabase.kSchemaVersion}) => CorpusBuildManifest(
      corpusVersion: 10,
      schemaVersion: schema,
      gameVersion: '4.10.3-LIVE.13165946',
      sourceBuiltAt: DateTime.utc(2026, 12, 18),
      dbBuiltAt: DateTime.utc(2026, 12, 18, 2),
      embeddingModel: 'm',
      counts: const {'ships': 299},
      bytes: _db.length,
      sha256: sha256.convert(_db).toString(),
      chunksEmbedded: 1,
      chunksReused: 0,
    );

/// The chat over the real providers, with [site] standing in for the product
/// site. Nothing is installed.
Future<AppHarness> _pump(WidgetTester tester, http.Client site, {Map<String, Object> prefs = const {}}) async {
  final app = await AppHarness.pump(
    tester,
    const ChatView(),
    prefs: prefs,
    settle: false,
    size: const Size(900, 700),
    overrides: [
      corpusUpdaterProvider.overrideWith((ref) async => CorpusUpdater(
            universeDir: p.dirname(universeDbPath(ref.read(_root))),
            appSchemaVersion: UniverseDatabase.kSchemaVersion,
            client: site,
          )),
    ],
  );
  app.container.read(_root.notifier).state = app.tmp.path;
  return app;
}

/// The harness's app-support folder, known only once it is mounted.
final _root = NotifierProvider<_Root, String>(_Root.new);

class _Root extends Notifier<String> {
  @override
  String build() => throw StateError('set after mounting');
}

/// Lets real file I/O finish and redraws.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _ask(WidgetTester tester, AppHarness app) async {
  app.container
      .read(chatLogProvider.notifier)
      .add(LoreUnavailableNote(app.container.read(gameDataAvailabilityProvider)));
  await _settle(tester);
}

const _missing = "I don't have the game data yet, so I can't answer questions.";

void main() {
  testWidgets('no game data: one press gets it, with progress, then "ask me again"', (tester) async {
    final body = StreamController<List<int>>();
    final app = await _pump(
      tester,
      MockClient.streaming((req, _) async => req.url.path.endsWith('corpus.json')
          ? http.StreamedResponse(Stream.value(_manifest().encode().codeUnits), 200)
          : http.StreamedResponse(body.stream, 200)),
    );
    await _ask(tester, app);
    expect(find.text(_missing), findsOneWidget);

    await tester.tap(find.text('GET THE GAME DATA'));
    await _settle(tester);
    body.add(Uint8List.sublistView(_db, 0, 1000000));
    await _settle(tester);
    expect(find.text('Getting the game data: 1 of 2 MB.'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('GET THE GAME DATA'), findsNothing, reason: 'already on its way');

    body.add(Uint8List.sublistView(_db, 1000000));
    unawaited(body.close());
    await _settle(tester);
    expect(find.text('I can answer questions now. Ask me again.'), findsOneWidget);
    expect(File(universeDbPath(app.tmp.path)).lengthSync(), _db.length);
  });

  testWidgets('nothing published: says so, and can be tried again', (tester) async {
    var published = false;
    final app = await _pump(
      tester,
      MockClient((req) async {
        if (!published) return http.Response('', 404);
        return req.url.path.endsWith('corpus.json')
            ? http.Response(_manifest().encode(), 200)
            : http.Response.bytes(_db, 200);
      }),
    );
    await _ask(tester, app);
    await tester.tap(find.text('GET THE GAME DATA'));
    await _settle(tester);
    expect(find.text("I don't have the game data yet. I couldn't get it: no game data is published yet."),
        findsOneWidget);

    published = true;
    await tester.tap(find.text('TRY AGAIN'));
    await _settle(tester);
    expect(find.text('I can answer questions now. Ask me again.'), findsOneWidget);
  });

  testWidgets('offline: says to check the connection, without the raw error', (tester) async {
    final app = await _pump(tester, MockClient((_) async => throw http.ClientException('Failed host lookup')));
    await _ask(tester, app);
    await tester.tap(find.text('GET THE GAME DATA'));
    await _settle(tester);
    expect(find.textContaining('check your internet connection'), findsOneWidget);
    expect(find.textContaining('Failed host lookup'), findsNothing);
  });

  testWidgets('a download that breaks off leaves nothing and can be tried again', (tester) async {
    final app = await _pump(
      tester,
      MockClient((req) async => req.url.path.endsWith('corpus.json')
          ? http.Response(_manifest().encode(), 200)
          : http.Response.bytes(Uint8List.sublistView(_db, 0, 500), 200)),
    );
    await _ask(tester, app);
    await tester.tap(find.text('GET THE GAME DATA'));
    await _settle(tester);
    expect(find.textContaining("the download didn't finish"), findsOneWidget);
    expect(find.text('TRY AGAIN'), findsOneWidget);
    expect(File(universeDbPath(app.tmp.path)).existsSync(), isFalse);
  });

  testWidgets('data for a newer app: no button, there is nothing to press', (tester) async {
    final app = await _pump(
        tester,
        MockClient((_) async =>
            http.Response(_manifest(schema: UniverseDatabase.kSchemaVersion + 1).encode(), 200)));
    await _ask(tester, app);
    await tester.tap(find.text('GET THE GAME DATA'));
    await _settle(tester);
    expect(find.text('The game data needs a newer A.V.A. Update A.V.A first.'), findsOneWidget);
    expect(find.text('TRY AGAIN'), findsNothing);
  });

  testWidgets('lore off: "Turn on" does, then what is still missing', (tester) async {
    final app = await _pump(tester, MockClient((_) async => http.Response('', 404)));
    await app.container.read(loreEnabledProvider.notifier).set(false);
    app.container.read(chatLogProvider.notifier).add(NeedsCallWordNote());
    await _settle(tester);
    expect(find.textContaining('Lore is off, so I only take commands.'), findsOneWidget);

    await tester.tap(find.text('TURN ON'));
    await _settle(tester);
    expect(app.container.read(loreEnabledProvider), isTrue);
    expect((await app.reopenSettings()).loreEnabled, isTrue, reason: 'kept after a restart');
    expect(find.text(_missing), findsOneWidget);
    expect(find.text('GET THE GAME DATA'), findsOneWidget);
  });

  testWidgets('only the newest note is live; an older one keeps its words', (tester) async {
    final app = await _pump(tester, MockClient((_) async => http.Response('', 404)));
    app.container.read(chatLogProvider.notifier).add(LoreUnavailableNote(const LoreOff()));
    await _ask(tester, app);
    expect(find.text("Lore is off, so I can't answer questions."), findsOneWidget);
    expect(find.text('TURN ON'), findsNothing);
    expect(find.text('GET THE GAME DATA'), findsOneWidget);
  });
}
