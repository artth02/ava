import 'dart:async';
import 'dart:io';

import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/installed_data.dart';
import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/data/lore/sync/corpus_sync.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:ava/presentation/providers/game_data_providers.dart';
import 'package:ava/presentation/providers/lore_providers.dart';
import 'package:ava/presentation/screens/tactical/chat_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';

import '../support/app_harness.dart';
import '../support/tiny_corpus.dart';

/// The chat over the real providers, with [site] standing in for the product
/// site. Nothing is installed.
Future<AppHarness> _pump(WidgetTester tester, FakeSite site, {Map<String, Object> prefs = const {}}) =>
    AppHarness.pump(
      tester,
      const ChatView(),
      prefs: prefs,
      settle: false,
      size: const Size(900, 700),
      overrides: [
        textEmbedderProvider.overrideWith((ref) async => null),
        corpusSyncProvider.overrideWith((ref) async => CorpusSync(
            appSupportDir: (await getApplicationSupportDirectory()).path,
            client: site.client,
            bundledDir: 'nowhere',
            checkData: (_, _) async => null)),
      ],
    );

FakeSite _site() {
  final dir = Directory.systemTemp.createTempSync('ava_site');
  addTearDown(() => dir.deleteSync(recursive: true));
  return FakeSite(dir);
}

Future<void> _publish(WidgetTester tester, FakeSite site, {int? schema}) => tester.runAsync(() async {
      await site.publish(tinyGame(), schema: schema);
      await site.publish(tinyOnline());
    });

/// Lets real file I/O finish and redraws.
/// [until]: until that shows.
Future<void> _settle(WidgetTester tester, {Finder? until}) async {
  for (var i = 0; i < (until == null ? 20 : 400); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 100));
    if (until != null && until.evaluate().isNotEmpty) return;
  }
  if (until != null) expect(until, findsOneWidget);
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
    final site = _site();
    await _publish(tester, site);
    final arrived = Completer<void>();
    site.hold = arrived.future;
    final app = await _pump(tester, site);
    await _ask(tester, app);
    expect(find.text(_missing), findsOneWidget);

    await tester.tap(find.text('GET THE GAME DATA'));
    await _settle(tester);
    expect(find.textContaining("MB. I'll answer as soon as it's in."), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('GET THE GAME DATA'), findsNothing, reason: 'already on its way');

    arrived.complete();
    await _settle(tester, until: find.text('I can answer questions now. Ask me again.'));
    expect(InstalledData.read(universeDir(app.tmp.path)).current, hasLength(3));
  });

  testWidgets('nothing published: says so, and can be tried again', (tester) async {
    final site = _site();
    final app = await _pump(tester, site);
    await _ask(tester, app);
    await tester.tap(find.text('GET THE GAME DATA'));
    await _settle(tester);
    expect(find.text("I don't have the game data yet. I couldn't get it: no game data is published yet."),
        findsOneWidget);

    await _publish(tester, site);
    await tester.tap(find.text('TRY AGAIN'));
    await _settle(tester, until: find.text('I can answer questions now. Ask me again.'));
  });

  testWidgets('a new game version is one line, with what it added', (tester) async {
    final app = await _pump(tester, _site());
    final chat = app.container.read(chatLogProvider.notifier);
    chat.add(GameDataUpdatedNote(gameVersion: '4.11.0-LIVE.14000000', ships: 7, items: 407, blueprints: 1));
    chat.add(GameDataUpdatedNote(gameVersion: '4.11.1-LIVE.14100000', ships: 0, items: 0, blueprints: 0));
    await _settle(tester);
    expect(find.text('Game data updated to 4.11.0: 7 new ships, 407 new items and 1 new blueprint.'), findsOneWidget);
    expect(find.text('Game data updated to 4.11.1.'), findsOneWidget);
  });

  testWidgets('offline: says to check the connection, without the raw error', (tester) async {
    final app = await _pump(tester, _site()..offline = true);
    await _ask(tester, app);
    await tester.tap(find.text('GET THE GAME DATA'));
    await _settle(tester);
    expect(find.textContaining('check your internet connection'), findsOneWidget);
    expect(find.textContaining('Failed host lookup'), findsNothing);
  });

  testWidgets('a download that breaks off leaves nothing and can be tried again', (tester) async {
    final site = _site()..cutAfter = 500;
    await _publish(tester, site);
    final app = await _pump(tester, site);
    await _ask(tester, app);
    await tester.tap(find.text('GET THE GAME DATA'));
    await _settle(tester);
    expect(find.textContaining("I couldn't get it: "), findsOneWidget);
    expect(find.text('TRY AGAIN'), findsOneWidget);
    expect(InstalledData.read(universeDir(app.tmp.path)).current, isEmpty);
  });

  testWidgets('data for a newer app: no button, there is nothing to press', (tester) async {
    final site = _site();
    await _publish(tester, site, schema: UniverseDatabase.kGameSchemaVersion + 1);
    final app = await _pump(tester, site);
    await _ask(tester, app);
    await tester.tap(find.text('GET THE GAME DATA'));
    await _settle(tester);
    expect(find.text('The game data needs a newer A.V.A. Update A.V.A first.'), findsOneWidget);
    expect(find.text('TRY AGAIN'), findsNothing);
  });

  testWidgets('lore off: "Turn on" does, then what is still missing', (tester) async {
    final app = await _pump(tester, _site());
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
    final app = await _pump(tester, _site());
    app.container.read(chatLogProvider.notifier).add(LoreUnavailableNote(const LoreOff()));
    await _ask(tester, app);
    expect(find.text("Lore is off, so I can't answer questions."), findsOneWidget);
    expect(find.text('TURN ON'), findsNothing);
    expect(find.text('GET THE GAME DATA'), findsOneWidget);
  });
}
