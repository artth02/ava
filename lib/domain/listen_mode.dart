/// How A.V.A hears the pilot while listening is on.
enum ListenMode {
  /// Only while the talk key is held; no call word needed.
  pushToTalk,

  /// Hands free: a command opens on a call word.
  alwaysOn;

  /// The mode saved as [name]; [alwaysOn] when none was ever chosen.
  static ListenMode fromName(String? name) =>
      name == null ? alwaysOn : values.byName(name);
}
