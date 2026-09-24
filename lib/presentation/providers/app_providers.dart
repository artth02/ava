import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/ml/text_embedder.dart';
import '../../game/core/actionmaps_locator.dart';
import '../../game/core/keymap_watcher.dart';
import '../../core/logging/console_log.dart';
import '../../core/platform/focus_guard.dart';
import '../../core/platform/focus_guard_fake.dart';
import '../../core/platform/focus_guard_windows.dart';
import '../../core/platform/game_process_detector.dart';
import '../../core/platform/game_process_detector_fake.dart';
import '../../core/platform/game_process_detector_windows.dart';
import '../../core/platform/global_hotkey_hook.dart';
import '../../core/platform/global_hotkey_hook_fake.dart';
import '../../core/platform/input_injector.dart';
import '../../core/platform/input_injector_fake.dart';
import '../../core/platform/input_injector_windows.dart';
import '../../core/platform/process_job.dart';
import '../../core/platform/process_job_fake.dart';
import '../../core/platform/process_job_windows.dart';
import '../../core/queue/serial_action_queue.dart';
import '../../core/trace/command_trace.dart';
import '../../domain/intent_engine.dart';
import '../../game/data/intent/anchor_vector_cache.dart';
import '../../game/data/intent/embedding_intent_parser.dart';
import '../../game/data/intent/fake_intent_parser.dart';
import '../../data/intent/fast_path_intent_parser.dart';
import '../../game/data/keybind/default_keymap_repository.dart';
import '../../game/data/keybind/merged_keymap_repository.dart';
import '../../game/data/keybind/user_override_keymap_repository.dart';
import '../../game/data/keybind/xml_keybind_repository.dart';
import '../../data/settings/settings_store.dart';
import '../../game/domain/assistant_help.dart';
import '../../game/domain/command_address.dart';
import '../../game/domain/entities/game_profile.dart';
import '../../game/domain/entities/keybind.dart';
import '../../game/domain/intent_catalog.dart';
import '../../game/domain/lore/lore_entities.dart';
import '../../game/domain/lore/lore_reply.dart';
import '../../game/domain/lore/question_parser.dart';
import '../../game/domain/lore/utterance_router.dart';
import '../../domain/repositories/intent_parser.dart';
import '../../game/domain/repositories/keybind_repository.dart';
import '../../game/domain/ship_lexicon.dart';
import '../../game/domain/usecases/execute_command_chain.dart';
import '../../game/domain/usecases/execute_voice_command.dart';
import '../../game/domain/utterance_outcome.dart';
import 'ava_state_provider.dart';
import 'lore_providers.dart';
import 'voice_providers.dart';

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

/// One Job Object for the app's lifetime — every spawned engine
/// (`whisper-server`, `llama-server`) is assigned to it so Windows kills them
/// the instant this app's process handle closes, crash or not.
final processJobProvider = Provider<ProcessJob>((ref) {
  final log = ref.watch(consoleLogProvider);
  return Platform.isWindows ? WindowsProcessJob(log: log) : FakeProcessJob();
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
  initials: 'SC',
  iconAssetPath: 'assets/game/icons/star_citizen.png',
);

final activeProfileProvider =
    NotifierProvider<ActiveProfile, GameProfile>(ActiveProfile.new);

class ActiveProfile extends Notifier<GameProfile> {
  @override
  GameProfile build() => _starCitizenProfile;

  void select(GameProfile profile) => state = profile;
}

/// Games listed in the sidebar, in display order. Single profile in this
/// build; list-driven for when more are added.
final availableProfilesProvider = Provider<List<GameProfile>>(
  (ref) => [ref.watch(activeProfileProvider)],
);

final gameProcessDetectorProvider = Provider<GameProcessDetector>((ref) {
  return Platform.isWindows
      ? WindowsGameProcessDetector()
      : FakeGameProcessDetector();
});

/// How often the game's process is probed. A provider so tests can shorten it.
final gamePollIntervalProvider =
    Provider<Duration>((ref) => const Duration(seconds: 2));

/// Whether the active profile's game process is running, polled and emitted
/// only on change. A failed probe is logged and reported as not running
/// rather than ending the stream.
final gameRunningProvider = StreamProvider.autoDispose<bool>((ref) async* {
  final interval = ref.watch(gamePollIntervalProvider);
  final detector = ref.watch(gameProcessDetectorProvider);
  final exe = ref.watch(activeProfileProvider).executableName;
  final log = ref.read(consoleLogProvider);
  var alive = true;
  ref.onDispose(() => alive = false);

  bool? last;
  while (alive) {
    var running = false;
    try {
      running = await detector.isRunning(exe);
    } catch (e) {
      log.warning('Game process probe failed ($e)');
    }
    if (!alive) return;
    if (running != last) {
      last = running;
      yield running;
    }
    await Future<void>.delayed(interval);
  }
});

// ---------------------------------------------------------------------------
// Intent engine
// ---------------------------------------------------------------------------

/// Which classifier backs [intentParserProvider]. Persisted; defaults to
/// [IntentEngine.embedding].
final intentEngineProvider = Provider<IntentEngine>((ref) {
  return IntentEngine.fromId(ref.watch(settingsStoreProvider).intentEngine);
});

/// The on-disk embedding model, if installed. Null (not an error) when
/// `<app-support>/embedding/` doesn't have it yet — callers degrade to
/// keyword matching rather than throw.
final textEmbedderProvider = FutureProvider<TextEmbedder?>((ref) async {
  final dir = (await getApplicationSupportDirectory()).path;
  if (!OnnxTextEmbedder.isInstalled(dir)) return null;
  final embedder = await OnnxTextEmbedder.load(dir);
  ref.onDispose(embedder.dispose);
  return embedder;
});

/// The on-disk cache for the embedded catalogue anchors, or null when there is
/// no installed model to key it on (nothing to cache against).
Future<AnchorVectorCache?> _anchorCache(ConsoleLog log) async {
  final dir = (await getApplicationSupportDirectory()).path;
  final fingerprint = OnnxTextEmbedder.fingerprint(dir);
  if (fingerprint.isEmpty) return null;
  return AnchorVectorCache(
    file: File(p.join(OnnxTextEmbedder.modelDir(dir), 'anchors.bin')),
    modelFingerprint: fingerprint,
    log: log,
  );
}

/// Assembles the active [IntentParser] chain for [intentEngineProvider].
final intentParserProvider = FutureProvider<IntentParser>((ref) async {
  final log = ref.watch(consoleLogProvider);
  const fake = FakeIntentParser();

  switch (ref.watch(intentEngineProvider)) {
    case IntentEngine.keyword:
      log.info('Intent engine: offline keyword rules');
      return fake;

    case IntentEngine.embedding:
      final embedder = await ref.watch(textEmbedderProvider.future);
      if (embedder == null) {
        log.warning(
          'Intent engine: embedding model not installed · offline keyword rules',
        );
        return fake;
      }
      final anchorsTimer = Stopwatch()..start();
      final embedding = await EmbeddingIntentParser.create(
        embedder,
        cache: await _anchorCache(log),
      );
      log.info('Intent anchors ready in ${anchorsTimer.elapsedMilliseconds} ms');
      ref.onDispose(embedding.dispose);
      log.info('Intent engine: keyword-first, embedding classifier on miss');
      return FastPathIntentParser(fast: fake, slow: embedding, log: log);
  }
});

// ---------------------------------------------------------------------------
// Async runtime bootstrap (keymap only — see intentParserProvider above)
// ---------------------------------------------------------------------------

/// One-shot boot: load the merged keymap for the active profile.
final runtimeProvider = FutureProvider<KeybindRepository>((ref) async {
  final log = ref.watch(consoleLogProvider);
  final profile = ref.watch(activeProfileProvider);
  log.info('A.V.A booting — profile "${profile.displayName}"');

  // Bundled canonical defaults, with the player's actionmaps.xml merged on top
  // when we have one, then the user's own Commands-tab customizations on top
  // of that.
  final base = DefaultKeymapRepository(
    assetKey: profile.keybindSourcePath.isEmpty
        ? 'assets/game/defaults/star_citizen_keybinds.json'
        : profile.keybindSourcePath,
    log: null,
  );
  final overridePath = await ref.watch(activeActionmapsPathProvider.future);
  final merged = MergedKeymapRepository(
    base: base,
    playerFile: overridePath == null
        ? null
        : XmlKeybindRepository(source: overridePath, fromAsset: false, log: log),
    log: log,
  );
  final keybinds = UserOverrideKeymapRepository(
    base: merged,
    overrides: ref.watch(customKeybindsProvider),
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

  return keybinds;
});

final executeVoiceCommandProvider = Provider<ExecuteVoiceCommand>((ref) {
  final keybinds = ref.watch(runtimeProvider).requireValue;
  final parser = ref.watch(intentParserProvider).requireValue;
  final profile = ref.watch(activeProfileProvider);
  final enabled = ref.watch(enabledCommandsProvider);

  // Let the keyword-first parser skip the slow path for a confident hit on a
  // command the user hasn't enabled (it would be rejected below regardless).
  if (parser is FastPathIntentParser) parser.allowedActions = enabled;

  return ExecuteVoiceCommand(
    parser: parser,
    keybinds: keybinds,
    focusGuard: ref.watch(focusGuardProvider),
    queue: ref.watch(serialQueueProvider),
    injector: ref.watch(inputInjectorProvider),
    executableName: profile.executableName,
    confidenceThreshold: profile.confidenceThreshold,
    log: ref.watch(consoleLogProvider),
    allowedActions: enabled,
  );
});

/// Splits an addressed transcript into clauses and runs each through
/// [ExecuteVoiceCommand] in order — see [ExecuteCommandChain].
final executeCommandChainProvider = Provider<ExecuteCommandChain>((ref) {
  return ExecuteCommandChain(ref.watch(executeVoiceCommandProvider));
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

/// User-typed key notation overriding a `bindingId`, keyed by CIG-canonical
/// action name. Empty by default. Set from the Commands tab's customize
/// dialog; [runtimeProvider] layers these over the merged keymap.
final customKeybindsProvider =
    NotifierProvider<CustomKeybinds, Map<String, String>>(CustomKeybinds.new);

class CustomKeybinds extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() =>
      ref.watch(settingsStoreProvider).customKeybinds;

  /// Sets the override for [bindingId] to [rawInput], or clears it when
  /// [rawInput] is null.
  Future<void> set(String bindingId, String? rawInput) async {
    final next = {...state};
    if (rawInput == null || rawInput.trim().isEmpty) {
      next.remove(bindingId);
    } else {
      next[bindingId] = rawInput.trim();
    }
    await ref.read(settingsStoreProvider).setCustomKeybinds(next);
    state = next;
  }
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

/// Left sidebar collapsed to an icon rail (persisted).
final sidebarCollapsedProvider =
    NotifierProvider<SidebarCollapsed, bool>(SidebarCollapsed.new);

class SidebarCollapsed extends Notifier<bool> {
  @override
  bool build() => ref.watch(settingsStoreProvider).sidebarCollapsed;

  Future<void> toggle() async {
    final next = !state;
    await ref.read(settingsStoreProvider).setSidebarCollapsed(next);
    state = next;
  }
}

/// Log history + dev command field under the last-command card (persisted).
final logPanelVisibleProvider =
    NotifierProvider<LogPanelVisible, bool>(LogPanelVisible.new);

class LogPanelVisible extends Notifier<bool> {
  @override
  bool build() => ref.watch(settingsStoreProvider).logPanelVisible;

  Future<void> set(bool on) async {
    await ref.read(settingsStoreProvider).setLogPanelVisible(on);
    state = on;
  }
}

/// Payload attached to a [LogKind.commandRun] entry — the finished trace plus
/// the keybind it resolved to (if any), and — for a command that was
/// recognised but not run — the chords it would have pressed, for the Logs
/// tab's dimmed chips + details.
typedef CommandRunLogData = ({
  CommandTrace trace,
  Keybind? keybind,
  List<Keybind> notPressed,
});

/// Lifecycle of a command shown on the "last command" card. Transitory states
/// (e.g. in progress) slot in here and in the card's status switch.
enum CommandRunStatus {
  /// A keystroke was injected.
  succeeded,

  /// Recognised and resolved, but injection was withheld (game not
  /// running/focused).
  notInjected,
}

/// A recognised command shown on the card — injected, or withheld with a
/// warning ([CommandRunStatus.notInjected]).
class ExecutedCommand {
  const ExecutedCommand({
    required this.label,
    required this.trace,
    required this.at,
    this.status = CommandRunStatus.succeeded,
    this.keys = const [],
  });

  /// English label(s) of what ran; a chain's clauses joined with " · ".
  final String label;
  final CommandTrace trace;
  final DateTime at;
  final CommandRunStatus status;

  /// The chords sent (or withheld), in press order, for the card's key display.
  final List<Keybind> keys;
}

/// Most recent successfully executed command, for the tactical panel card.
final lastExecutedCommandProvider =
    NotifierProvider<LastExecutedCommand, ExecutedCommand?>(
        LastExecutedCommand.new);

class LastExecutedCommand extends Notifier<ExecutedCommand?> {
  @override
  ExecutedCommand? build() => null;

  void record(ExecutedCommand command) => state = command;
}

final commandRunnerProvider =
    AsyncNotifierProvider<CommandRunner, UtteranceOutcome?>(CommandRunner.new);

class CommandRunner extends AsyncNotifier<UtteranceOutcome?> {
  @override
  Future<UtteranceOutcome?> build() async => null;

  /// Serializes overlapping utterances so two commands (or a command and a
  /// lore turn) can't race through the use case + injection queue. Chained,
  /// error-swallowing.
  Future<void> _lock = Future<void>.value();

  /// Last addressed command text actually run + when. An identical command
  /// inside [_dedupeWindow] is a repeat of one utterance (the streaming path
  /// emits an early *and* an endpoint transcript) and is not run again — kept
  /// at the whole-chain level (not per clause/action) so a multi-command
  /// chain's early clauses don't misfire a second time just because the
  /// chain's *last* action differs from its first.
  String? _lastCommand;
  DateTime _lastFiredAt = DateTime.fromMillisecondsSinceEpoch(0);
  static const _dedupeWindow = Duration(milliseconds: 1500);

  /// Same idea, for lore: an identical question inside [_dedupeWindow] is a
  /// repeat of one utterance, not a second question.
  String? _lastLoreText;
  DateTime _lastLoreFiredAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Runs [transcript] as a command. Resolves to `true` only when a keystroke
  /// was actually injected — a lore reply, a pending-clarification turn, and
  /// an ignored utterance all resolve to `false`. [trace] carries Mic/VAD/STT
  /// steps already recorded by [VoiceListener]; typed input (no spoken
  /// utterance behind it) passes none, so those three stages are recorded as
  /// skipped here.
  Future<bool> run(String transcript, {TraceRecorder? trace}) {
    final effectiveTrace = trace ??
        (TraceRecorder()
          ..skip('Mic', 'typed input')
          ..skip('VAD', 'typed input')
          ..skip('Speech-to-text', 'typed input'));
    final result = _lock.then((_) => _run(transcript, effectiveTrace));
    _lock = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// Bypasses the call-word gate (a typed question is unambiguous) and always
  /// goes through lore, following a pending clarification if there is one.
  Future<LoreReply?> runLore(String text) {
    final result = _lock.then((_) => _runLoreDirect(text));
    _lock = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// The main page's "ask anything" field: an addressed utterance
  /// (`"AVA, ..."`) runs the normal command/lore pipeline, call-word gated
  /// exactly like voice; a bare question with no call word skips straight to
  /// [runLore] when lore is on, so a typed question never needs a prefix.
  Future<void> ask(String text) {
    final result = _lock.then((_) => _ask(text));
    _lock = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<void> _ask(String text) async {
    final address = await _parseAddress(text);
    if (address.addressed) {
      await _run(
        text,
        TraceRecorder()
          ..skip('Mic', 'typed input')
          ..skip('VAD', 'typed input')
          ..skip('Speech-to-text', 'typed input'),
      );
      return;
    }
    if (isHelpQuestion(text)) {
      await _answerHelp(text);
      return;
    }
    if (ref.read(loreEnabledProvider)) {
      await _runLoreDirect(text);
    } else {
      state = const AsyncData(Ignored(IgnoreReason.noCallWord));
    }
  }

  static const _preResolverStages = [
    'Intent Engine',
    'Keybind Resolver',
    'Win32 Injection',
    'Spoken reply',
  ];

  Future<bool> _run(String transcript, TraceRecorder trace) async {
    final console = ref.read(consoleLogProvider);

    // Always surface the raw input text, verbose or not.
    console.transcript('Heard: "$transcript"');

    // Require "[ship name / 'ship'] + [command or question]". An utterance
    // without a recognised call word is addressed to no one — do nothing,
    // regardless of lore.
    final address = await _parseAddress(transcript);
    if (!address.addressed) {
      const reason = 'no call word';
      console.transcript('Ignored — no call word: "$transcript"');
      for (final stage in _preResolverStages) {
        trace.skip(stage, reason);
      }
      const outcome = 'Ignored — no call word';
      console.commandRun(outcome,
          data: (
            trace: trace.finish(outcome),
            keybind: null,
            notPressed: const [],
          ));
      state = const AsyncData(Ignored(IgnoreReason.noCallWord));
      return false;
    }
    final command = address.command;

    final loreEnabled = ref.read(loreEnabledProvider);
    final commandsEnabled = ref.read(enabledCommandsProvider).isNotEmpty;
    final session = ref.read(loreSessionProvider);
    final questionShaped = isQuestionShaped(command);

    LoreRepository? repo;
    var hasEntityHit = false;
    if (loreEnabled) {
      repo = await ref.read(loreRepositoryProvider.future);
      if (repo != null) hasEntityHit = repo.resolveEntities(command).isNotEmpty;
    }

    final route = routeUtterance(
      sessionPending: session.isPending,
      loreEnabled: loreEnabled,
      questionShaped: questionShaped,
      commandsEnabled: commandsEnabled,
      hasEntityHit: hasEntityHit,
      isHelpQuestion: isHelpQuestion(command),
    );

    switch (route) {
      case SessionRoute():
        // No CommandTrace for lore — its own [loreReply] log entry carries
        // its trace (mode, facts used, latency; see lore_trace_dialog.dart).
        await _continueLoreSession(command, console);
        return false;

      case HelpRoute():
        await _answerHelp(command);
        return false;

      case LoreRoute():
        await _askLoreAndReport(command, address.call, console);
        return false;

      case CommandRoute():
        return _runCommand(
          transcript,
          command,
          trace,
          console,
          loreEnabled: loreEnabled,
          hasEntityHit: hasEntityHit,
          call: address.call,
        );

      case IgnoredRoute(:final reason):
        final why = switch (reason) {
          IgnoreReason.noCommandsEnabled => 'no commands enabled',
          IgnoreReason.noCallWord => 'no call word',
          IgnoreReason.loreDisabled => 'lore disabled',
          IgnoreReason.duplicateLore => 'duplicate lore question',
          IgnoreReason.empty => 'empty',
        };
        console.transcript('Ignored — $why: "$transcript"');
        for (final stage in _preResolverStages) {
          trace.skip(stage, why);
        }
        final outcome = 'Ignored — $why';
        console.commandRun(outcome,
            data: (
              trace: trace.finish(outcome),
              keybind: null,
              notPressed: const [],
            ));
        state = AsyncData(Ignored(reason));
        return false;
    }
  }

  Future<bool> _runCommand(
    String transcript,
    String command,
    TraceRecorder trace,
    ConsoleLog console, {
    required bool loreEnabled,
    required bool hasEntityHit,
    required String? call,
  }) async {
    final now = DateTime.now();
    if (command == _lastCommand && now.difference(_lastFiredAt) < _dedupeWindow) {
      const reason = 'Duplicate — repeated, ignored';
      console.transcript('Ignored — $reason: "$transcript"');
      for (final stage in _preResolverStages) {
        trace.skip(stage, reason);
      }
      console.commandRun(reason,
          data: (
            trace: trace.finish(reason),
            keybind: null,
            notPressed: const [],
          ));
      return false;
    }

    // copyWithPrevious went @internal in riverpod 3.0 but is still the only way
    // to keep .value showing the last result while isLoading flips true.
    // ignore: invalid_use_of_internal_member
    state = const AsyncLoading<UtteranceOutcome?>().copyWithPrevious(state);
    final chainState = await AsyncValue.guard(() async {
      final chain = ref.read(executeCommandChainProvider);
      return chain.call(command, trace: trace);
    });
    final results = chainState.value?.results ?? const <CommandResult>[];
    final lastResult = results.isEmpty ? null : results.last;
    final executed = results.any((r) => r.didExecute);

    // A transcript that didn't parse as a command, or parsed under
    // confidence, gets one more look as a lore question before it's counted
    // as a failure — a misheard question ("what's my ship's cargo") can look
    // exactly like a failed command.
    if (!chainState.hasError &&
        !executed &&
        lastResult != null &&
        shouldFallbackToLore(
          outcome: lastResult.outcome,
          loreEnabled: loreEnabled,
          hasEntityHit: hasEntityHit,
        )) {
      console.transcript('Not a recognised command — trying lore: "$command"');
      await _askLoreAndReport(command, call, console);
      return false;
    }

    state = chainState.hasError
        ? AsyncValue<UtteranceOutcome?>.error(
            chainState.error!, chainState.stackTrace!)
        : AsyncData<UtteranceOutcome?>(
            lastResult == null ? null : CommandRan(lastResult));

    if (lastResult != null) {
      ref.read(lastCommandOutcomeProvider.notifier).report(lastResult.outcome);
    }

    if (executed) {
      _lastCommand = command;
      _lastFiredAt = DateTime.now();
    }

    final combinedReply = chainState.value?.combinedReply;
    if (!ref.read(spokenRepliesProvider)) {
      if (lastResult != null) trace.disabled('Spoken reply', 'spoken replies turned off');
    } else if (executed && combinedReply != null) {
      trace.add('Spoken reply', TraceStepStatus.ok, detail: combinedReply);
      unawaited(ref.read(confirmationSpeakerProvider).speak(combinedReply));
    } else if (lastResult != null) {
      trace.skip('Spoken reply', 'command did not execute');
    }

    final outcome = results.isEmpty
        ? 'Command failed'
        : results.map((r) => r.message).join('; ');
    final finished = trace.finish(outcome);
    console.commandRun(outcome, data: (
      trace: finished,
      keybind: lastResult?.keybind,
      notPressed: [
        for (final r in results)
          if (!r.didExecute) ...r.wouldPress,
      ],
    ));

    // Recognised-but-not-injected (game not running/focused) still counts as
    // a command run for the card, flagged with a warning instead of success.
    final injected = results.where((r) => r.didExecute).toList();
    final blocked = results
        .where((r) => r.outcome == CommandOutcome.gameNotFocused)
        .toList();
    final shown = injected.isNotEmpty ? injected : blocked;
    if (shown.isNotEmpty) {
      ref.read(lastExecutedCommandProvider.notifier).record(
            ExecutedCommand(
              label: shown
                  .map((r) => kIntentByAction[r.intent?.action]?.label ?? r.message)
                  .join(' · '),
              trace: finished,
              at: DateTime.now(),
              status: injected.isNotEmpty
                  ? CommandRunStatus.succeeded
                  : CommandRunStatus.notInjected,
              keys: [for (final r in shown) ...r.chords],
            ),
          );
    }

    return executed;
  }

  /// A fresh lore question (not a follow-up) — resolves the call word to a
  /// ship id when it named one, asks, reports the reply, updates the UI
  /// providers. Never throws its way out — a missing repository (lore
  /// toggled off/corpus uninstalled between the route decision and here)
  /// degrades to [IgnoreReason.loreDisabled].
  Future<void> _askLoreAndReport(
      String command, String? call, ConsoleLog console) async {
    final now = DateTime.now();
    if (command == _lastLoreText && now.difference(_lastLoreFiredAt) < _dedupeWindow) {
      console.transcript('Ignored — duplicate lore question: "$command"');
      state = const AsyncData(Ignored(IgnoreReason.duplicateLore));
      return;
    }

    final ask = await ref.read(askLoreProvider.future);
    if (ask == null) {
      state = const AsyncData(Ignored(IgnoreReason.loreDisabled));
      return;
    }

    String? addressedShipId;
    if (call != null) {
      final repo = await ref.read(loreRepositoryProvider.future);
      final hits = repo?.resolveEntities(call, limit: 1) ?? const [];
      if (hits.isNotEmpty && hits.first.ref.kind == EntityKind.ship) {
        addressedShipId = hits.first.ref.id;
      }
    }

    final reply = await ask.ask(command,
        languageTag: ref.read(replyLanguageProvider), addressedCall: addressedShipId);
    _lastLoreText = command;
    _lastLoreFiredAt = now;
    syncLoreUi(ref, ask.session);

    console.loreReply(command, data: reply);
    state = AsyncData(LoreReplied(reply));
  }

  /// A follow-up while a lore clarification is pending (`[call] + "size
  /// three"`). Leaves state untouched (and the session pending) when the
  /// utterance still doesn't resolve the pending facet — nothing to report
  /// yet, same as the old "duplicate" early-outs never touched state either.
  Future<void> _continueLoreSession(String command, ConsoleLog console) async {
    final ask = await ref.read(askLoreProvider.future);
    final session = ref.read(loreSessionProvider);
    if (ask == null) {
      // The session claims to be pending but the repository is gone (lore
      // toggled off, or the corpus was removed mid-session) — drop it rather
      // than leave the pilot stuck waiting forever.
      session.cancel();
      syncLoreUi(ref, session);
      state = const AsyncData(Ignored(IgnoreReason.loreDisabled));
      return;
    }

    final reply =
        await ask.continueSession(command, languageTag: ref.read(replyLanguageProvider));
    syncLoreUi(ref, session);
    if (reply == null) return;

    console.loreReply(command, data: reply);
    state = AsyncData(LoreReplied(reply));
  }

  Future<LoreReply?> _runLoreDirect(String text) async {
    final session = ref.read(loreSessionProvider);
    final ask = await ref.read(askLoreProvider.future);
    if (ask == null) return null;

    // A follow-up that still doesn't resolve the pending facet returns null
    // (session stays pending, same as the voice path) — it never silently
    // becomes a brand-new question.
    final languageTag = ref.read(replyLanguageProvider);
    final reply = session.isPending
        ? await ask.continueSession(text, languageTag: languageTag)
        : await ask.ask(text, languageTag: languageTag);
    syncLoreUi(ref, session);
    if (reply != null) {
      ref.read(consoleLogProvider).loreReply(text, data: reply);
      state = AsyncData(LoreReplied(reply));
    }
    return reply;
  }

  /// A question about A.V.A itself ("what can you help me with?"), not the
  /// corpus — no repo/LLM call, built synchronously from already-curated
  /// data (`lib/game/domain/assistant_help.dart`). Reported through the same
  /// [LoreReplied]/`console.loreReply` plumbing as a real lore turn so it
  /// shows up in the log panel with a working DETAILS trace, without a new
  /// outcome type or UI.
  Future<void> _answerHelp(String question) async {
    final enabled = ref.read(enabledCommandsProvider);
    final commands = [
      for (final s in kIntentCatalog) if (enabled.contains(s.action)) s,
    ];
    final loreAvailable = ref.read(loreEnabledProvider);
    final answer = buildHelpAnswer(enabledCommands: commands, loreAvailable: loreAvailable);
    final reply = LoreReply(
      answer: answer,
      sources: const ['A.V.A'],
      languageTag: ref.read(replyLanguageProvider),
      mode: LoreReplyMode.template,
      outcome: LoreOutcome.answered,
    );
    ref.read(consoleLogProvider).loreReply(question, data: reply);
    state = AsyncData(LoreReplied(reply));
  }

  /// Splits [transcript] into `[call] + [rest]`, or [AddressParse.notAddressed]
  /// when there's no recognised call word. Degrades to "no gate" only if the
  /// lexicon asset fails to load.
  Future<AddressParse> _parseAddress(String transcript) async {
    final ShipLexicon lexicon;
    try {
      lexicon = await ref.read(shipLexiconProvider.future);
    } catch (e) {
      ref.read(consoleLogProvider).warning('Ship lexicon unavailable ($e)');
      return AddressParse(addressed: true, command: transcript);
    }
    return parseAddressedCommand(transcript, lexicon: lexicon);
  }
}
