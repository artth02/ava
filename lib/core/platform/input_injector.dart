/// Layer 4/5 contract: push hardware key events into the OS input stream.
abstract interface class InputInjector {
  /// Presses [scancodes] (Set-1 make codes, possibly carrying `kExtendedBit`)
  /// down in listed order, holds for [latch], then releases in reverse order.
  ///
  /// Used for both single keys and modifier chords (`lalt` + `n`). Runs to
  /// completion before returning so the serial queue stays strictly ordered.
  Future<void> tapChord(
    List<int> scancodes, {
    Duration latch = const Duration(milliseconds: 100),
  });

  /// Human-readable backend name for the console log.
  String get backend;
}
