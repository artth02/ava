import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import 'data/settings/settings_store.dart';
import 'presentation/app.dart';
import 'presentation/providers/app_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final settings = await SettingsStore.open();
  final container = ProviderContainer(
    overrides: [settingsStoreProvider.overrideWithValue(settings)],
  );

  final isDesktop = Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  if (isDesktop) {
    await windowManager.ensureInitialized();
    await windowManager.setTitle('A.V.A');
    await windowManager.setMinimumSize(const Size(940, 600));
    // ADR-01: own shutdown so the Ollama daemon is always killed.
    await windowManager.setPreventClose(true);
    windowManager.addListener(_ShutdownGuard(container));
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const AvaApp(),
    ),
  );
}

/// Disposes the provider graph (killing the Ollama daemon via
/// [ollamaManagerProvider]'s onDispose) before the window is destroyed.
class _ShutdownGuard extends WindowListener {
  _ShutdownGuard(this._container);

  final ProviderContainer _container;
  bool _closing = false;

  @override
  Future<void> onWindowClose() async {
    if (_closing) return;
    _closing = true;
    try {
      await _container.read(ollamaManagerProvider).dispose();
    } finally {
      _container.dispose();
      await windowManager.setPreventClose(false);
      await windowManager.destroy();
    }
  }
}
