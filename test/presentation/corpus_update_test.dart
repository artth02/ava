import 'dart:async';
import 'dart:io';

import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/data/lore/sync/corpus_sync.dart';
import 'package:ava/game/data/profile/pilot_database.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:ava/presentation/providers/corpus_update_providers.dart';
import 'package:ava/presentation/providers/game_data_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/lore_providers.dart';
import 'package:ava/presentation/providers/profile_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import '../support/app_support_dir.dart';
import '../support/tiny_corpus.dart';

/// Game data coming in by itself while A.V.A runs: the real providers, over a
/// stand-in for the product site.
void main() {
  late Directory tmp;
  late FakeSite site;
  late ConsoleLog log;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ava_auto');
    addTearDown(() => tmp.deleteSync(recursive: true));
    mockAppSupportDir(tmp);
    site = FakeSite(Directory(p.join(tmp.path, 'builds'))..createSync());
    log = ConsoleLog();
  });

  Future<ProviderContainer> boot({bool autoUpdate = true}) async {
    SharedPreferences.setMockInitialValues({if (!autoUpdate) 'corpus.autoUpdate': false});
    final c = ProviderContainer(overrides: [
      settingsStoreProvider.overrideWithValue(await SettingsStore.open()),
      consoleLogProvider.overrideWithValue(log),
      corpusSyncProvider.overrideWith((ref) async => CorpusSync(
          appSupportDir: tmp.path, client: site.client, bundledDir: p.join(tmp.path, 'program'))),
      retiredDatabasesProvider
          .overrideWithValue(RetiredDatabases(grace: const Duration(milliseconds: 300))),
      microphoneServiceProvider.overrideWithValue(FakeMicrophoneService()),
      ttsSpeakerProvider.overrideWith((ref) => FakeTtsSpeaker()),
      textEmbedderProvider.overrideWith((ref) async => null),
      llmFilesInstalledProvider.overrideWith((ref) async => false),
      pilotDbProvider.overrideWith((ref) async {
        final db = PilotDatabase(NativeDatabase.memory());
        ref.onDispose(db.close);
        return db;
      }),
    ]);
    addTearDown(() async {
      await (await c.read(universeDbProvider.future))?.close();
      c.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 350)); // the retired ones close
    });
    return c;
  }

  Future<void> until(String what, bool Function() done) async {
    for (var i = 0; i < 400; i++) {
      if (done()) return;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    fail('never: $what; log: ${log.history.map((e) => e.message).join('\n')}');
  }

  List<ChatMessage> chat(ProviderContainer c) => c.read(chatLogProvider);
  List<String> answers(ProviderContainer c) => [for (final m in chat(c).whereType<AvaAnswer>()) m.reply.answer];
  CorpusUpdateController controller(ProviderContainer c) => c.read(corpusUpdateProvider.notifier);
  const price = 'where can I buy a Panther Repeater?';

  test('the first question brings the data in and gets its answer, with nothing pressed', () async {
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    final open = Completer<void>();
    site.hold = open.future;
    final c = await boot();
    await controller(c).start();
    await until('downloading', () => c.read(corpusUpdateProvider) is CorpusUpdateDownloading);
    await c.read(commandRunnerProvider.notifier).runLore(price);
    expect(chat(c).last, isA<LoreUnavailableNote>());

    open.complete();
    await until('answered', () => answers(c).isNotEmpty);
    expect(answers(c).single, contains('12,500 aUEC'));
    expect((chat(c).whereType<LoreUnavailableNote>().single).answered, isTrue);
    expect(chat(c).whereType<PilotMessage>(), hasLength(1), reason: 'the question isn\'t repeated');
    expect(chat(c).whereType<GameDataUpdatedNote>(), isEmpty, reason: 'the first data is no update');
  });

  test('offline at the start: the next question tries again once the minute is over, and a button at once', () async {
    site.offline = true;
    final c = await boot();
    await controller(c).start();
    await until('failed', () => c.read(gameDataAvailabilityProvider) is GameDataMissing &&
        (c.read(gameDataAvailabilityProvider) as GameDataMissing).problem != null);
    await c.read(commandRunnerProvider.notifier).runLore(price);
    expect(site.requests, hasLength(1));

    site.offline = false;
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    await controller(c).getGameData();
    await until('answered', () => answers(c).isNotEmpty);
    expect(answers(c).single, contains('12,500 aUEC'));
  });

  test('a new version arrives while a question is being answered: it waits, the answer is whole, '
      'and the next one is from the new data', () async {
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    final c = await boot();
    await controller(c).getGameData();
    final ask = (await c.read(askLoreProvider.future))!;
    final before = await c.read(universeDbProvider.future);

    await site.publish(tinyGame(version: '4.11.0-LIVE.14000000'));
    await site.publish(tinyOnline(price: 99));
    final answering = Completer<void>();
    unawaited(c.read(questionActivityProvider).during(() => answering.future));
    final updating = controller(c).checkNow();
    await until('ready to switch', () => c.read(corpusUpdateProvider) is CorpusUpdateSwitching);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(await c.read(universeDbProvider.future), same(before));

    answering.complete();
    await updating;
    // A turn that had begun on the old data still ends on it.
    expect((await ask.ask(price, languageTag: 'en-US')).answer, contains('12,500 aUEC'));
    await c.read(commandRunnerProvider.notifier).runLore(price);
    expect(answers(c).single, contains('99 aUEC'));
    expect(chat(c).whereType<GameDataUpdatedNote>().single.gameVersion, '4.11.0-LIVE.14000000');
  });

  test('questions asked the whole time through an update all get an answer', () async {
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    final c = await boot();
    await controller(c).getGameData();
    await site.publish(tinyOnline(price: 99));
    var done = false;
    final updating = controller(c).checkNow().whenComplete(() => done = true);
    final runner = c.read(commandRunnerProvider.notifier);
    var asked = 0;
    while (!done || asked < 10) {
      // Not the same words twice in a row: that is one question said once.
      await runner.runLore((asked++).isEven ? price : 'how heavy is the Gladius?');
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await updating;
    await runner.runLore(asked.isEven ? price : 'where can I buy the Panther Repeater?');
    expect(answers(c), hasLength(asked + 1));
    for (final a in answers(c)) {
      expect(a, anyOf(contains('12,500 aUEC'), contains('99 aUEC'), contains('48')));
    }
    expect(answers(c).last, contains('99 aUEC'));
    expect(chat(c).whereType<AvaNote>(), isEmpty, reason: 'new prices are no news');
  });

  test('a broken new version is left out, and the old one goes on answering', () async {
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    final c = await boot();
    await controller(c).getGameData();
    await site.publish(tinyGame(version: '4.11.0-LIVE.14000000'), broken: (f) {
      sqlite3.open(f.path)
        ..execute('DROP TABLE items')
        ..close();
    });
    await controller(c).checkNow();
    expect(c.read(corpusUpdateProvider), isA<CorpusUpdateFailed>());
    await c.read(commandRunnerProvider.notifier).runLore(price);
    expect(answers(c).single, contains('12,500 aUEC'));
    expect(log.history.map((e) => e.message), contains(contains('4.11.0-LIVE.14000000 doesn\'t open')));
    await controller(c).check();
    expect((c.read(corpusUpdateProvider) as CorpusUpdateChecked).result.runtimeType.toString(), 'CorpusUpToDate');
  });

  test('a file damaged on disk is put aside and fetched again', () async {
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    final first = await boot();
    await controller(first).getGameData();
    final sync = await first.read(corpusSyncProvider.future);
    final game = sync.locate().files!.game!;
    await (await first.read(universeDbProvider.future))!.close();
    // The header still reads; the rest is gone.
    final bytes = File(game).readAsBytesSync();
    File(game).writeAsBytesSync(bytes..fillRange(100, bytes.length, 0x55));

    final c = await boot();
    await controller(c).start();
    await until('back', () => c.read(corpusUpdateProvider) is CorpusUpdateInstalled);
    await c.read(commandRunnerProvider.notifier).runLore(price);
    expect(answers(c).single, contains('12,500 aUEC'));
  });

  test('switched off, A.V.A never contacts the site by itself; the buttons still work', () async {
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    final c = await boot(autoUpdate: false);
    await controller(c).start();
    await c.read(commandRunnerProvider.notifier).runLore(price);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(site.requests, isEmpty);

    await controller(c).checkNow();
    expect(site.requests, ['index.json'], reason: 'it looks, and leaves getting it to the pilot');
    await controller(c).install();
    await until('answered', () => answers(c).isNotEmpty);
    expect(answers(c).single, contains('12,500 aUEC'));
  });

  test('switching it on looks at once', () async {
    await site.publish(tinyGame());
    final c = await boot(autoUpdate: false);
    await controller(c).start();
    await c.read(corpusAutoUpdateProvider.notifier).set(true);
    await until('installed', () => c.read(corpusUpdateProvider) is CorpusUpdateInstalled);
    expect((await SettingsStore.open()).corpusAutoUpdate, isTrue);
  });

  test('after a failure it looks again soon, then less and less often', () {
    expect([for (var i = 0; i < 7; i++) nextCheck(failures: i).inMinutes], [360, 1, 5, 30, 120, 360, 360]);
  });
}
