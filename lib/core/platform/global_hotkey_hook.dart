/// ADR-03 Push-to-Talk contract: a system-wide key/button that gates the mic.
///
/// The Windows implementation (`WH_KEYBOARD_LL`) lands in a later increment;
/// this build ships the interface plus [FakeGlobalHotkeyHook] so the PTT
/// wiring in the UI has something to bind to.
abstract interface class GlobalHotkeyHook {
  /// Emits `true` on key-down of the bound hotkey, `false` on key-up.
  Stream<bool> get pressed;

  /// Begins listening. [virtualKey] is the Win32 VK code to watch.
  Future<void> start({required int virtualKey});

  Future<void> stop();

  bool get isRunning;
}
