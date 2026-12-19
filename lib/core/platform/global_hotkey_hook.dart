import 'hold_key.dart';

/// ADR-03 Push-to-Talk contract: a system-wide key or mouse button that gates
/// the mic, seen whichever window is in front. It only watches: the key still
/// reaches the game.
abstract interface class GlobalHotkeyHook {
  /// Emits `true` when the watched key goes down, `false` when it comes up.
  Stream<bool> get pressed;

  /// Begins watching [key], replacing any key watched before. A key already
  /// down counts only from its next press.
  Future<void> start(HoldKey key);

  /// Stops watching. A key still down is reported as released.
  Future<void> stop();

  bool get isRunning;

  Future<void> dispose();
}
