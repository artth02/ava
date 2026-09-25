/// Wires the lore RAG domain/data layers (`lib/game/domain/lore/`,
/// `lib/game/data/lore/`) into the app. See `docs/lore-rag-plan.md` §8.
library;

import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/llm/chat_completion_client.dart';
import '../../core/llm/llama_paths.dart';
import '../../core/llm/llama_server_manager.dart';
import '../../core/logging/console_log.dart';
import '../../core/setup/dependency.dart';
import '../../core/setup/dependency_probe.dart';
import '../../game/data/db/database.dart';
import '../../game/data/db/universe_db_locator.dart';
import '../../game/data/lore/drift_lore_repository.dart';
import '../../game/data/lore/llm_lore_polisher.dart';
import '../../game/data/lore/template_lore_synthesizer.dart';
import '../../game/domain/lore/lore_entities.dart';
import '../../game/domain/lore/lore_reply.dart';
import '../../game/domain/lore/lore_session.dart';
import '../../game/domain/usecases/ask_lore.dart';
import 'app_providers.dart';

/// Ask-A.V.A-about-the-universe toggle (persisted). Defaults on — no
/// injection, no network at runtime, just local retrieval once a corpus is
/// placed.
final loreEnabledProvider =
    NotifierProvider<LoreEnabled, bool>(LoreEnabled.new);

class LoreEnabled extends Notifier<bool> {
  @override
  bool build() => ref.watch(settingsStoreProvider).loreEnabled;

  Future<void> set(bool on) async {
    await ref.read(settingsStoreProvider).setLoreEnabled(on);
    state = on;
  }
}

/// Places the bundled seed if it's needed ([placeCorpus]) and reports
/// whether the corpus at `<app-support>/universe/universe.sqlite` can be
/// opened by this app — `outdated` for one built for another schema.
final corpusStateProvider = FutureProvider<CorpusState>((ref) async {
  final dir = (await getApplicationSupportDirectory()).path;
  return placeCorpus(dir, appSchemaVersion: UniverseDatabase.kSchemaVersion);
});

/// The placed corpus, or null when none is [CorpusState.ready] — missing
/// or outdated is not an error, lore just reports it
/// ([corpusStateProvider]).
final universeDbProvider = FutureProvider<UniverseDatabase?>((ref) async {
  if (await ref.watch(corpusStateProvider.future) != CorpusState.ready) return null;
  final dir = (await getApplicationSupportDirectory()).path;
  final db = UniverseDatabase(NativeDatabase(File(universeDbPath(dir))));
  ref.onDispose(db.close);
  return db;
});

/// Null whenever lore is off or the corpus isn't installed — every consumer
/// below degrades to "lore unavailable" rather than throwing. Warms up (entity
/// index + embedding matrix) before it's handed out, so the first question
/// asked never pays that cost.
final loreRepositoryProvider = FutureProvider<LoreRepository?>((ref) async {
  if (!ref.watch(loreEnabledProvider)) return null;
  final db = await ref.watch(universeDbProvider.future);
  if (db == null) return null;
  final embedder = await ref.watch(textEmbedderProvider.future);
  final repo = DriftLoreRepository(db, embedder: embedder);
  await repo.warmUp();
  return repo;
});

/// One dialogue state machine for the app's lifetime — a plain mutable
/// object, not Riverpod state (see [loreSessionStateProvider]).
final loreSessionProvider = Provider<LoreSession>((ref) => LoreSession());

/// Reactive mirror of `loreSessionProvider.state` — [LoreSession] mutates
/// itself imperatively and doesn't notify Riverpod on its own, so anything
/// that just ran a turn must call [syncLoreUi] to push the new state here.
final loreSessionStateProvider =
    NotifierProvider<LoreSessionStateNotifier, LoreSessionState>(
        LoreSessionStateNotifier.new);

class LoreSessionStateNotifier extends Notifier<LoreSessionState> {
  @override
  LoreSessionState build() => const Idle();

  void sync(LoreSessionState s) => state = s;
}

/// Lore-answer reply language (persisted, BCP-47). Command confirmations and
/// STT stay English regardless — see [ConfirmationSpeaker] and
/// `kSpeechLanguageTag` — this is the lore-answer seam only
/// (`docs/lore-rag-plan.md` §7); TTS doesn't speak lore replies yet.
final replyLanguageProvider =
    NotifierProvider<ReplyLanguagePref, String>(ReplyLanguagePref.new);

class ReplyLanguagePref extends Notifier<String> {
  @override
  String build() => ref.watch(settingsStoreProvider).replyLanguage;

  Future<void> set(String tag) async {
    await ref.read(settingsStoreProvider).setReplyLanguage(tag);
    state = tag;
  }
}

/// Which `LoreModel` tier `LlmLorePolisher` runs on (persisted). `fast` by
/// default so lore works without a 1 GB+ download up front.
final loreModelProvider =
    NotifierProvider<LoreModelPref, LoreModel>(LoreModelPref.new);

class LoreModelPref extends Notifier<LoreModel> {
  @override
  LoreModel build() => LoreModel.fromId(ref.watch(settingsStoreProvider).loreModel);

  Future<void> set(LoreModel model) async {
    await ref.read(settingsStoreProvider).setLoreModel(model.id);
    state = model;
  }
}

/// Whether `llama-server` and the selected [loreModelProvider] tier are both
/// on disk — the gate between template-only and LLM-capable.
final llmFilesInstalledProvider = FutureProvider<bool>((ref) async {
  final model = ref.watch(loreModelProvider);
  final dep = model == LoreModel.fast
      ? DependencyId.loreModelFast
      : DependencyId.loreModelQuality;
  final probe = DiskDependencyProbe();
  final binaryOk = await probe.isInstalled(DependencyId.llamaBinary);
  final modelOk = await probe.isInstalled(dep);
  return binaryOk && modelOk;
});

/// One `LlamaServerManager` for the app's lifetime per model tier — watching
/// (not reading) [loreModelProvider] means switching tiers disposes the old
/// manager and builds a fresh one pointed at the new file, restarting the
/// server the next time it's actually needed. Nothing spawns here: building
/// this provider only constructs the manager, `ensureRunning()` is what
/// launches the process, called lazily by [loreSynthesizerProvider].
final llamaServerManagerProvider = Provider<LlamaServerManager>((ref) {
  final model = ref.watch(loreModelProvider);
  final manager = LlamaServerManager(
    modelFileName: model.fileName,
    contextSize: model.contextSize,
    log: ref.watch(consoleLogProvider),
    processJob: ref.watch(processJobProvider),
  );
  ref.onDispose(() => unawaited(manager.dispose()));
  return manager;
});

enum LlmStatus { notInstalled, idle, starting, ready, failed }

/// A snapshot, not a live stream — [LlamaServerManager] mutates its own
/// `status` without notifying Riverpod (same limitation as [LoreSession]), so
/// this reflects the truth as of whenever it was last read/rebuilt, not the
/// instant the server actually finishes loading. Good enough for a status
/// line; a live version is UI polish, not core to lore answering.
final llmStatusProvider = FutureProvider<LlmStatus>((ref) async {
  if (!ref.watch(loreEnabledProvider)) return LlmStatus.notInstalled;
  final installed = await ref.watch(llmFilesInstalledProvider.future);
  if (!installed) return LlmStatus.notInstalled;
  final manager = ref.watch(llamaServerManagerProvider);
  return switch (manager.status) {
    // Installed, just never asked a question yet — the lazy-start design
    // (see _LazyLlmSynthesizer below). Distinct from notInstalled above.
    LlamaServerStatus.stopped => LlmStatus.idle,
    LlamaServerStatus.starting => LlmStatus.starting,
    LlamaServerStatus.ready => LlmStatus.ready,
    LlamaServerStatus.unavailable => LlmStatus.failed,
  };
});

/// Polishes through the LLM once its server is ready; otherwise answers from
/// [template] immediately (never blocks a question on a cold start) and, if
/// nothing is already starting, kicks off [LlamaServerManager.ensureRunning]
/// in the background so the *next* question can be polished.
class _LazyLlmSynthesizer implements LoreAnswerSynthesizer {
  _LazyLlmSynthesizer({
    required this.manager,
    required this.template,
    required this.llmFactory,
    this.log,
  });

  final LlamaServerManager manager;
  final LoreAnswerSynthesizer template;
  final LoreAnswerSynthesizer Function() llmFactory;
  final ConsoleLog? log;
  LoreAnswerSynthesizer? _llm;

  @override
  Future<LoreReply> synthesize(
    LoreDecision decision, {
    required String languageTag,
    int? turnSeed,
    List<LoreTurn> history = const [],
  }) {
    if (!manager.isReady) {
      if (manager.status != LlamaServerStatus.starting) {
        log?.info('Lore LLM warming up — answering unpolished for now');
        unawaited(manager.ensureRunning());
      }
      return template.synthesize(decision,
          languageTag: languageTag, turnSeed: turnSeed, history: history);
    }
    return (_llm ??= llmFactory())
        .synthesize(decision, languageTag: languageTag, turnSeed: turnSeed, history: history);
  }
}

/// Stage 5 (build the response) always runs as the template; with the LLM
/// tier installed, stage 6 (humanize) rewords its draft once the server is
/// warm (`LlmLorePolisher`). Lore off or no LLM files: template only.
final loreSynthesizerProvider = FutureProvider<LoreAnswerSynthesizer>((ref) async {
  final template = TemplateLoreSynthesizer();
  if (!ref.watch(loreEnabledProvider)) return template;
  final installed = await ref.watch(llmFilesInstalledProvider.future);
  if (!installed) return template;

  final manager = ref.watch(llamaServerManagerProvider);
  final log = ref.watch(consoleLogProvider);
  return _LazyLlmSynthesizer(
    manager: manager,
    template: template,
    log: log,
    llmFactory: () => LlmLorePolisher(
      llm: ChatCompletionClient(endpoint: manager.chatCompletionsUri),
      builder: TemplateLoreSynthesizer(withOpeners: false),
      log: log,
    ),
  );
});

/// Null whenever [loreRepositoryProvider] is null — nothing to ask.
final askLoreProvider = FutureProvider<AskLore?>((ref) async {
  final repo = await ref.watch(loreRepositoryProvider.future);
  if (repo == null) return null;
  return AskLore(
    repository: repo,
    session: ref.watch(loreSessionProvider),
    synthesizer: await ref.watch(loreSynthesizerProvider.future),
  );
});

final corpusMetaProvider = FutureProvider<Map<String, String>?>((ref) async {
  final repo = await ref.watch(loreRepositoryProvider.future);
  return repo?.corpusMeta();
});

/// Call after every [AskLore.ask] / [AskLore.continueSession] — pushes the
/// session's new state so the pending-clarification chip reacts. Both the
/// voice pipeline and the main-page ask field go through this so either
/// input source updates the same UI state. `session.history` (the Q&A log)
/// is read straight from [LoreSession] where it's needed — nothing mirrors
/// it into a separate provider.
void syncLoreUi(Ref ref, LoreSession session) {
  ref.read(loreSessionStateProvider.notifier).sync(session.state);
}
