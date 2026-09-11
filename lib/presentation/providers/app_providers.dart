import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../game/core/actionmaps_locator.dart';
import '../../game/core/keymap_watcher.dart';
import '../../core/logging/console_log.dart';
import '../../core/platform/focus_guard.dart';
import '../../core/platform/focus_guard_fake.dart';
import '../../core/platform/focus_guard_windows.dart';
import '../../core/platform/global_hotkey_hook.dart';
import '../../core/platform/global_hotkey_hook_fake.dart';
import '../../core/platform/input_injector.dart';
import '../../core/platform/input_injector_fake.dart';
import '../../core/platform/input_injector_windows.dart';
import '../../core/process/ollama_process_manager.dart';
import '../../core/queue/serial_action_queue.dart';
import '../../game/data/db/database.dart';
import '../../game/data/intent/fake_intent_parser.dart';
import '../../data/intent/fast_path_intent_parser.dart';
import '../../game/data/intent/ollama_intent_parser.dart';
import '../../game/data/keybind/default_keymap_repository.dart';
import '../../game/data/keybind/merged_keymap_repository.dart';
import '../../game/data/keybind/xml_keybind_repository.dart';
import '../../data/settings/settings_store.dart';
import '../../game/domain/command_address.dart';
import '../../game/domain/entities/game_profile.dart';
import '../../game/domain/intent_catalog.dart';
import '../../domain/repositories/intent_parser.dart';
import '../../game/domain/repositories/keybind_repository.dart';
import '../../game/domain/ship_lexicon.dart';
import '../../game/domain/usecases/execute_voice_command.dart';
import 'voice_providers.dart';

/// Absolute path to `assets/bin/ollama[.exe]` inside the bundle dir.
String _bundledOllamaPath() {
  final exe = Platform.isWindows ? 'ollama.exe' : 'ollama';
  final dir = File(Platform.resolvedExecutable).parent.path;
  return '$dir/data/flutter_assets/assets/bin/$exe';
}

// ---------------------------------------------------------------------------
// Infrastructure singletons
// ---------------------------------------------------------------------------

/// Opened once in `main()` and injected via override, so every settings-backed
/// provider can read synchronously (no loading state for a preferences read).
final settingsStoreProvider = Provider<SettingsStore>(
  (ref) => throw StateError('settingsStoreProvider must be overridden in main()'),
);

final consoleLogProvider = Provider<ConsoleLog>((ref) {
  final log = ConsoleLog();
  ref.onDispose(log.dispose);
  return log;
});

final inputInjectorProvider = Provider<InputInjector>((ref) {
  final log = ref.watch(consoleLogProvider);
  return Platform.isWindows
      ? WindowsInputInjector(log: log)
      : FakeInputInjector(log: log);
});

final focusGuardProvider = Provider<FocusGuard>((ref) {
  return Platform.isWindows ? WindowsFocusGuard() : FakeFocusGuard();
});

final hotkeyHookProvider = Provider<GlobalHotkeyHook>((ref) {
  // Windows WH_KEYBOARD_LL impl lands with the mic/PTT increment.
  final hook = FakeGlobalHotkeyHook();
  ref.onDispose(hook.dispose);
  return hook;
});

final serialQueueProvider = Provider<SerialActionQueue>((ref) {
  final queue = SerialActionQueue(log: ref.watch(consoleLogProvider));
  ref.onDispose(queue.close);
  return queue;
});

final universeDbProvider = Provider<UniverseDatabase>((ref) {
  final db = UniverseDatabase();
  ref.onDispose(db.close);
  return db;
});

final ollamaManagerProvider = Provider<OllamaProcessManager>((ref) {
  final mgr = OllamaProcessManager(
    binaryPath: _bundledOllamaPath(),
    log: ref.watch(consoleLogProvider),
  );
  ref.onDispose(mgr.dispose);
  return mgr;
});

// ---------------------------------------------------------------------------
// Keybind override (player actionmaps.xml)
// ---------------------------------------------------------------------------

final actionmapsLocatorProvider =
    Provider<ActionmapsLocator>((ref) => ActionmapsLocator());

/// `actionmaps.xml` files found on disk (Windows install scan + env override).
/// Newest first. Invalidate to re-scan.
final discoveredActionmapsProvider = FutureProvider<List<ActionmapsFile>>(
  (ref) => ref.watch(actionmapsLocatorProvider).discover(),
);

/// User-set path to a specific `actionmaps.xml`, or null = auto/none. Persisted.
final keybindOverridePathProvider =
    NotifierProvider<KeybindOverridePath, String?>(KeybindOverridePath.new);

class KeybindOverridePath extends Notifier<String?> {
  @override
  String? build() => ref.watch(settingsStoreProvider).keybindOverridePath;

  Future<void> set(String? path) async {
    await ref.read(settingsStoreProvider).setKeybindOverridePath(path);
    state = path;
    ref.read(consoleLogProvider).info(
          path == null ? 'Custom bindings: cleared' : 'Custom bindings: $path',
        );
  }
}

/// Auto-scan the install when no explicit path is set. Persisted, default on.
final keybindAutoDiscoverProvider =
    NotifierProvider<KeybindAutoDiscover, bool>(KeybindAutoDiscover.new);

class KeybindAutoDiscover extends Notifier<bool> {
  @override
  bool build() => ref.watch(settingsStoreProvider).keybindAutoDiscover;

  Future<void> set(bool on) async {
    await ref.read(settingsStoreProvider).setKeybindAutoDiscover(on);
    state = on;
  }
}

/// The `actionmaps.xml` A.V.A will actually merge: explicit path if it still
/// exists, else the newest discovered file when auto-discovery is on, else null.
final activeActionmapsPathProvider = FutureProvider<String?>((ref) async {
  final explicit = ref.watch(keybindOverridePathProvider);
  if (explicit != null) {
    if (File(explicit).existsSync()) return explicit;
    ref.read(consoleLogProvider).warning(
          'Custom bindings file is gone ($explicit) — using defaults',
        );
  }
  if (!ref.watch(keybindAutoDiscoverProvider)) return null;
  final found = await ref.watch(discoveredActionmapsProvider.future);
  return found.isEmpty ? null : found.first.path;
});

// ---------------------------------------------------------------------------
// Active profile
// ---------------------------------------------------------------------------

const _starCitizenProfile = GameProfile(
  id: 'star_citizen',
  displayName: 'Star Citizen',
  executableName: 'StarCitizen.exe',
  keybindSourcePath: 'assets/game/defaults/star_citizen_keybinds.json',
  confidenceThreshold: 0.55,
);

final activeProfileProvider =
    NotifierProvider<ActiveProfile, GameProfile>(ActiveProfile.new);

class ActiveProfile extends Notifier<GameProfile> {
  @override
  GameProfile build() => _starCitizenProfile;

  void select(GameProfile profile) => state = profile;
}

// ---------------------------------------------------------------------------
// Async runtime bootstrap
// ---------------------------------------------------------------------------

class AvaRuntime {
  const AvaRuntime({
    required this.ollamaStatus,
    required this.keybinds,
    required this.intentParser,
  });

  final OllamaStatus ollamaStatus;
  final KeybindRepository keybinds;
  final IntentParser intentParser;
}

/// One-shot boot: start Ollama, load bindings, assemble the parser chain.
final runtimeProvider = FutureProvider<AvaRuntime>((ref) async {
  final log = ref.watch(consoleLogProvider);
  final profile = ref.watch(activeProfileProvider);
  log.info('A.V.A booting — profile "${profile.displayName}"');

  final promptTemplate =
      await rootBundle.loadString('assets/game/prompts/star_citizen_intent.txt');
  final systemPrompt = promptTemplate.replaceFirst(
    '{{ACTIONS}}',
    [for (final s in kIntentCatalog) '- ${s.action} : ${s.label}'].join('\n'),
  );

  final ollamaStatus = await ref.watch(ollamaManagerProvider).ensureRunning();

  const fake = FakeIntentParser();
  final IntentParser intentParser;
  if (ollamaStatus == OllamaStatus.unavailable) {
    intentParser = fake;
    log.warning('Intent engine: offline keyword rules');
  } else {
    final ollama = OllamaIntentParser(systemPrompt: systemPrompt, log: log);
    ref.onDispose(ollama.dispose);
    intentParser = FastPathIntentParser(fast: fake, slow: ollama, log: log);
    log.success('Intent engine: keyword-first, Ollama on miss');
    // Warm the model so the first real LLM call isn't a 2–5s cold start.
    unawaited(ollama.warmUp().then((ok) =>
        ok ? log.info('Ollama warmed') : log.warning('Ollama warm-up missed')));
  }

  // Bundled canonical defaults, with the player's actionmaps.xml merged on top
  // when we have one.
  final base = DefaultKeymapRepository(
    assetKey: profile.keybindSourcePath.isEmpty
        ? 'assets/game/defaults/star_citizen_keybinds.json'
        : profile.keybindSourcePath,
    log: null,
  );
  final overridePath = await ref.watch(activeActionmapsPathProvider.future);
  final keybinds = MergedKeymapRepository(
    base: base,
    playerFile: overridePath == null
        ? null
        : XmlKeybindRepository(source: overridePath, fromAsset: false, log: log),
    log: log,
  );
  await keybinds.load();

  if (overridePath != null) {
    final watcher = KeymapWatcher();
    watcher.watch(overridePath, () {
      log.info('actionmaps.xml changed on disk — reloading keymap');
      ref.invalidateSelf();
    });
    ref.onDispose(watcher.stop);
  }

  return AvaRuntime(
    ollamaStatus: ollamaStatus,
    keybinds: keybinds,
    intentParser: intentParser,
  );
});

final executeVoiceCommandProvider = Provider<ExecuteVoiceCommand>((ref) {
  final runtime = ref.watch(runtimeProvider).requireValue;
  final profile = ref.watch(activeProfileProvider);
  final enabled = ref.watch(enabledCommandsProvider);

  // Let the keyword-first parser skip the LLM for a confident hit on a command
  // the user hasn't enabled (it would be rejected below regardless).
  final parser = runtime.intentParser;
  if (parser is FastPathIntentParser) parser.allowedActions = enabled;

  return ExecuteVoiceCommand(
    parser: parser,
    keybinds: runtime.keybinds,
    focusGuard: ref.watch(focusGuardProvider),
    queue: ref.watch(serialQueueProvider),
    injector: ref.watch(inputInjectorProvider),
    executableName: profile.executableName,
    confidenceThreshold: profile.confidenceThreshold,
    log: ref.watch(consoleLogProvider),
    allowedActions: enabled,
  );
});

// ---------------------------------------------------------------------------
// Command address grammar ("[ship] + [command]") + per-command enable set
// ---------------------------------------------------------------------------

/// Ship-name / generic call-word lexicon for the address grammar. Bundled asset.
final shipLexiconProvider = FutureProvider<ShipLexicon>((ref) async {
  final json = await rootBundle.loadString('assets/game/data/sc_ships.json');
  return ShipLexicon.fromJson(json);
});

/// Semantic action ids enabled as voice commands. Empty by default — the user
/// switches them on in the Commands tab.
final enabledCommandsProvider =
    NotifierProvider<EnabledCommands, Set<String>>(EnabledCommands.new);

class EnabledCommands extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    final valid = kIntentActionIds.toSet();
    return ref
        .watch(settingsStoreProvider)
        .enabledCommandIds
        .where(valid.contains)
        .toSet();
  }

  Future<void> _persist(Set<String> next) async {
    await ref.read(settingsStoreProvider).setEnabledCommandIds(next);
    state = next;
  }

  Future<void> toggle(String actionId, bool on) => _persist(
        on ? {...state, actionId} : (state.where((s) => s != actionId).toSet()),
      );

  Future<void> setAll(bool on) =>
      _persist(on ? kIntentActionIds.toSet() : <String>{});
}

// ---------------------------------------------------------------------------
// UI-facing state
// ---------------------------------------------------------------------------

final keybindFilterProvider = StateProvider<String>((_) => '');

/// Console shows every line (true) or just the command lifecycle (false).
final consoleVerboseProvider =
    NotifierProvider<ConsoleVerbose, bool>(ConsoleVerbose.new);

class ConsoleVerbose extends Notifier<bool> {
  @override
  bool build() => ref.watch(settingsStoreProvider).consoleVerbose;

  Future<void> set(bool on) async {
    await ref.read(settingsStoreProvider).setConsoleVerbose(on);
    state = on;
  }
}

final commandRunnerProvider =
    AsyncNotifierProvider<CommandRunner, CommandResult?>(CommandRunner.new);

class CommandRunner extends AsyncNotifier<CommandResult?> {
  @override
  Future<CommandResult?> build() async => null;

  /// Serializes overlapping utterances so two commands can't race through the
  /// use case + injection queue. Chained, error-swallowing.
  Future<void> _lock = Future<void>.value();

  /// Last action actually injected + when. An identical action inside
  /// [_dedupeWindow] is a repeat of one utterance (the streaming path emits an
  /// early *and* an endpoint transcript) and is not injected again.
  String? _lastAction;
  DateTime _lastFiredAt = DateTime.fromMillisecondsSinceEpoch(0);
  static const _dedupeWindow = Duration(milliseconds: 1500);

  /// Runs [transcript] as a command. Resolves to `true` only when a keystroke
  /// was actually injected.
  Future<bool> run(String transcript) {
    final result = _lock.then((_) => _run(transcript));
    _lock = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<bool> _run(String transcript) async {
    final console = ref.read(consoleLogProvider);

    // Always surface the raw input text, verbose or not.
    console.transcript('Heard: "$transcript"');

    // Require "[ship name / 'ship'] + [command]". A transcript without a
    // recognised call word is not a command — do nothing.
    final command = await _stripAddress(transcript);
    if (command == null) {
      console.transcript('Ignored — no call word: "$transcript"');
      return false;
    }

    // Nothing is voice-runnable until the user enables commands — skip the
    // parse (and any LLM round-trip) entirely in that state.
    if (ref.read(enabledCommandsProvider).isEmpty) {
      console.transcript('Ignored — no commands enabled');
      return false;
    }

    final now = DateTime.now();
    state = const AsyncLoading<CommandResult?>().copyWithPrevious(state);
    state = await AsyncValue.guard(() async {
      final usecase = ref.read(executeVoiceCommandProvider);
      return usecase.call(
        command,
        isDuplicate: (action) =>
            action == _lastAction &&
            now.difference(_lastFiredAt) < _dedupeWindow,
      );
    });

    final result = state.valueOrNull;
    if (result == null || !result.didExecute) return false;

    _lastAction = result.intent?.action;
    _lastFiredAt = DateTime.now();

    if (ref.read(spokenRepliesProvider)) {
      unawaited(ref
          .read(confirmationSpeakerProvider)
          .speak(result.spokenReply ?? result.message));
    }
    return true;
  }

  /// Returns the command portion when [transcript] is `[call] + [command]`,
  /// else null. Degrades to "no gate" only if the lexicon asset fails to load.
  Future<String?> _stripAddress(String transcript) async {
    final ShipLexicon lexicon;
    try {
      lexicon = await ref.read(shipLexiconProvider.future);
    } catch (e) {
      ref.read(consoleLogProvider).warning('Ship lexicon unavailable ($e)');
      return transcript;
    }
    final parsed = parseAddressedCommand(transcript, lexicon: lexicon);
    return parsed.addressed ? parsed.command : null;
  }
}
