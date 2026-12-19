/// Keeps the game data up to date while A.V.A runs: when to look, when to
/// switch, and where it stands, for the chat and the game data box
/// (`docs/corpus-auto-update-plan.md` §6.7, §6.10).
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../game/data/db/installed_data.dart';
import '../../game/data/db/universe_db_locator.dart' show CorpusState;
import '../../game/data/lore/sync/corpus_fetcher.dart';
import '../../game/data/lore/sync/corpus_index.dart';
import '../../game/data/lore/sync/sync_plan.dart';
import 'app_providers.dart';
import 'chat_providers.dart';
import 'lore_providers.dart';

/// The first look after a start with data to answer from: the app is busy
/// loading models until then.
const Duration kFirstCheck = Duration(seconds: 20);

/// Between looks while all goes well.
const Duration kCheckEvery = Duration(hours: 6);

/// After [failures] in a row: soon at first, then less and less often.
Duration nextCheck({required int failures}) => switch (failures) {
      0 => kCheckEvery,
      1 => const Duration(minutes: 1),
      2 => const Duration(minutes: 5),
      3 => const Duration(minutes: 30),
      4 => const Duration(hours: 2),
      _ => kCheckEvery,
    };

/// New data that came by itself waits for this long without a question.
const Duration kQuietFor = Duration(seconds: 45);

/// "Keep game data up to date" (persisted, default on). Off, the site is only
/// asked when the pilot presses a button.
final corpusAutoUpdateProvider = NotifierProvider<CorpusAutoUpdate, bool>(CorpusAutoUpdate.new);

class CorpusAutoUpdate extends Notifier<bool> {
  @override
  bool build() => ref.watch(settingsStoreProvider).corpusAutoUpdate;

  Future<void> set(bool on) async {
    await ref.read(settingsStoreProvider).setCorpusAutoUpdate(on);
    state = on;
    ref.read(corpusUpdateProvider.notifier).autoUpdateSet(on);
  }
}

/// Changes when a check or a switch starts or ends, not with every percent.
final _busy = corpusUpdateProvider.select((s) => s.busy);

/// When the site last answered; null before the first check.
final corpusLastCheckedProvider = FutureProvider<DateTime?>((ref) async {
  ref.watch(_busy);
  return (await ref.watch(corpusSyncProvider.future)).lastChecked;
});

/// The game version "Restore previous version" would bring back; null when
/// there is none.
final corpusPreviousVersionProvider = FutureProvider<String?>((ref) async {
  ref.watch(_busy);
  final sync = await ref.watch(corpusSyncProvider.future);
  return sync.store.previousVersion(sync.channel);
});

/// Where an update stands.
sealed class CorpusUpdateStatus {
  const CorpusUpdateStatus();

  bool get busy => switch (this) {
        CorpusUpdateChecking() || CorpusUpdateDownloading() || CorpusUpdateSwitching() => true,
        _ => false,
      };
}

class CorpusUpdateIdle extends CorpusUpdateStatus {
  const CorpusUpdateIdle();
}

class CorpusUpdateChecking extends CorpusUpdateStatus {
  const CorpusUpdateChecking();
}

/// The check's answer.
class CorpusUpdateChecked extends CorpusUpdateStatus {
  const CorpusUpdateChecked(this.result);
  final CorpusUpdateCheck result;
}

/// [gameVersion]: null when only prices or articles are on their way.
class CorpusUpdateDownloading extends CorpusUpdateStatus {
  const CorpusUpdateDownloading(this.received, this.total, this.gameVersion);
  final int received;
  final int total;
  final String? gameVersion;
}

/// Downloaded: being checked, or waiting until nobody is asking anything.
class CorpusUpdateSwitching extends CorpusUpdateStatus {
  const CorpusUpdateSwitching();
}

/// In use now. [restored]: it was "Restore previous version".
class CorpusUpdateInstalled extends CorpusUpdateStatus {
  const CorpusUpdateInstalled({this.restored = false});
  final bool restored;
}

class CorpusUpdateFailed extends CorpusUpdateStatus {
  const CorpusUpdateFailed(this.reason);
  final String reason;
}

final corpusUpdateProvider =
    NotifierProvider<CorpusUpdateController, CorpusUpdateStatus>(CorpusUpdateController.new);

class CorpusUpdateController extends Notifier<CorpusUpdateStatus> {
  Timer? _timer;
  int _failures = 0;

  /// [start] ran: the app itself is running, not a test or a tool.
  bool _running = false;
  DateTime? _lastTry;

  @override
  CorpusUpdateStatus build() {
    ref.onDispose(() => _timer?.cancel());
    return const CorpusUpdateIdle();
  }

  /// From `main`: looks for new data from now on, at once when there is none.
  Future<void> start() async {
    if (_running) return;
    _running = true;
    final ready = await ref.read(corpusStateProvider.future) == CorpusState.ready;
    _schedule(ready ? kFirstCheck : Duration.zero);
  }

  void autoUpdateSet(bool on) => on ? _schedule(Duration.zero) : _timer?.cancel();

  void _schedule(Duration after) {
    _timer?.cancel();
    if (_running && ref.read(corpusAutoUpdateProvider)) _timer = Timer(after, () => unawaited(_tick()));
  }

  Future<void> _tick() async {
    if (state.busy) return _schedule(nextCheck(failures: 1));
    await check();
    if (state case CorpusUpdateChecked(result: CorpusUpdateAvailable())) await install(whenQuiet: true);
    // With data to answer from, a look that failed is nobody's problem: the
    // next one will do.
    if (_failed && await ref.read(corpusStateProvider.future) == CorpusState.ready) state = const CorpusUpdateIdle();
  }

  bool get _failed => switch (state) {
        CorpusUpdateFailed() || CorpusUpdateChecked(result: CorpusCheckFailed()) => true,
        _ => false,
      };

  /// A question is waiting for data: looks now, unless that was just tried or
  /// the pilot turned updates off.
  void wanted() {
    final last = _lastTry;
    if (state.busy || (last != null && DateTime.now().difference(last) < const Duration(minutes: 1))) return;
    _schedule(Duration.zero);
  }

  /// "Check now": with updates on, what it finds goes in too.
  Future<void> checkNow() async {
    await check();
    if (ref.read(corpusAutoUpdateProvider)) await install();
  }

  /// Check and install in one go: the chat's button when there is nothing to
  /// answer from.
  Future<void> getGameData() async {
    await check();
    await install();
  }

  Future<void> check() async {
    if (state.busy) return;
    state = const CorpusUpdateChecking();
    _lastTry = DateTime.now();
    try {
      final sync = await ref.read(corpusSyncProvider.future);
      _done(CorpusUpdateChecked(await sync.check()));
    } on Exception catch (e) {
      _broke(e);
    }
  }

  /// Gets what the last check found and switches to it; does nothing
  /// otherwise. [whenQuiet]: only once nobody has asked anything for a while.
  Future<void> install({bool whenQuiet = false}) async {
    final found = state;
    if (found is! CorpusUpdateChecked) return;
    final update = found.result;
    if (update is! CorpusUpdateAvailable) return;
    final version = update.game?.gameVersion;
    state = CorpusUpdateDownloading(0, update.bytes, version);
    try {
      final sync = await ref.read(corpusSyncProvider.future);
      var shown = 0;
      await sync.download(update, onProgress: (got, total) {
        // A redraw per percent, not per chunk.
        if (got - shown >= total ~/ 100 || got == total) {
          shown = got;
          state = CorpusUpdateDownloading(got, total, version);
        }
      });
      state = const CorpusUpdateSwitching();
      final log = ref.read(consoleLogProvider);
      final good = await sync.verify(update, log: (line) => log.error('Game data: $line'));
      if (good.isEmpty) {
        _done(const CorpusUpdateFailed('the new data doesn\'t open, so it isn\'t used'));
        return;
      }
      final before = (await ref.read(corpusMetaProvider.future))?['gameVersion'];
      // With nothing to answer from, there is no answer to disturb: a question
      // may be waiting for this.
      await _quiet(whenQuiet && before != null ? kQuietFor : Duration.zero);
      sync.store.use(good);
      await _reopen();
      log.info('Game data: now using ${[for (final f in good) '${f.kind.name} from ${f.builtAt}'].join(', ')}');
      _announce(good, before);
      _done(const CorpusUpdateInstalled());
    } on CorpusFetchFailed catch (e) {
      _done(CorpusUpdateFailed(e.reason));
    } on Exception catch (e) {
      _broke(e);
    }
  }

  /// Goes back to the game data before this one.
  Future<void> restorePrevious() async {
    if (state.busy) return;
    final sync = await ref.read(corpusSyncProvider.future);
    if (sync.store.previousVersion(sync.channel) == null) return;
    state = const CorpusUpdateSwitching();
    try {
      await _quiet(Duration.zero);
      sync.store.restorePrevious(sync.channel);
      await _reopen();
      _done(const CorpusUpdateInstalled(restored: true));
    } on Exception catch (e) {
      _broke(e);
    }
  }

  /// Something nobody planned for, like a full disk: logged in full, said in
  /// plain words, tried again later.
  void _broke(Exception e) {
    ref.read(consoleLogProvider).error('Game data update: $e');
    _done(const CorpusUpdateFailed('it couldn\'t be saved on this computer'));
  }

  /// [next] ends a try; when to look again follows from how it went.
  void _done(CorpusUpdateStatus next) {
    state = next;
    if (next case CorpusUpdateChecked(result: CorpusUpdateAvailable())) return;
    _failures = _failed ? _failures + 1 : 0;
    _schedule(nextCheck(failures: _failures));
  }

  /// Waits until no question is being answered and the last one is [idle] ago.
  Future<void> _quiet(Duration idle) async {
    final activity = ref.read(questionActivityProvider);
    while (!activity.isQuiet(DateTime.now(), idle: idle)) {
      await Future<void>.delayed(idle == Duration.zero ? const Duration(milliseconds: 100) : const Duration(seconds: 2));
    }
  }

  /// Every provider over the game data starts again on the files now in use.
  Future<void> _reopen() async {
    ref.read(retiredDatabasesProvider).keepOpen = true;
    try {
      ref.invalidate(openedUniverseProvider);
      await ref.read(openedUniverseProvider.future);
    } finally {
      ref.read(retiredDatabasesProvider).keepOpen = false;
    }
    (await ref.read(corpusSyncProvider.future)).store.cleanUp();
    // So the next question doesn't pay for loading the names.
    if (ref.read(loreEnabledProvider)) await ref.read(loreRepositoryProvider.future);
    ref.read(commandRunnerProvider.notifier).gameDataArrived();
  }

  /// A new game version is worth a line in the chat; the day's prices aren't.
  void _announce(List<PublishedFile> files, String? before) {
    final game = files.where((f) => f.kind == DataFile.game).firstOrNull;
    if (game == null || before == null || before == game.gameVersion) return;
    ref.read(chatLogProvider.notifier).add(GameDataUpdatedNote(
          gameVersion: game.gameVersion,
          ships: game.added['vehicle'] ?? 0,
          items: game.added['item'] ?? 0,
          blueprints: game.added['blueprint'] ?? 0,
        ));
  }
}
