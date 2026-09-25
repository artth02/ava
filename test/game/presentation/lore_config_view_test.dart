import 'dart:io';
import 'dart:typed_data';

import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/presentation/screens/lore_config_view.dart';
import 'package:ava/presentation/providers/lore_providers.dart';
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

void main() {
  testWidgets('no corpus placed: "No corpus installed."', (tester) async {
    await AppHarness.pump(tester, const LoreConfigView(), settle: false);
    await tester.pumpAndSettle();

    expect(find.text('No corpus installed.'), findsOneWidget);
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
