import 'dart:io';

import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_open.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/lore_providers.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/app_support_dir.dart';
import '../support/split_universe.dart';

/// The app's own path from its data folder to an answer, with the two halves
/// installed. `AVA_LORE_DB` (a build folder) runs it on the real ones.
void main() {
  late Directory support;
  late Directory universe;

  setUp(() {
    support = Directory.systemTemp.createTempSync('ava_halves');
    addTearDown(() => support.deleteSync(recursive: true));
    universe = Directory(p.join(support.path, 'universe'))..createSync();
    mockAppSupportDir(support);
    SharedPreferences.setMockInitialValues({});
  });

  Future<T> withApp<T>(Future<T> Function(ProviderContainer) run) async {
    final c = ProviderContainer(overrides: [
      settingsStoreProvider.overrideWithValue(await SettingsStore.open()),
      textEmbedderProvider.overrideWith((ref) async => null),
      llmFilesInstalledProvider.overrideWith((ref) async => false),
    ]);
    try {
      return await run(c);
    } finally {
      await (await c.read(universeDbProvider.future))?.close();
      c.dispose();
    }
  }

  Future<String> ask(ProviderContainer c, String question) async =>
      (await (await c.read(askLoreProvider.future))!.ask(question, languageTag: 'en-US')).answer;

  Future<UniverseFiles> fixture() async {
    final whole = p.join(support.path, 'whole.sqlite');
    final db = UniverseDatabase(NativeDatabase(File(whole)));
    await db.into(db.items).insert(ItemsCompanion.insert(
        id: 'GUN', name: 'Panther Repeater', nameNorm: 'panther repeater', family: 'K:WeaponGun:LaserRepeater',
        kind: ItemKind.weaponGun.name, type: 'WeaponGun', description: ''));
    await db.into(db.shops).insert(ShopsCompanion.insert(id: 'terminal-1', name: 'Center Mass'));
    await db.into(db.shopInventory).insert(
        ShopInventoryCompanion.insert(shopId: 'terminal-1', itemId: 'GUN', priceBuy: const Value(12500)));
    await db.close();
    return splitUniverse(whole, universe);
  }

  test('both halves installed: the app opens them and answers with a price', () async {
    await fixture();
    await withApp((c) async {
      expect(await ask(c, 'where can I buy a Panther Repeater?'), contains('12,500 aUEC'));
      expect((await c.read(universeDbProvider.future))!.onlineAttached, isTrue);
    });
  });

  test('the game half alone: the app still answers, and has no prices yet', () async {
    final files = await fixture();
    File(files.online!).deleteSync();
    await withApp((c) async {
      expect(await ask(c, 'where can I buy a Panther Repeater?'), contains(" yet: prices and mining spots aren't"));
    });
  });

  final real = Platform.environment['AVA_LORE_DB'];
  test('the built halves, installed: the app answers from them and changes neither', () async {
    final files = copyUniverse(universeFilesAt(real!)!, universe);
    final before = [for (final f in [files.game!, files.online!]) File(f).lastModifiedSync()];
    await withApp((c) async {
      for (final (question, part) in [
        ('where can I buy a Gladius?', 'aUEC'),
        ('where can I mine iron?', 'mined'),
        ('how fast is the Gladius?', 'm/s'),
        ('what blueprints need Hadanite?', 'blueprint'),
        ('where can I buy a fire extinguisher?', 'aUEC'),
      ]) {
        final answer = await ask(c, question);
        printOnFailure('$question -> $answer');
        // ignore: avoid_print
        print('$question\n  -> $answer');
        expect(answer, contains(part));
      }
    });
    expect([for (final f in [files.game!, files.online!]) File(f).lastModifiedSync()], before);
  }, skip: real == null ? 'set AVA_LORE_DB to a build folder to run on the real halves' : false);
}
