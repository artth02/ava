import 'package:ava/game/presentation/screens/sdk_notice.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers at once: a widget test can't wait for the real asset bundle.
class _Bundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => throw UnimplementedError(key);

  @override
  Future<String> loadString(String key, {bool cache = true}) async => 'text of $key';
}

void main() {
  test('CIG\'s licence and notice ship with the app', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final asset in kSdkNoticeAssets) {
      expect(await rootBundle.loadString(asset), contains('Cloud Imperium Games'), reason: asset);
    }
  });

  testWidgets('says A.V.A is independent and opens the licence', (tester) async {
    await tester.pumpWidget(DefaultAssetBundle(
      bundle: _Bundle(),
      child: const MaterialApp(
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(body: SdkNotice()),
      ),
    ));

    expect(find.textContaining('neither endorsed nor supported'), findsOneWidget);
    await tester.tap(find.text('Star Citizen SDK licence and notices'));
    await tester.pumpAndSettle();
    expect(find.textContaining('text of ${kSdkNoticeAssets.last}'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });
}
