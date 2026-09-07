import 'dart:async';

import 'global_hotkey_hook.dart';

/// No-op hook. Never emits on its own; tests / dev UI can call [simulate].
class FakeGlobalHotkeyHook implements GlobalHotkeyHook {
  final _controller = StreamController<bool>.broadcast();
  bool _running = false;

  @override
  Stream<bool> get pressed => _controller.stream;

  @override
  bool get isRunning => _running;

  @override
  Future<void> start({required int virtualKey}) async => _running = true;

  @override
  Future<void> stop() async => _running = false;

  /// Manually drive a press / release for dev + tests.
  void simulate({required bool down}) {
    if (_running && !_controller.isClosed) _controller.add(down);
  }

  Future<void> dispose() => _controller.close();
}
