/// Why A.V.A can or can't answer questions right now, as one value the chat
/// can explain and offer a fix for (`docs/corpus-auto-update-plan.md`, 6.10).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../game/data/db/universe_db_locator.dart' show CorpusState;
import '../../game/data/lore/corpus_update.dart';
import 'lore_providers.dart';

sealed class GameDataAvailability {
  const GameDataAvailability();
}

/// Questions can be answered.
class GameDataReady extends GameDataAvailability {
  const GameDataReady();
}

/// The pilot switched lore off.
class LoreOff extends GameDataAvailability {
  const LoreOff();
}

/// No game data this app can open (none, or one built for another version).
/// [problem]: why the last attempt to get it failed; null before any.
class GameDataMissing extends GameDataAvailability {
  const GameDataMissing({this.problem});
  final String? problem;
}

/// Looking for a published build, or opening the one just downloaded.
class GameDataChecking extends GameDataAvailability {
  const GameDataChecking();
}

class GameDataDownloading extends GameDataAvailability {
  const GameDataDownloading(this.received, this.total);
  final int received;
  final int total;
}

/// The published data is in a format only a newer A.V.A reads.
class GameDataNeedsNewerApp extends GameDataAvailability {
  const GameDataNeedsNewerApp();
}

final gameDataAvailabilityProvider = Provider<GameDataAvailability>((ref) {
  if (!ref.watch(loreEnabledProvider)) return const LoreOff();
  final corpus = ref.watch(corpusStateProvider);
  // Reloading after a swap still carries the old value: not an answer yet.
  if (corpus.isLoading) return const GameDataChecking();
  if (corpus.value == CorpusState.ready) return const GameDataReady();
  return switch (ref.watch(corpusUpdateProvider)) {
    CorpusUpdateIdle() || CorpusUpdateInstalled() => const GameDataMissing(),
    CorpusUpdateChecking() => const GameDataChecking(),
    CorpusUpdateDownloading(:final received, :final total) => GameDataDownloading(received, total),
    CorpusUpdateFailed() => const GameDataMissing(problem: 'the download didn\'t finish'),
    CorpusUpdateChecked(:final result) => switch (result) {
        CorpusUpdateAvailable() => const GameDataMissing(),
        CorpusNeedsNewerApp() => const GameDataNeedsNewerApp(),
        CorpusCheckFailed(:final reason) => GameDataMissing(problem: reason),
        // Nothing usable is installed, so "up to date" means the published
        // build is in an older format than this app reads.
        CorpusUpToDate() =>
          const GameDataMissing(problem: 'none is published for this version of A.V.A yet'),
      },
  };
});
