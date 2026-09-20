/// Reports whether the game's process exists at all — independent of focus
/// ([FocusGuard]) and of whether we may open a handle to it (anti-cheat can
/// deny that), so it only reads the OS process list.
abstract interface class GameProcessDetector {
  String get backend;

  /// Whether a process whose image name equals [executableName]
  /// (case-insensitive, e.g. `StarCitizen.exe`) is currently running.
  Future<bool> isRunning(String executableName);
}
