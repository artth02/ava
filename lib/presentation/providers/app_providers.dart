import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/ml/text_embedder.dart';
import '../../game/domain/telemetry/game_telemetry.dart';
import '../../game/data/intent/live_topic_matcher.dart';
import '../../game/domain/telemetry/live_questions.dart';
import '../../game/domain/telemetry/telemetry_link.dart';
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
import '../../core/platform/global_hotkey_hook_windows.dart';
import '../../core/platform/input_injector.dart';
import '../../core/platform/input_injector_fake.dart';
import '../../core/platform/input_injector_windows.dart';
import '../../core/platform/process_job.dart';
import '../../core/platform/process_job_fake.dart';
import '../../core/platform/process_job_windows.dart';
import '../../core/queue/serial_action_queue.dart';
import '../../core/text/normalize.dart';
import '../../core/trace/command_trace.dart';
import '../../domain/intent_engine.dart';
import '../../domain/small_talk.dart';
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
import '../../game/domain/command_reply.dart';
import '../../game/domain/intent_catalog.dart';
import '../../game/domain/lore/lore_entities.dart';
import '../../game/domain/lore/lore_reply.dart';
import '../../game/domain/lore/lore_turn_log.dart';
import '../../game/domain/lore/lore_session.dart';
import '../../game/domain/lore/question_parser.dart';
import '../../game/domain/lore/utterance_router.dart';
import '../../game/domain/profile/pilot_profile.dart';
import '../../game/domain/profile/profile_statement.dart';
import '../../domain/repositories/intent_parser.dart';
import '../../game/domain/repositories/keybind_repository.dart';
import '../../game/domain/ship_lexicon.dart';
import '../../game/domain/usecases/ask_lore.dart' show describeHits;
import '../../game/domain/usecases/execute_command_chain.dart';
import '../../game/domain/usecases/execute_voice_command.dart';
import '../../game/domain/utterance_outcome.dart';
import 'ava_state_provider.dart';
import 'chat_providers.dart';
import 'persona_providers.dart';
import 'corpus_update_providers.dart';
import 'game_data_providers.dart';
import 'last_ship_provider.dart';
import 'live_matcher_provider.dart';
import 'lore_providers.dart';
import 'telemetry_providers.dart';
import 'wearing_providers.dart';
import 'profile_providers.dart';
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
  final GlobalHotkeyHook hook =
      Platform.isWindows ? WindowsGlobalHotkeyHook() : FakeGlobalHotkeyHook();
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

/// Picks each spoken confirmation. Watches nothing, so it outlives
/// [executeVoiceCommandProvider]'s rebuilds and keeps what it said last.
final replyPickerProvider =
    Provider<ReplyPicker>((ref) => ReplyPicker(persona: () => ref.read(personaProvider)));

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
    replies: ref.watch(replyPickerProvider),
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
  // A persona's name is a call word too, while the persona is on.
  return ShipLexicon.fromJson(json).withCallWords(ref.watch(personaCallWordsProvider));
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

/// Payload attached to a [LogKind.commandRun] entry — the finished trace plus
/// the keybind it resolved to (if any), and — for a command that was
/// recognised but not run — the chords it would have pressed, for the Logs
/// tab's dimmed chips + details.
typedef CommandRunLogData = ({
  CommandTrace trace,
  Keybind? keybind,
  List<Keybind> notPressed,
});

/// What routing already did for a lore turn: the utterance's resolved names
/// (null when lore had no repository to resolve against) and the recorder
/// holding that step's timing.
typedef _LoreTurnStart = ({List<EntityHit>? hits, TraceRecorder trace});

/// How long a question waits for the game data to arrive.
const Duration kQuestionWaits = Duration(minutes: 2);

final commandRunnerProvider =
    AsyncNotifierProvider<CommandRunner, UtteranceOutcome?>(CommandRunner.new);

class CommandRunner extends AsyncNotifier<UtteranceOutcome?> {
  @override
  Future<UtteranceOutcome?> build() async => null;

  /// The last question there was no game data for, kept for
  /// [kQuestionWaits]: it is answered when the data comes in.
  ({String text, ChatInput via, LoreUnavailableNote note})? _waiting;

  void _noGameData(String text, ChatInput via) {
    final note = LoreUnavailableNote(ref.read(gameDataAvailabilityProvider));
    _chat(note);
    if (note.cause is LoreOff) return;
    _waiting = (text: text, via: via, note: note);
    ref.read(corpusUpdateProvider.notifier).wanted();
  }

  /// There is game data to answer from now: the question that wanted it gets
  /// its answer.
  void gameDataArrived() {
    final waiting = _waiting;
    _waiting = null;
    if (waiting == null || DateTime.now().difference(waiting.note.at) > kQuestionWaits) return;
    waiting.note.answered = true;
    unawaited(_inTurn(() async {
      final text = waiting.text;
      if (await _handleProfile(text, await _resolve(text), via: waiting.via)) return;
      await _runLoreDirect(text);
    }));
  }

  /// One turn at a time; new game data waits for the turn to end.
  Future<T> _inTurn<T>(Future<T> Function() turn) {
    final result = _lock.then((_) => ref.read(questionActivityProvider).during(turn));
    _lock = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// Serializes overlapping utterances so two commands (or a command and a
  /// lore turn) can't race through the use case + injection queue. Chained,
  /// error-swallowing.
  Future<void> _lock = Future<void>.value();

  /// Last addressed command text actually run + when. An identical command
  /// inside [kUtteranceRepeatWindow] is a repeat of one utterance (the
  /// streaming path emits an early *and* an endpoint transcript) and is not
  /// run again — kept at the whole-chain level (not per clause/action) so a
  /// multi-command chain's early clauses don't misfire a second time just
  /// because the chain's *last* action differs from its first.
  String? _lastCommand;
  DateTime _lastFiredAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Same idea, for lore: an identical question inside
  /// [kUtteranceRepeatWindow] is a repeat of one utterance, not a second
  /// question.
  String? _lastLoreText;
  DateTime _lastLoreFiredAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Runs [transcript] as a command. Resolves to `true` only when a keystroke
  /// was actually injected — a lore reply, a pending-clarification turn, and
  /// an ignored utterance all resolve to `false`. [trace] carries Mic/VAD/STT
  /// steps already recorded by [VoiceListener]; typed input (no spoken
  /// utterance behind it) passes none, so those three stages are recorded as
  /// skipped here. [held]: said while the talk key was held, so it is meant
  /// for A.V.A and needs no call word.
  Future<bool> run(String transcript, {TraceRecorder? trace, bool held = false}) {
    final via = trace == null ? ChatInput.typed : ChatInput.voice;
    if (via == ChatInput.typed) _chat(PilotMessage(transcript, via: via));
    return _inTurn(() => _run(transcript, trace ?? _typedTrace(), via: via, held: held));
  }

  /// Bypasses the call-word gate (a typed question is unambiguous) and always
  /// goes through lore, following a pending clarification if there is one.
  Future<LoreReply?> runLore(String text) {
    _chat(PilotMessage(text, via: ChatInput.typed));
    return _inTurn(() => _runLoreDirect(text));
  }

  /// The main page's "ask anything" field: an addressed utterance
  /// (`"AVA, ..."`) runs the normal command/lore pipeline, call-word gated
  /// exactly like voice; a bare question with no call word skips straight to
  /// [runLore] when lore is on, so a typed question never needs a prefix.
  /// The typed text shows in the chat at once, before any reply.
  Future<void> ask(String text) {
    _chat(PilotMessage(text, via: ChatInput.typed));
    return _inTurn(() => _ask(text));
  }

  static TraceRecorder _typedTrace() => TraceRecorder()
    ..skip('Mic', 'typed input')
    ..skip('VAD', 'typed input')
    ..skip('Speech-to-text', 'typed input');

  void _chat(ChatMessage message) =>
      ref.read(chatLogProvider.notifier).add(message);

  Future<void> _ask(String text) async {
    final address = await _parseAddress(text);
    if (address.addressed) {
      await _run(text, _typedTrace(), via: ChatInput.typed);
      return;
    }
    if (await _handleLive(text)) return;
    // Typed text never needs a call word, a profile statement included.
    if (await _handleProfile(text, await _resolve(text), via: ChatInput.typed)) return;
    if (isHelpQuestion(text)) {
      await _answerHelp(text);
      return;
    }
    if (smallTalkOf(text) != null) {
      _answerSmallTalk(text);
      return;
    }
    if (ref.read(loreEnabledProvider)) {
      await _runLoreDirect(text);
    } else {
      _chat(NeedsCallWordNote());
      state = const AsyncData(Ignored(IgnoreReason.noCallWord));
    }
  }

  static const _preResolverStages = [
    'Intent Engine',
    'Keybind Resolver',
    'Win32 Injection',
    'Spoken reply',
  ];

  /// [via] typed: the caller already put the text in the chat. Spoken text
  /// only goes there once it's addressed (background speech never does).
  Future<bool> _run(String transcript, TraceRecorder trace,
      {required ChatInput via, bool held = false}) async {
    final console = ref.read(consoleLogProvider);

    // Always surface the raw input text, verbose or not.
    console.transcript('Heard: "$transcript"');

    // Require "[ship name / 'ship'] + [command or question]". An utterance
    // without a recognised call word is addressed to no one — do nothing,
    // regardless of lore. Holding the talk key is the address itself; a call
    // said anyway is still taken off.
    final address = await _parseAddress(transcript, held: held);
    if (!address.addressed) {
      if (via == ChatInput.voice && await _answerUnaddressed(transcript, console)) {
        return false;
      }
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
    if (via == ChatInput.voice) _chat(PilotMessage(transcript, via: via));

    final loreEnabled = ref.read(loreEnabledProvider);
    final commandsEnabled = ref.read(enabledCommandsProvider).isNotEmpty;
    final session = ref.read(loreSessionProvider);

    // Names are resolved once per utterance: routing needs them, and the
    // lore turn reuses them (and this timing) rather than resolving again.
    final loreTrace = TraceRecorder();
    List<EntityHit>? loreHits;
    if (loreEnabled) {
      final repo = await ref.read(loreRepositoryProvider.future);
      if (repo != null) {
        loreHits = loreTrace.stepSync<List<EntityHit>>(
            'Resolve names', () => repo.resolveEntities(command),
            detail: describeHits);
      }
    }
    final hits = loreHits ?? const <EntityHit>[];
    final hasEntityHit = hits.isNotEmpty;
    // What is asked for, not how it is worded: "can you turn on the lights?"
    // is an action, "can you tell me where …" a question. "The second one"
    // or "and the Arrow" in a lore conversation is one too, "?" or not.
    final questionShaped =
        asksForInfo(command, hits) || (loreHits != null && _pointsBack(command, hits, session));
    final lore = (hits: loreHits, trace: loreTrace);

    if (await _handleLive(command)) return false;

    // The pilot's own progress comes first: "I bought a Gladius" is neither
    // a command nor an answer to a pending ask, and "what's on my Gladius?"
    // is theirs, not the stock ship's.
    if (await _handleProfile(command, loreHits, via: via, call: address.call)) return false;

    // An optional "closest spots" offer only takes a place or a yes/no — any
    // other utterance drops it and is routed as if nothing were pending.
    final claimed = session.claims(command, hits);
    if (!claimed && session.hasOffer) {
      session.cancel();
      syncLoreUi(ref, session);
    }

    final route = routeUtterance(
      sessionPending: claimed,
      loreEnabled: loreEnabled,
      questionShaped: questionShaped,
      commandsEnabled: commandsEnabled,
      hasEntityHit: hasEntityHit,
      isHelpQuestion: isHelpQuestion(command),
      isLocationStatement: isLocationStatement(command, hits),
      isSmallTalk: smallTalkOf(command) != null,
    );

    switch (route) {
      case SessionRoute():
        // No CommandTrace for lore — its own [loreReply] log entry carries
        // its trace (mode, facts used, latency; see lore_details.dart).
        await _continueLoreSession(command, console, lore);
        return false;

      case HelpRoute():
        await _answerHelp(command);
        return false;

      case SmallTalkRoute():
        _answerSmallTalk(command);
        return false;

      case LoreRoute():
        await _askLoreAndReport(command, address.call, console, lore);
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
          lore: lore,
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
        final finished = trace.finish(outcome);
        console.commandRun(outcome,
            data: (
              trace: finished,
              keybind: null,
              notPressed: const [],
            ));
        // A repeat was already answered; the rest were addressed to A.V.A
        // and deserve a word on why nothing happened.
        if (reason != IgnoreReason.duplicateLore) {
          _chat(CommandFeedback(
            status: CommandFeedbackStatus.ignored,
            label: outcome,
            trace: finished,
            ignored: reason,
          ));
        }
        state = AsyncData(Ignored(reason));
        return false;
    }
  }

  /// Speech with no call word that A.V.A still answers (`routeUnaddressed`):
  /// a game question, or a reply or follow-up while a lore conversation is
  /// going on. Commands never run without the call word. True when lore took
  /// it; false leaves it ignored.
  Future<bool> _answerUnaddressed(String text, ConsoleLog console) async {
    if (!ref.read(loreEnabledProvider)) return false;
    final session = ref.read(loreSessionProvider);
    final questionShaped = isQuestionShaped(text);
    final inConversation = session.talkedWithin(kUnaddressedWindow);
    // Chatter and noise stop here, before any name lookup.
    if (!questionShaped && !inConversation) return false;
    final repo = await ref.read(loreRepositoryProvider.future);
    if (repo == null) return false;

    final loreTrace = TraceRecorder();
    final hits = loreTrace.stepSync<List<EntityHit>>(
        'Resolve names', () => repo.resolveEntities(text),
        detail: describeHits);
    final route = _unaddressedRoute(text, hits, session,
        questionShaped: questionShaped, inConversation: inConversation);
    if (route == null) return false;

    final lore = (hits: hits, trace: loreTrace);
    if (route is SmallTalkRoute) {
      _chat(PilotMessage(text, via: ChatInput.voice));
      _answerSmallTalk(text);
      return true;
    }
    if (route case LoreRoute(quiet: true)) {
      // Maybe not meant for A.V.A: only an answer enters the chat.
      final ask = await ref.read(askLoreProvider.future);
      final reply = await ask?.askIfAnswerable(text,
          languageTag: ref.read(replyLanguageProvider), hits: hits, trace: loreTrace);
      if (reply == null) return false;
      console.transcript('No call word, but in a conversation: "$text"');
      _chat(PilotMessage(text, via: ChatInput.voice));
      syncLoreUi(ref, session);
      _lastLoreText = text;
      _lastLoreFiredAt = DateTime.now();
      _logLore(console, text, reply);
      state = AsyncData(LoreReplied(reply));
      return true;
    }

    console.transcript('No call word, but a game question: "$text"');
    _chat(PilotMessage(text, via: ChatInput.voice));
    if (route is SessionRoute) {
      await _continueLoreSession(text, console, lore);
    } else {
      // A new question replaces whatever was still waiting for an answer.
      if (session.isPending) {
        session.cancel();
        syncLoreUi(ref, session);
      }
      await _askLoreAndReport(text, null, console, lore);
    }
    return true;
  }

  Future<bool> _runCommand(
    String transcript,
    String command,
    TraceRecorder trace,
    ConsoleLog console, {
    required bool loreEnabled,
    required bool hasEntityHit,
    required String? call,
    required _LoreTurnStart lore,
  }) async {
    final now = DateTime.now();
    if (command == _lastCommand &&
        now.difference(_lastFiredAt) < kUtteranceRepeatWindow) {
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
      await _askLoreAndReport(command, call, console, lore);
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
    String? say;
    if (!ref.read(spokenRepliesProvider)) {
      if (lastResult != null) trace.disabled('Spoken reply', 'spoken replies turned off');
    } else if (executed && combinedReply != null) {
      trace.add('Spoken reply', TraceStepStatus.ok, detail: combinedReply);
      say = combinedReply;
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

    // Recognised-but-not-injected (game not running/focused) is shown like a
    // run, flagged with a warning instead of success; anything else that
    // didn't run says why, with the keys it would have pressed.
    final injected = results.where((r) => r.didExecute).toList();
    final blocked = results
        .where((r) => r.outcome == CommandOutcome.gameNotFocused)
        .toList();
    final shown = injected.isNotEmpty ? injected : blocked;
    final feedback = CommandFeedback(
      reply: executed ? combinedReply : null,
      status: injected.isNotEmpty
          ? CommandFeedbackStatus.executed
          : blocked.isNotEmpty
              ? CommandFeedbackStatus.notInjected
              : CommandFeedbackStatus.failed,
      label: shown.isEmpty
          ? outcome
          : shown
              .map((r) => switch (kIntentByAction[r.intent?.action]) {
                    final spec? => commandTitle(spec, r.intent?.sourceText ?? ''),
                    null => r.message,
                  })
              .join(' · '),
      trace: finished,
      keys: [for (final r in shown) ...r.chords],
      notPressed: [
        for (final r in results)
          if (!r.didExecute) ...r.wouldPress,
      ],
    );
    _chat(feedback);
    if (say != null) {
      unawaited(ref.read(confirmationSpeakerProvider).speak(say, of: feedback));
    }

    return executed;
  }

  /// A fresh lore question (not a follow-up) — resolves the call word to a
  /// ship id when it named one, asks, reports the reply, updates the UI
  /// providers. Never throws its way out — a missing repository (lore
  /// toggled off/corpus uninstalled between the route decision and here)
  /// degrades to [IgnoreReason.loreDisabled].
  Future<void> _askLoreAndReport(
      String command, String? call, ConsoleLog console, _LoreTurnStart lore) async {
    final now = DateTime.now();
    if (command == _lastLoreText &&
        now.difference(_lastLoreFiredAt) < kUtteranceRepeatWindow) {
      console.transcript('Ignored — duplicate lore question: "$command"');
      state = const AsyncData(Ignored(IgnoreReason.duplicateLore));
      return;
    }

    final ask = await ref.read(askLoreProvider.future);
    if (ask == null) {
      _noGameData(command, ChatInput.voice);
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

    final reply = await _withWorth(
        command,
        lore.hits,
        await ask.ask(command,
            languageTag: ref.read(replyLanguageProvider),
            addressedCall: addressedShipId,
            hits: lore.hits,
            trace: lore.trace));
    _lastLoreText = command;
    _lastLoreFiredAt = now;
    syncLoreUi(ref, ask.session);

    _logLore(console, command, reply);
    state = AsyncData(LoreReplied(reply));
  }

  /// A follow-up while a lore clarification is pending (`[call] + "size
  /// three"`). Leaves state untouched (and the session pending) when the
  /// utterance still doesn't resolve the pending facet — nothing to report
  /// yet, same as the old "duplicate" early-outs never touched state either.
  Future<void> _continueLoreSession(
      String command, ConsoleLog console, _LoreTurnStart lore) async {
    final ask = await ref.read(askLoreProvider.future);
    final session = ref.read(loreSessionProvider);
    if (ask == null) {
      // The session claims to be pending but the repository is gone (lore
      // toggled off, or the corpus was removed mid-session) — drop it rather
      // than leave the pilot stuck waiting forever.
      session.cancel();
      syncLoreUi(ref, session);
      _chat(LoreUnavailableNote(ref.read(gameDataAvailabilityProvider)));
      state = const AsyncData(Ignored(IgnoreReason.loreDisabled));
      return;
    }

    final reply = await ask.continueSession(command,
        languageTag: ref.read(replyLanguageProvider), hits: lore.hits, trace: lore.trace);
    syncLoreUi(ref, session);
    if (reply == null) {
      _noteStillWaiting(session);
      return;
    }

    _logLore(console, command, reply);
    state = AsyncData(LoreReplied(reply));
  }

  /// [text]'s names, or null when lore can't resolve any (off, no corpus).
  Future<List<EntityHit>?> _resolve(String text) async {
    if (!ref.read(loreEnabledProvider)) return null;
    final repo = await ref.read(loreRepositoryProvider.future);
    return repo?.resolveEntities(text);
  }

  /// A question about right now, answered from the running game. False when it
  /// isn't one, or "Live data" is off (the question then goes on as before).
  Future<bool> _handleLive(String text) async {
    if (!ref.read(telemetryEnabledProvider)) return false;
    final topic = liveTopicOf(text) ?? await _liveTopicByMeaning(text);
    if (topic == null) return false;
    final connection = ref.read(telemetryProvider).value;
    final live = connection?.state;
    // Armor comes from the log, so it needs no connection.
    final worn = ref.read(wearingProvider).value;
    final last = ref.read(lastShipProvider);
    final known = (topic == LiveTopic.wearing && worn != null) || (last != null && asksAboutShip(topic));
    final answer = live == null && !known
        ? switch (connection?.status) {
            TelemetryStatus.passphraseNeeded => 'I need the game\'s passphrase first. Add it under Live data.',
            TelemetryStatus.passphraseRefused => 'The game refused the passphrase. Copy it again under Live data.',
            TelemetryStatus.gameNotRunning => "Star Citizen isn't running.",
            TelemetryStatus.notOffered => "The game isn't answering. Check that Game Telemetry is on.",
            _ => "I'm still connecting to the game. Ask me again in a moment.",
          }
        : answerLive(topic, live ?? const LiveState(),
            lastShip: last?.ship,
            lastSeen: last == null ? Duration.zero : DateTime.now().difference(last.at),
            worn: {
            for (final MapEntry(:key, :value) in (worn?.pieces ?? const {}).entries) key: value?.name,
          });
    // The value is never logged.
    ref.read(consoleLogProvider).info('Answered from live data: ${topic.name}');
    final told = ProfileAnswer(answer);
    _chat(told);
    _sayAnswer(told);
    state = AsyncData(ProfileReplied(answer));
    return true;
  }

  /// Wording the patterns don't know, matched by meaning. A question naming a
  /// ship or a place is about the game's data, not about right now.
  Future<LiveTopic?> _liveTopicByMeaning(String text) async {
    final matcher = ref.read(liveTopicMatcherProvider).value;
    if (matcher == null || !LiveTopicMatcher.mayBeLive(text)) return null;
    final hits = await _resolve(text) ?? const <EntityHit>[];
    if (hits.any((h) => h.ref.kind == EntityKind.ship || h.ref.kind == EntityKind.location)) return null;
    return matcher.match(text);
  }

  /// A statement about the pilot's own progress is learned, a question about
  /// it answered from their profile. True when the profile took [text].
  /// [hits] null (no names to go on) still lets "scratch that" undo.
  Future<bool> _handleProfile(String text, List<EntityHit>? hits,
      {required ChatInput via, String? call}) async {
    final statement = parseProfileStatement(text, hits ?? const []);
    if (statement != null && (hits != null || statement is UndoLast)) {
      final learn = await ref.read(learnFromPilotProvider.future);
      final outcome = await learn.learn(statement,
          source: via == ChatInput.voice ? ChangeSource.voice : ChangeSource.typed,
          utterance: text);
      ref.read(consoleLogProvider).info('Profile: ${outcome.reply}');
      final noted = LearnedFact(ref.read(personaProvider)?.noted(outcome.reply) ?? outcome.reply,
          changeId: outcome.change?.id);
      _chat(noted);
      _sayAnswer(noted);
      state = AsyncData(ProfileReplied(outcome.reply));
      return true;
    }
    if (hits == null) return false;
    final questions = await ref.read(profileQuestionsProvider.future);
    if (questions == null) return false;
    final pilot = await (await ref.read(pilotProfileRepositoryProvider.future)).snapshot();
    final answer = await questions.answer(text, hits, pilot,
        addressedShipId: await _addressedShipId(call));
    if (answer == null) return false;
    ref.read(consoleLogProvider).info('Profile: $answer');
    final told = ProfileAnswer(answer);
    _chat(told);
    _sayAnswer(told);
    state = AsyncData(ProfileReplied(answer));
    return true;
  }

  /// The corpus ship a call word names ("Gladius, …"), or null.
  Future<String?> _addressedShipId(String? call) async {
    if (call == null) return null;
    final repo = await ref.read(loreRepositoryProvider.future);
    final hits = repo?.resolveEntities(call, limit: 1) ?? const [];
    return hits.isNotEmpty && hits.first.ref.kind == EntityKind.ship ? hits.first.ref.id : null;
  }

  /// The chat's Undo on a learned fact.
  Future<void> undoChange(String changeId) async {
    final repo = await ref.read(pilotProfileRepositoryProvider.future);
    final history = await repo.watchHistory().first;
    final change = history.where((c) => c.id == changeId).firstOrNull;
    final reply = switch (await repo.undo(changeId)) {
      UndoResult.undone => 'Undone: ${change?.summary ?? 'that'}.',
      UndoResult.changedSince =>
        "I can't undo ${change?.summary ?? 'that'}: something changed it since.",
      UndoResult.alreadyUndone => 'Already undone.',
      UndoResult.notFound => 'Nothing to undo.',
    };
    ref.read(consoleLogProvider).info('Profile: $reply');
    _chat(LearnedFact(reply));
  }

  /// "Where can I sell my Quantainium?": the lore answer, plus what the
  /// pilot's own cargo of it would fetch.
  Future<LoreReply> _withWorth(String question, List<EntityHit>? hits, LoreReply reply) async {
    final n = normalizeName(question);
    if (!RegExp(r'\bsell\b').hasMatch(n) || !RegExp(r'\b(?:my|our)\b').hasMatch(n)) return reply;
    final commodity =
        (hits ?? await _resolve(question) ?? const <EntityHit>[])
            .where((h) => h.ref.kind == EntityKind.commodity)
            .firstOrNull;
    final questions = await ref.read(profileQuestionsProvider.future);
    if (commodity == null || questions == null) return reply;
    final pilot = await (await ref.read(pilotProfileRepositoryProvider.future)).snapshot();
    final worth = await questions.sellWorth(commodity.ref.id, pilot);
    return worth == null ? reply : reply.copyWith(answer: '${reply.answer} $worth');
  }

  /// The reply entry (DETAILS opens its trace) plus its cost on one line, so
  /// a slow or CPU-heavy turn shows in the log without opening anything; and
  /// the reply's balloon in the chat.
  void _logLore(ConsoleLog console, String question, LoreReply reply) {
    reply = _inPersona(reply);
    console.loreReply(question, data: reply);
    if (reply.stages.isNotEmpty) console.info('Lore turn ${stageSummary(reply)}');
    final answer = AvaAnswer(question: question, reply: reply);
    _chat(answer);
    _sayAnswer(answer);
    if (ref.read(loreTurnLogEnabledProvider)) unawaited(_keepTurn(console, answer));
  }

  /// One line in the turn log (never the reason a turn fails: a log that
  /// cannot be written is a warning in the console, not an error for the pilot).
  Future<void> _keepTurn(ConsoleLog console, AvaAnswer answer) async {
    try {
      final log = await ref.read(loreTurnLogProvider.future);
      await log.record(LoreTurnRecord.of(answer.question, answer.reply, at: answer.at));
    } on Object catch (e) {
      console.warning('Could not keep this turn in the log: $e');
    }
  }

  /// A short plain answer from the game's data, with the persona's frame
  /// when one is on and the dice say so. The facts are never touched; a
  /// hedge, an ask, an offer, a table, A.V.A's own help and small talk are
  /// left as they are.
  LoreReply _inPersona(LoreReply reply) {
    final persona = ref.read(personaProvider);
    if (persona == null ||
        reply.outcome != LoreOutcome.answered ||
        reply.hedged ||
        reply.followUp != null ||
        reply.table != null ||
        reply.sources.contains('A.V.A')) {
      return reply;
    }
    final framed = persona.frameLore(reply.answer);
    return framed == null ? reply : reply.copyWith(answer: framed);
  }

  /// An answer in the chat is also said aloud while spoken replies are on,
  /// in its spoken form (units as words, layout marks as pauses). A table
  /// under it stays on screen: [LoreReply.answer] is its spoken summary.
  void _sayAnswer(ChatMessage message) {
    if (!ref.read(spokenRepliesProvider)) return;
    final line = spokenLineOf(message);
    if (line == null) return;
    unawaited(ref.read(confirmationSpeakerProvider).speak(line, of: message));
  }

  /// A message that didn't answer the pending ask gets no reply of its own
  /// (the session stays pending); the chat says what's still awaited.
  void _noteStillWaiting(LoreSession session) {
    if (session.isPending) _chat(StillWaitingNote(session.state));
  }

  Future<LoreReply?> _runLoreDirect(String text) async {
    final session = ref.read(loreSessionProvider);
    final ask = await ref.read(askLoreProvider.future);
    if (ask == null) {
      _noGameData(text, ChatInput.typed);
      return null;
    }

    // A follow-up that still doesn't resolve the pending facet returns null
    // (session stays pending, same as the voice path) — it never silently
    // becomes a brand-new question.
    final languageTag = ref.read(replyLanguageProvider);
    final reply = session.isPending
        ? await ask.continueSession(text, languageTag: languageTag)
        : await _withWorth(text, null, await ask.ask(text, languageTag: languageTag));
    syncLoreUi(ref, session);
    if (reply != null) {
      _logLore(ref.read(consoleLogProvider), text, reply);
      state = AsyncData(LoreReplied(reply));
    } else {
      _noteStillWaiting(session);
    }
    return reply;
  }

  /// A question about A.V.A itself ("what can you help me with?"), not the
  /// corpus — no repo/LLM call, built synchronously from already-curated
  /// data (`lib/game/domain/assistant_help.dart`). Reported through the same
  /// [LoreReplied]/[_logLore] plumbing as a real lore turn so it shows up in
  /// the chat and the log with a working DETAILS trace, without a new outcome
  /// type or UI.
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
    _logLore(ref.read(consoleLogProvider), question, reply);
    state = AsyncData(LoreReplied(reply));
  }

  /// What [routeUnaddressed] makes of [text] (names already resolved: [hits]).
  static Route? _unaddressedRoute(String text, List<EntityHit> hits, LoreSession session,
      {required bool questionShaped, required bool inConversation}) {
    final frame = const QuestionParser().parse(text, entityHits: hits);
    return routeUnaddressed(
      questionShaped: questionShaped,
      namesGameData: namesGameVocabulary(frame, text, hits),
      inConversation: inConversation,
      sessionTakes: session.claimsUnaddressed(text, hits),
      locationStatement: isLocationStatement(text, hits),
      followsUp: (session.lastSubject != null || session.lastPlace != null) && frame.followsUp,
      // "And the Arrow", "the second one": no "?" from the speech engine,
      // but plainly the conversation going on.
      pointsBack: _pointsBack(text, hits, session, frame: frame),
      smallTalk: smallTalkOf(text) != null,
    );
  }

  /// Whether [text], said while A.V.A was speaking, should cut the reply off
  /// (`SpokenReplyPlayer.interrupts`, [interruptsReply]): a request to stop,
  /// anything with the call word, or a question A.V.A would answer without
  /// it. Synchronous, from what is already loaded: with the ship lexicon or
  /// the corpus not loaded yet, only what can be told without them counts.
  bool interruptsSpokenReply(String text) {
    final lexicon = ref.read(shipLexiconProvider).value;
    final addressed = lexicon != null && parseAddressedCommand(text, lexicon: lexicon).addressed;
    var answered = false;
    final repo = ref.read(loreEnabledProvider) ? ref.read(loreRepositoryProvider).value : null;
    if (!addressed && repo != null) {
      final session = ref.read(loreSessionProvider);
      final questionShaped = isQuestionShaped(text);
      final inConversation = session.talkedWithin(kUnaddressedWindow);
      if (questionShaped || inConversation) {
        final route = _unaddressedRoute(text, repo.resolveEntities(text), session,
            questionShaped: questionShaped, inConversation: inConversation);
        // Not a quiet try (any question in a conversation) nor small talk:
        // those may be someone else talking.
        answered = route is SessionRoute || (route is LoreRoute && !route.quiet);
      }
    }
    return interruptsReply(text, addressed: addressed, answeredUnaddressed: answered);
  }

  /// [text] points back at the lore conversation: an ordinal naming an entry
  /// of the last answer ("the second one"), or a name and only glue ("and
  /// the Arrow") with a question to ask again.
  static bool _pointsBack(String text, List<EntityHit> hits, LoreSession session,
      {QuestionFrame? frame}) {
    if (ordinalReference(text) case final ordinal? when session.mentionedAt(ordinal) != null) {
      return true;
    }
    // A bare name ("quantum drive") may be a command: only words that point
    // back make it the conversation.
    if (session.lastQuestion == null || hits.isEmpty || !_backOpener.hasMatch(normalizeName(text))) {
      return false;
    }
    return (frame ?? const QuestionParser().parse(text, entityHits: hits)).elliptical;
  }

  static final _backOpener =
      RegExp(r'^(?:and|what about|how about|no|nope|not|i meant|i mean|actually|instead|then)\b');

  /// Thanks, a greeting, "that's all": a short line back, through the same
  /// chat/log plumbing as [_answerHelp]. "That's all" also closes the
  /// conversation, so speech without the call word stops being taken as
  /// part of it.
  void _answerSmallTalk(String text) {
    final kind = smallTalkOf(text)!;
    if (kind.endsConversation) ref.read(loreSessionProvider).endConversation();
    final reply = LoreReply(
      answer: ref.read(personaProvider)?.smallTalk(kind.name) ?? smallTalkReply(kind, _smallTalkCount++),
      sources: const ['A.V.A'],
      languageTag: ref.read(replyLanguageProvider),
      mode: LoreReplyMode.template,
      outcome: LoreOutcome.answered,
    );
    _logLore(ref.read(consoleLogProvider), text, reply);
    state = AsyncData(LoreReplied(reply));
  }

  int _smallTalkCount = 0;

  /// Splits [transcript] into `[call] + [rest]`, or [AddressParse.notAddressed]
  /// when there's no recognised call word. Degrades to "no gate" only if the
  /// lexicon asset fails to load.
  Future<AddressParse> _parseAddress(String transcript, {bool held = false}) async {
    final ShipLexicon lexicon;
    try {
      lexicon = await ref.read(shipLexiconProvider.future);
    } catch (e) {
      ref.read(consoleLogProvider).warning('Ship lexicon unavailable ($e)');
      return AddressParse(addressed: true, command: transcript);
    }
    final address = parseAddressedCommand(transcript, lexicon: lexicon, exactOnly: held);
    return held && !address.addressed
        ? AddressParse(addressed: true, command: transcript)
        : address;
  }
}
