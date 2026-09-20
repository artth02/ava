import 'dart:io';

import 'package:ava/core/logging/console_log.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/core/actionmaps_locator.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show CachingAssetBundle, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_support_dir.dart';

/// A running app screen under test: the real providers over an in-memory settings
/// store, inside the real theme and localisations. Only the OS-facing edges are
/// faked (pass those as [overrides]).
class AppHarness {
  AppHarness._(this.container, this.log, this.tmp);

  final ProviderContainer container;
  final ConsoleLog log;

  /// Scratch folder standing in for the app-support directory (and for any
  /// files the test wants the app to find).
  final Directory tmp;

  bool logged(String fragment) =>
      log.history.any((e) => e.message.contains(fragment));

  /// Settings as persisted right now — what a restarted app would read.
  Future<SettingsStore> reopenSettings() => SettingsStore.open();

  /// Mounts [home] and lets the first frames settle.
  static Future<AppHarness> pump(
    WidgetTester tester,
    Widget home, {
    Map<String, Object> prefs = const {},
    List<ActionmapsFile> discovered = const [],

    /// Replaces the scan for installed `actionmaps.xml` files (default: finds
    /// [discovered]) — never the real machine.
    Future<List<ActionmapsFile>> Function()? scan,
    List<Override> overrides = const [],
    Size size = const Size(1000, 2600),
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // rootBundle caches the *futures* of assets it has read. One created in an
    // earlier test belongs to that test's dead fake-async zone, and awaiting it
    // here never resumes — start every test with an empty cache.
    final bundle = rootBundle;
    if (bundle is CachingAssetBundle) bundle.clear();

    final tmp = Directory.systemTemp.createTempSync('ava_ui_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    mockAppSupportDir(tmp);

    SharedPreferences.setMockInitialValues(prefs);
    final store = await SettingsStore.open();
    final log = ConsoleLog();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        settingsStoreProvider.overrideWithValue(store),
        consoleLogProvider.overrideWithValue(log),
        discoveredActionmapsProvider
            .overrideWith((ref) => scan != null ? scan() : Future.value(discovered)),
        ...overrides,
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AvaTheme.build(),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(body: home),
      ),
    ));
    final container =
        ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
    final app = AppHarness._(container, log, tmp);
    if (settle) await app.settle(tester);
    return app;
  }

  /// Waits until the keymap has finished (re)loading and stayed that way. The
  /// app's file and asset reads are real I/O, so time must pass on the real clock
  /// *and* frames must be pumped (providers started by the widget tree run in
  /// its fake zone, which only advances when pumped) — blocking on a provider's
  /// future instead would deadlock. A settled keymap can still trigger one more
  /// reload (a setting it depends on changed), hence "stayed that way".
  Future<void> settle(WidgetTester tester) async {
    var stable = 0;
    for (var i = 0; i < 300; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pumpAndSettle();
      final busy = container.read(runtimeProvider).isLoading ||
          container.read(activeActionmapsPathProvider).isLoading;
      stable = busy ? 0 : stable + 1;
      if (stable >= 3) return;
    }
    throw StateError('the keymap did not finish loading');
  }
}
