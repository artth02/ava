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
  static const _kContinuousListening = 'audio.input.continuousListening';
  static const _kAssistantLanguage = 'assistant.languageTag';
  static const _kUiLocale = 'ui.localeCode';
  static const _kTtsVoicePrefix = 'tts.voice.';
  static const _kConsoleVerbose = 'console.verbose';

  // ---- microphone ----------------------------------------------------------

  /// Selected microphone device id, or null (OS default).
  String? get selectedMicId => _prefs.getString(_kMicDeviceId);

  Future<void> setSelectedMicId(String? id) => _write(_kMicDeviceId, id);

  /// Whether the continuous voice-trigger loop should run.
  bool get continuousListening => _prefs.getBool(_kContinuousListening) ?? false;

  Future<void> setContinuousListening(bool on) =>
      _prefs.setBool(_kContinuousListening, on);

  // ---- languages (UI and assistant are independent) -----------------------

  /// UI display locale code (`en`, `pt`), or null to follow the OS.
  String? get uiLocaleCode => _prefs.getString(_kUiLocale);

  Future<void> setUiLocaleCode(String? code) => _write(_kUiLocale, code);

  /// Language A.V.A listens/speaks in, as a BCP-47 tag. Null = not yet chosen.
  String? get assistantLanguageTag => _prefs.getString(_kAssistantLanguage);

  Future<void> setAssistantLanguageTag(String? tag) =>
      _write(_kAssistantLanguage, tag);

  // ---- TTS voice (remembered per assistant language) ----------------------

  String? ttsVoiceId(String languageTag) =>
      _prefs.getString('$_kTtsVoicePrefix$languageTag');

  Future<void> setTtsVoiceId(String languageTag, String? voiceId) =>
      _write('$_kTtsVoicePrefix$languageTag', voiceId);

  // ---- console ------------------------------------------------------------

  /// Show every log line (true) or only the command-pipeline lifecycle (false).
  bool get consoleVerbose => _prefs.getBool(_kConsoleVerbose) ?? true;

  Future<void> setConsoleVerbose(bool on) =>
      _prefs.setBool(_kConsoleVerbose, on);

  Future<void> _write(String key, String? value) async {
    if (value == null) {
      await _prefs.remove(key);
    } else {
      await _prefs.setString(key, value);
    }
  }
}
