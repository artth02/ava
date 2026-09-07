/// Guards Layer 4: injection is only allowed while the target game window is
/// in the foreground, so keystrokes never leak into the desktop or other apps.
abstract interface class FocusGuard {
  /// True when the foreground window's owning process image name matches
  /// [executableName] (case-insensitive, e.g. `StarCitizen.exe`).
  Future<bool> isForeground(String executableName);

  String get backend;
}
