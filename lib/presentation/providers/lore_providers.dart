/// Wires the lore RAG domain/data layers (`lib/game/domain/lore/`,
/// `lib/game/data/lore/`) into the app. See `docs/lore-rag-plan.md` §8.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/llm/chat_completion_client.dart';
import '../../core/llm/llama_paths.dart';
import '../../core/llm/llama_server_manager.dart';
import '../../core/setup/dependency.dart';
import '../../core/setup/dependency_probe.dart';
import '../../domain/reply_language.dart';
import '../../game/data/db/database.dart';
import '../../game/data/db/universe_db_locator.dart';
import '../../game/data/db/universe_open.dart';
import '../../game/data/lore/corpus_update.dart';
import '../../game/data/lore/drift_lore_repository.dart';
import '../../game/data/lore/lazy_llm_synthesizer.dart';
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

/// The game database files this app can open ([locateUniverse]): the two
/// halves when installed, else the single file, the bundled seed placed
/// first if it's needed.
Future<({CorpusState state, UniverseFiles? files})> _locate() async => locateUniverse(
      (await getApplicationSupportDirectory()).path,
      gameSchema: UniverseDatabase.kGameSchemaVersion,
      onlineSchema: UniverseDatabase.kOnlineSchemaVersion,
      singleSchema: UniverseDatabase.kSchemaVersion,
    );

/// Whether there is game data this app can open: `outdated` for data built
/// for another schema.
final corpusStateProvider = FutureProvider<CorpusState>((ref) async => (await _locate()).state);

/// The open corpus, or null when none is [CorpusState.ready] — missing
/// or outdated is not an error, lore just reports it
/// ([corpusStateProvider]).
final universeDbProvider = FutureProvider<UniverseDatabase?>((ref) async {
  if (await ref.watch(corpusStateProvider.future) != CorpusState.ready) return null;
  final files = (await _locate()).files;
  if (files == null) return null;
  final db = await openUniverse(files);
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

/// Lore-answer reply language (BCP-47): English only for now (decided
/// 2026-09-26), so no answer ever needs the LLM. The Voice settings picker
/// is gone and a previously saved choice (`SettingsStore.replyLanguage`) is
/// not read. The engine still translates ([LazyLlmSynthesizer]), so bringing
/// languages back is this provider plus the picker.
final replyLanguageProvider = Provider<String>((ref) => kDefaultReplyLanguageTag);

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

/// Stage 5 (build the response) always runs as the template. With the LLM
/// tier installed, an English reply is still that draft and never starts
/// the server; any other reply language is the draft translated by the LLM
/// once its server is warm ([LazyLlmSynthesizer]). Lore off or no LLM
/// files: template only.
final loreSynthesizerProvider = FutureProvider<LoreAnswerSynthesizer>((ref) async {
  final template = TemplateLoreSynthesizer();
  if (!ref.watch(loreEnabledProvider)) return template;
  final installed = await ref.watch(llmFilesInstalledProvider.future);
  if (!installed) return template;

  final manager = ref.watch(llamaServerManagerProvider);
  final log = ref.watch(consoleLogProvider);
  return LazyLlmSynthesizer(
    manager: manager,
    draft: TemplateLoreSynthesizer(withOpeners: false),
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

/// What the installed game data says about itself; read from the database, so
/// it shows with lore switched off too.
final corpusMetaProvider = FutureProvider<Map<String, String>?>((ref) async {
  final db = await ref.watch(universeDbProvider.future);
  return db?.corpusMeta();
});

/// Fetches newer game data from the site, only when asked
/// ([CorpusUpdateController]); never checks on its own.
final corpusUpdaterProvider = FutureProvider<CorpusUpdater>((ref) async {
  final dir = (await getApplicationSupportDirectory()).path;
  final updater = CorpusUpdater(
    universeDir: p.dirname(universeDbPath(dir)),
    appSchemaVersion: UniverseDatabase.kSchemaVersion,
  );
  ref.onDispose(updater.close);
  return updater;
});

/// Where "Check for updates" stands.
sealed class CorpusUpdateStatus {
  const CorpusUpdateStatus();
}

class CorpusUpdateIdle extends CorpusUpdateStatus {
  const CorpusUpdateIdle();
}

class CorpusUpdateChecking extends CorpusUpdateStatus {
  const CorpusUpdateChecking();
}

/// The check's answer ([CorpusUpdateCheck]).
class CorpusUpdateChecked extends CorpusUpdateStatus {
  const CorpusUpdateChecked(this.result);
  final CorpusUpdateCheck result;
}

class CorpusUpdateDownloading extends CorpusUpdateStatus {
  const CorpusUpdateDownloading(this.received, this.total, this.gameVersion);
  final int received;
  final int total;
  final String gameVersion;
}

/// Swapped in: [restored] when it was "Restore previous".
class CorpusUpdateInstalled extends CorpusUpdateStatus {
  const CorpusUpdateInstalled({this.version, this.restored = false});
  final String? version;
  final bool restored;
}

class CorpusUpdateFailed extends CorpusUpdateStatus {
  const CorpusUpdateFailed(this.reason);
  final String reason;
}

final corpusUpdateProvider =
    NotifierProvider<CorpusUpdateController, CorpusUpdateStatus>(CorpusUpdateController.new);

/// "Check for updates" in the Lore card: check, then on the pilot's word
/// download, verify and swap in the new database (the old one kept for
/// "Restore previous"). The open database is closed before its file moves
/// (Windows won't move an open file) and every lore provider reloads after.
class CorpusUpdateController extends Notifier<CorpusUpdateStatus> {
  @override
  CorpusUpdateStatus build() => const CorpusUpdateIdle();

  bool get _busy => state is CorpusUpdateChecking || state is CorpusUpdateDownloading;

  /// Check and install in one go: what the chat's button does when there is
  /// no game data to answer from.
  Future<void> getGameData() async {
    if (_busy) return;
    await check();
    await install();
  }

  Future<void> check() async {
    if (_busy) return;
    state = const CorpusUpdateChecking();
    final updater = await ref.read(corpusUpdaterProvider.future);
    final db = await ref.read(universeDbProvider.future);
    state = CorpusUpdateChecked(await updater.check(installed: await db?.corpusMeta()));
  }

  /// Installs what the last check found; does nothing otherwise.
  Future<void> install() async {
    final s = state;
    if (s is! CorpusUpdateChecked || s.result is! CorpusUpdateAvailable) return;
    final latest = (s.result as CorpusUpdateAvailable).latest;
    final updater = await ref.read(corpusUpdaterProvider.future);
    try {
      state = CorpusUpdateDownloading(0, latest.bytes, latest.gameVersion);
      var shown = 0;
      final file = await updater.download(latest, onProgress: (got, total) {
        // A redraw per percent, not per chunk.
        if (got - shown >= total ~/ 100 || got == total) {
          shown = got;
          state = CorpusUpdateDownloading(got, total, latest.gameVersion);
        }
      });
      await _closeDatabase();
      updater.swapIn(file);
      ref.invalidate(corpusStateProvider);
      state = CorpusUpdateInstalled(version: latest.gameVersion);
    } on Exception catch (e) {
      state = CorpusUpdateFailed('$e');
    } on StateError catch (e) {
      state = CorpusUpdateFailed(e.message);
    }
  }

  Future<void> restorePrevious() async {
    final updater = await ref.read(corpusUpdaterProvider.future);
    if (!updater.canRestore) return;
    await _closeDatabase();
    updater.restorePrevious();
    ref.invalidate(corpusStateProvider);
    state = const CorpusUpdateInstalled(restored: true);
  }

  Future<void> _closeDatabase() async => (await ref.read(universeDbProvider.future))?.close();
}

/// Call after every [AskLore.ask] / [AskLore.continueSession] — pushes the
/// session's new state so the pending-clarification chip reacts. Both the
/// voice pipeline and the main-page ask field go through this so either
/// input source updates the same UI state. `session.history` (the Q&A log)
/// is read straight from [LoreSession] where it's needed — nothing mirrors
/// it into a separate provider.
void syncLoreUi(Ref ref, LoreSession session) {
  ref.read(loreSessionStateProvider.notifier).sync(session.state);
}
