import 'dart:async';

import 'global_hotkey_hook.dart';
import 'hold_key.dart';

/// No-op hook. Never emits on its own; tests / dev UI can call [simulate].
class FakeGlobalHotkeyHook implements GlobalHotkeyHook {
  final _controller = StreamController<bool>.broadcast(sync: true);

  /// The key being watched; null while stopped.
  HoldKey? key;

  @override
  Stream<bool> get pressed => _controller.stream;

  @override
  bool get isRunning => key != null;

  @override
  Future<void> start(HoldKey key) async => this.key = key;

  @override
  Future<void> stop() async => key = null;

  /// Manually drive a press / release for dev + tests.
  void simulate({required bool down}) {
    if (isRunning && !_controller.isClosed) _controller.add(down);
  }

  @override
  Future<void> dispose() => _controller.close();
}
