import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import 'core/diagnostics/frame_stats.dart';
import 'data/settings/settings_store.dart';
import 'presentation/app.dart';
import 'presentation/providers/app_providers.dart';
import 'presentation/providers/corpus_update_providers.dart';
import 'presentation/providers/listening_providers.dart';
import 'presentation/providers/lore_providers.dart';
import 'presentation/providers/voice_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FrameStats.startIfEnabled();

  final settings = await SettingsStore.open();
  final container = ProviderContainer(
    overrides: [settingsStoreProvider.overrideWithValue(settings)],
  );

  final isDesktop = Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  if (isDesktop) {
    await windowManager.ensureInitialized();
    await windowManager.setTitle('');
    await windowManager.setMinimumSize(const Size(940, 600));
    // ADR-01: own shutdown so the child engines are always killed.
    await windowManager.setPreventClose(true);
    windowManager.addListener(_ShutdownGuard(container));

    // Window close / Cmd-Q go through _ShutdownGuard; a terminal kill does not,
    // so also reap the children on SIGINT/SIGTERM. Windows can't watch
    // SIGTERM (ProcessSignal.sigterm.watch() throws errno 50, "not
    // supported") — SIGINT is the only one it implements.
    final signals = Platform.isWindows
        ? [ProcessSignal.sigint]
        : [ProcessSignal.sigint, ProcessSignal.sigterm];
    for (final signal in signals) {
      signal.watch().listen((_) async {
        await _killEngines(container);
        exit(0);
      });
    }
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const AvaApp(),
    ),
  );
  unawaited(container.read(corpusUpdateProvider.notifier).start());
}

/// Kills the child processes A.V.A spawned (whisper-server, …).
/// Bounded by the caller — a lingering child beats a hung close.
Future<void> _killEngines(ProviderContainer container) async {
  try {
    await Future.wait<void>([
      container.read(whisperServerManagerProvider).dispose(),
      container.read(llamaServerManagerProvider).dispose(),
      container.read(qwenServerManagerProvider).dispose(),
    ]);
  } catch (_) {/* best effort */}
}

class _ShutdownGuard extends WindowListener {
  _ShutdownGuard(this._container);

  final ProviderContainer _container;
  bool _closing = false;

  @override
  Future<void> onWindowClose() async {
    if (_closing) return;
    _closing = true;

    // Paint the scrim before anything blocks, so the window doesn't just freeze.
    shuttingDown.value = true;
    await WidgetsBinding.instance.endOfFrame;

    // The only teardown that must happen is reaping the spawned engines; the
    // process dies via exit(0) so container.dispose() (and its synchronous
    // sherpa recognizer.free(), Drift close, …) is skipped deliberately.
    await _killEngines(_container)
        .timeout(const Duration(milliseconds: 500), onTimeout: () {});

    // exit(0), not windowManager.destroy() — same fast path the
    // SIGINT/SIGTERM handler above already uses; destroy()'s own
    // window/engine teardown was the actual source of a slow-feeling close.
    exit(0);
  }
}
