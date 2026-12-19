import 'dart:io';
import 'dart:typed_data';

import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/data/lore/corpus_update.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/presentation/screens/lore_config_view.dart';
import 'package:ava/presentation/providers/lore_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

/// A corpus file whose SQLite header says it was built with [schema] — the
/// only thing the app reads before deciding whether to open it.
void _placeCorpus(Directory appSupport, int schema) {
  final header = Uint8List(100)..setAll(0, 'SQLite format 3\u0000'.codeUnits);
  ByteData.sublistView(header).setInt32(60, schema, Endian.big);
  File(universeDbPath(appSupport.path))
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(header);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pumpAndSettle();
  }
}

/// The card with the data installed and the update check standing at [status].
class _Fixed extends CorpusUpdateController {
  _Fixed(this.status);
  final CorpusUpdateStatus status;
  int checks = 0;
  int installs = 0;

  @override
  CorpusUpdateStatus build() => status;

  @override
  Future<void> check() async => checks++;

  @override
  Future<void> install() async => installs++;
}

const _installed = {'gameVersion': '4.10.3-LIVE.13165946', 'chunkCount': '6099'};

CorpusBuildManifest _manifest(String gameVersion) => CorpusBuildManifest(
      corpusVersion: 11,
      schemaVersion: UniverseDatabase.kSchemaVersion,
      gameVersion: gameVersion,
      sourceBuiltAt: DateTime.utc(2026, 12, 19),
      dbBuiltAt: DateTime.utc(2026, 12, 19),
      embeddingModel: 'test',
      counts: const {},
      bytes: 48000000,
      sha256: '0' * 64,
      chunksEmbedded: 0,
      chunksReused: 0,
    );

Future<(AppHarness, _Fixed)> _card(WidgetTester tester, CorpusUpdateStatus status) async {
  final controller = _Fixed(status);
  final app = await AppHarness.pump(tester, const LoreConfigView(), settle: false, overrides: [
    corpusMetaProvider.overrideWith((ref) async => _installed),
    corpusUpdateProvider.overrideWith(() => controller),
  ]);
  // Not pumpAndSettle: a progress bar or the database never settles.
  await tester.pump(const Duration(milliseconds: 100));
  return (app, controller);
}

void main() {
  testWidgets('installed: the version once, its entries, questions to try and one button', (tester) async {
    final (_, controller) = await _card(tester, const CorpusUpdateIdle());

    expect(find.text('Game data for Star Citizen 4.10.3'), findsOneWidget);
    expect(find.text('6,099 entries'), findsOneWidget);
    expect(find.text('Where can I mine iron?'), findsOneWidget);
    expect(find.textContaining('13165946'), findsNothing);
    await tester.tap(find.text('Check for updates'));
    expect(controller.checks, 1);
  });

  testWidgets('up to date says so beside the entries', (tester) async {
    await _card(tester,
        CorpusUpdateChecked(CorpusUpToDate(_manifest('4.10.3-LIVE.13165946'))));

    expect(find.text('Up to date · 6,099 entries'), findsOneWidget);
  });

  testWidgets('an update names both versions and its size, and Download installs', (tester) async {
    final (_, controller) = await _card(tester,
        CorpusUpdateChecked(CorpusUpdateAvailable(_manifest('4.11.0-LIVE.14000000'))));

    expect(find.text('Star Citizen 4.11.0 data is available'), findsOneWidget);
    expect(find.text('You have 4.10.3 · 48 MB download'), findsOneWidget);
    expect(find.text('Check for updates'), findsNothing);
    await tester.tap(find.text('Download'));
    expect(controller.installs, 1);
  });

  testWidgets('a corrected build of the same version is not called a new one', (tester) async {
    await _card(tester,
        CorpusUpdateChecked(CorpusUpdateAvailable(_manifest('4.10.3-LIVE.13200000'))));

    expect(find.text('Newer data for Star Citizen 4.10.3 is available'), findsOneWidget);
  });

  testWidgets('downloading shows the percent and no button', (tester) async {
    await _card(tester, const CorpusUpdateDownloading(62, 100, '4.11.0-LIVE.14000000'));

    expect(find.text('Downloading Star Citizen 4.11.0 data'), findsOneWidget);
    expect(find.text('62%'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('a failure gives its reason and can be tried again', (tester) async {
    final (_, controller) = await _card(tester, const CorpusUpdateFailed('no connection'));

    expect(find.text("Couldn't update"), findsOneWidget);
    expect(find.text('no connection'), findsOneWidget);
    await tester.tap(find.text('Check for updates'));
    expect(controller.checks, 1);
  });

  testWidgets('"Restore previous version" sits in the menu, only with a previous file', (tester) async {
    final (app, _) = await _card(tester, const CorpusUpdateIdle());
    expect(find.byIcon(Icons.more_vert), findsNothing);

    File('${File(universeDbPath(app.tmp.path)).parent.path}/universe.previous.sqlite')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync([0]);
    app.container.invalidate(corpusUpdaterProvider);
    await _settle(tester);
    expect(find.text('Restore previous version'), findsNothing);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Restore previous version'), findsOneWidget);
  });

  test('versions are shortened, a test channel stays named', () {
    expect(shortGameVersion('4.10.3-LIVE.13165946'), '4.10.3');
    expect(shortGameVersion('4.11.0-PTU.1'), '4.11.0 PTU');
    expect(shortGameVersion('4.10.3'), '4.10.3');
  });

  testWidgets('no corpus placed: "No game data yet"', (tester) async {
    await AppHarness.pump(tester, const LoreConfigView(), settle: false);
    await tester.pumpAndSettle();

    expect(find.text('No game data yet'), findsOneWidget);
  });

  testWidgets('a corpus built by an older app shows "outdated" and is never opened — '
      'the old v3 corpus crashed on open before', (tester) async {
    final app = await AppHarness.pump(tester, const LoreConfigView(), settle: false);
    _placeCorpus(app.tmp, UniverseDatabase.kSchemaVersion - 1);
    app.container.invalidate(corpusStateProvider);
    await _settle(tester);

    expect(find.textContaining('from a different A.V.A version'), findsOneWidget);
    expect(app.container.read(corpusStateProvider).value, CorpusState.outdated);
    app.container.read(universeDbProvider); // start it, then let it finish
    await _settle(tester);
    final db = app.container.read(universeDbProvider);
    expect(db, isA<AsyncData<UniverseDatabase?>>(), reason: 'resolved, not still loading');
    expect(db.value, isNull);
  });
}
