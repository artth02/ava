import 'package:shared_preferences/shared_preferences.dart';

/// Thin typed wrapper over [SharedPreferences] for persisted user settings.
///
/// Only what the app actually persists today. Add typed accessors here as
/// features need them — do not scatter raw string keys through the codebase.
class SettingsStore {
  SettingsStore(this._prefs);

  final SharedPreferences _prefs;

  static Future<SettingsStore> open() async =>
      SettingsStore(await SharedPreferences.getInstance());

  static const _kMicDeviceId = 'audio.input.deviceId';

  /// Selected microphone device id, or null when the user has not chosen one
  /// (the OS default input is used).
  String? get selectedMicId => _prefs.getString(_kMicDeviceId);

  Future<void> setSelectedMicId(String? id) async {
    if (id == null) {
      await _prefs.remove(_kMicDeviceId);
    } else {
      await _prefs.setString(_kMicDeviceId, id);
    }
  }
}
