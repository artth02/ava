import 'dart:io';

import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/ml/fake_text_embedder.dart';
import 'package:ava/core/platform/focus_guard_fake.dart';
import 'package:ava/core/platform/game_process_detector.dart';
import 'package:ava/core/platform/input_injector_fake.dart';
import 'package:ava/data/intent/fast_path_intent_parser.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/core/actionmaps_locator.dart';
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/game/domain/usecases/execute_voice_command.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/app_support_dir.dart';

/// The app's wiring: what the providers decide from settings and files, as the
/// running app sees it. Fakes stand in only for the OS (input injection, focus,
/// installed models); the settings store, keymap repositories and parsers are the
/// real ones.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late ConsoleLog log;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ava_providers_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    mockAppSupportDir(tmp); // no embedding model in there
    log = ConsoleLog();
  });

  Future<ProviderContainer> make({
    Map<String, Object> prefs = const {},
    List<ActionmapsFile> discovered = const [],
    List<Override> overrides = const [],
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    final store = await SettingsStore.open();
    final c = ProviderContainer(overrides: [
      settingsStoreProvider.overrideWithValue(store),
      consoleLogProvider.overrideWithValue(log),
      // Never scan the machine for a real Star Citizen install.
      discoveredActionmapsProvider.overrideWith((ref) async => discovered),
      ...overrides,
    ]);
    addTearDown(c.dispose);
    return c;
  }

  bool logged(String fragment) =>
      log.history.any((e) => e.message.contains(fragment));

  File writeActionmaps(String name, String bindingInput) {
    return File('${tmp.path}/$name')
      ..writeAsStringSync('''
<ActionMaps><ActionProfiles profileName="default">
  <actionmap name="spaceship_movement">
    <action name="v_toggle_landing_system"><rebind input="$bindingInput"/></action>
  </actionmap>
</ActionProfiles></ActionMaps>''');
  }

  group('command switches', () {
    test('switching a command on and off survives a restart', () async {
      final c = await make();
      await c.read(enabledCommandsProvider.notifier).toggle('toggle_lights', true);
      expect(c.read(enabledCommandsProvider), {'toggle_lights'});

      // A new app run reads the same store.
      final restarted = ProviderContainer(overrides: [
        settingsStoreProvider.overrideWithValue(await SettingsStore.open()),
      ]);
      addTearDown(restarted.dispose);
      expect(restarted.read(enabledCommandsProvider), {'toggle_lights'});

      await restarted
          .read(enabledCommandsProvider.notifier)
          .toggle('toggle_lights', false);
      expect(restarted.read(enabledCommandsProvider), isEmpty);
    });

    test('ids no longer in the catalogue are dropped when loading', () async {
      final c = await make(prefs: {
        'commands.enabled': ['toggle_lights', 'removed_long_ago'],
      });
      expect(c.read(enabledCommandsProvider), {'toggle_lights'});
    });

    test('"all" enables the whole catalogue, "none" clears it', () async {
      final c = await make();
      final n = c.read(enabledCommandsProvider.notifier);
      await n.setAll(true);
      expect(c.read(enabledCommandsProvider).length, greaterThan(40));
      await n.setAll(false);
      expect(c.read(enabledCommandsProvider), isEmpty);
    });
  });

  group('custom keybinds', () {
    test('an override is trimmed and stored; blank or null clears it',
        () async {
      final c = await make();
      final n = c.read(customKeybindsProvider.notifier);

      await n.set('v_toggle_landing_system', '  Left Alt + G ');
      expect(c.read(customKeybindsProvider),
          {'v_toggle_landing_system': 'Left Alt + G'});

      await n.set('v_toggle_landing_system', '   ');
      expect(c.read(customKeybindsProvider), isEmpty);

      await n.set('v_toggle_landing_system', 'N');
      await n.set('v_toggle_landing_system', null);
      expect(c.read(customKeybindsProvider), isEmpty);
    });
  });

  group('which actionmaps.xml is used', () {
    final found = ActionmapsFile(
      path: 'discovered/actionmaps.xml',
      channel: 'LIVE',
      modified: DateTime(2026, 1, 1),
    );

    test('an explicit path that exists wins over discovery', () async {
      final mine = writeActionmaps('mine.xml', 'kb1_lalt+g');
      final c = await make(
        prefs: {'keybind.overridePath': mine.path},
        discovered: [found],
      );
      expect(await c.read(activeActionmapsPathProvider.future), mine.path);
    });

    test('an explicit path that has vanished is reported, discovery takes over',
        () async {
      final c = await make(
        prefs: {'keybind.overridePath': '${tmp.path}/gone.xml'},
        discovered: [found],
      );
      expect(await c.read(activeActionmapsPathProvider.future), found.path);
      expect(logged('Custom bindings file is gone'), isTrue);
    });

    test('with auto-discovery off, only an explicit path counts', () async {
      final c = await make(
        prefs: {'keybind.autoDiscover': false},
        discovered: [found],
      );
      expect(await c.read(activeActionmapsPathProvider.future), isNull);
    });

    test('nothing found means bundled defaults (null)', () async {
      final c = await make();
      expect(await c.read(activeActionmapsPathProvider.future), isNull);
    });

    test('setting and clearing the path is remembered', () async {
      final c = await make();
      final n = c.read(keybindOverridePathProvider.notifier);
      await n.set('C:/somewhere/actionmaps.xml');
      expect(c.read(keybindOverridePathProvider), 'C:/somewhere/actionmaps.xml');
      await n.set(null);
      expect(c.read(keybindOverridePathProvider), isNull);
      expect(logged('Custom bindings: cleared'), isTrue);
    });
  });

  group('the keymap the app runs on', () {
    Future<List<String>> landingGear(ProviderContainer c) async {
      final keymap = await c.read(runtimeProvider.future);
      return keymap.byAction('v_toggle_landing_system')!.keyTokens;
    }

    test('bundled defaults < the player\'s actionmaps.xml < the user\'s own',
        () async {
      // 1. Nothing else: the bundled default (N).
      expect(await landingGear(await make()), ['n']);

      // 2. The player rebound it in the game.
      final xml = writeActionmaps('player.xml', 'kb1_lalt+g');
      expect(
        await landingGear(await make(prefs: {'keybind.overridePath': xml.path})),
        ['lalt', 'g'],
      );

      // 3. The user's own binding from the Commands tab beats both.
      expect(
        await landingGear(await make(prefs: {
          'keybind.overridePath': xml.path,
          'keybind.customOverrides': '{"v_toggle_landing_system":"Right Ctrl + ["}',
        })),
        ['rctrl', 'lbracket'],
      );
    });
  });

  group('which intent parser runs', () {
    Future<Object> parser(ProviderContainer c) =>
        c.read(intentParserProvider.future);

    test('"keyword" is just the offline rules', () async {
      final c = await make(prefs: {'intent.engine': 'keyword'});
      expect(await parser(c), isA<FakeIntentParser>());
    });

    test('embedding without an installed model degrades to keyword rules, '
        'and says so', () async {
      final c = await make(overrides: [
        textEmbedderProvider.overrideWith((ref) async => null),
      ]);
      expect(await parser(c), isA<FakeIntentParser>());
      expect(logged('embedding model not installed'), isTrue);
    });

    test('embedding with a model is keyword-first with the classifier behind',
        () async {
      final c = await make(overrides: [
        textEmbedderProvider.overrideWith((ref) async => FakeTextEmbedder()),
      ]);
      expect(await parser(c), isA<FastPathIntentParser>());
      expect(logged('embedding classifier'), isTrue);
    });

    test('the removed legacy "llama" pref value falls back to embedding',
        () async {
      final c = await make(prefs: {'intent.engine': 'llama'});
      // No model installed in this fixture, so embedding itself degrades to
      // keyword rules — the same path as the "not installed" case above.
      expect(await parser(c), isA<FakeIntentParser>());
      expect(logged('embedding model not installed'), isTrue);
    });
  });

  group('a spoken command through the real wiring', () {
    late FakeInputInjector injector;
    late FakeFocusGuard focus;

    Future<ProviderContainer> wired({Set<String> enabled = const {}}) async {
      injector = FakeInputInjector();
      focus = FakeFocusGuard();
      final c = await make(
        prefs: {
          'intent.engine': 'keyword',
          'commands.enabled': enabled.toList(),
        },
        overrides: [
          inputInjectorProvider.overrideWithValue(injector),
          focusGuardProvider.overrideWithValue(focus),
        ],
      );
      // Boot the async parts the way the app does before the first command.
      await c.read(runtimeProvider.future);
      await c.read(intentParserProvider.future);
      return c;
    }

    Future<CommandOutcome> say(ProviderContainer c, String text) async {
      final result = await c.read(executeCommandChainProvider)(text);
      return result.results.single.outcome;
    }

    test('an enabled command presses its key', () async {
      final c = await wired(enabled: {'toggle_landing_gear'});
      expect(await say(c, 'raise the landing gear'), CommandOutcome.executed);
      expect(injector.events, ['+31', '-31']); // N down, N up
    });

    test('a command the user has not enabled presses nothing', () async {
      final c = await wired();
      expect(await say(c, 'raise the landing gear'),
          CommandOutcome.commandDisabled);
      expect(injector.events, isEmpty);
    });

    test('with the game not in front, nothing is pressed', () async {
      final c = await wired(enabled: {'toggle_landing_gear'});
      focus.allow = false;
      expect(await say(c, 'raise the landing gear'),
          CommandOutcome.gameNotFocused);
      expect(injector.events, isEmpty);
    });

    test('a rebind from the player file is what gets pressed', () async {
      final xml = writeActionmaps('player.xml', 'kb1_lalt+g');
      injector = FakeInputInjector();
      final c = await make(
        prefs: {
          'intent.engine': 'keyword',
          'commands.enabled': ['toggle_landing_gear'],
          'keybind.overridePath': xml.path,
        },
        overrides: [
          inputInjectorProvider.overrideWithValue(injector),
          focusGuardProvider.overrideWithValue(FakeFocusGuard()),
        ],
      );
      await c.read(runtimeProvider.future);
      await c.read(intentParserProvider.future);

      expect(await say(c, 'raise the landing gear'), CommandOutcome.executed);
      expect(injector.events, ['+38', '+22', '-22', '-38']); // LAlt+G
    });
  });

  group('is the game running', () {
    test('reports changes only, and a failing probe reads as "not running"',
        () async {
      final detector = _ScriptedDetector();
      final c = await make(overrides: [
        gameProcessDetectorProvider.overrideWithValue(detector),
        gamePollIntervalProvider.overrideWithValue(const Duration(milliseconds: 20)),
      ]);

      final seen = <bool>[];
      final sub = c.listen(gameRunningProvider, (_, next) {
        if (next.hasValue) seen.add(next.requireValue);
      }, fireImmediately: true);
      addTearDown(sub.close);

      Future<void> until(bool Function() cond) async {
        for (var i = 0; i < 200 && !cond(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(cond(), isTrue, reason: 'seen so far: $seen');
      }

      await until(() => seen.isNotEmpty);
      expect(seen, [false]);

      detector.running = true;
      await until(() => seen.length == 2);
      await Future<void>.delayed(const Duration(milliseconds: 100)); // several polls
      expect(seen, [false, true], reason: 'an unchanged answer is not re-emitted');

      detector.failing = true; // e.g. the process snapshot call errors
      await until(() => seen.length == 3);
      expect(seen.last, isFalse);
      expect(logged('Game process probe failed'), isTrue);
    });
  });

  group('UI toggles are remembered', () {
    test('console verbosity, sidebar and log panel', () async {
      final c = await make();
      await c.read(consoleVerboseProvider.notifier).set(false);
      await c.read(sidebarCollapsedProvider.notifier).toggle();
      await c.read(logPanelVisibleProvider.notifier).set(false);

      final restarted = ProviderContainer(overrides: [
        settingsStoreProvider.overrideWithValue(await SettingsStore.open()),
      ]);
      addTearDown(restarted.dispose);
      expect(restarted.read(consoleVerboseProvider), isFalse);
      expect(restarted.read(sidebarCollapsedProvider), isTrue);
      expect(restarted.read(logPanelVisibleProvider), isFalse);
    });
  });
}

/// A game-process probe the test steers: running or not, or throwing.
class _ScriptedDetector implements GameProcessDetector {
  bool running = false;
  bool failing = false;

  @override
  String get backend => 'scripted';

  @override
  Future<bool> isRunning(String executableName) async {
    if (failing) throw StateError('snapshot failed');
    return running;
  }
}
