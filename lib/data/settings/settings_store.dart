import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/tts_voice.dart'
    show kTtsPitchMax, kTtsPitchMin, kTtsSpeedMax, kTtsSpeedMin;
import '../../domain/reply_language.dart'
    show kDefaultReplyLanguageTag, kReplyLanguages;

/// Thin typed wrapper over [SharedPreferences] for persisted user settings.
///
/// Only what the app actually persists today. Add typed accessors here as
/// features need them — do not scatter raw string keys through the codebase.
class SettingsStore {
  SettingsStore(this._prefs);

  final SharedPreferences _prefs;

  static Future<SettingsStore> open() async {
    final store = SettingsStore(await SharedPreferences.getInstance());
    await store.settleDefaults();
    return store;
  }

  /// Writes down the defaults that changed since the first release, once: a
  /// new install gets today's, one that already has settings keeps what it ran
  /// on. Written down either way, so a new install isn't taken for an old one
  /// the next time it opens.
  Future<void> settleDefaults() async {
    if (_prefs.getKeys().isEmpty) {
      await setSttModel(sttModel);
      await setContinuousListening(true);
      return;
    }
    await keepSpeechModelOfExistingInstall();
    // Listening was off until switched on (until 1.103.0): an update never
    // opens a microphone the pilot hadn't turned on.
    if (!_prefs.containsKey(_kContinuousListening)) await setContinuousListening(false);
  }

  /// The default speech model changed from whisper `base.en` to the
  /// Zipformer (1.87.0: measured on real voice, see CLAUDE.md "Voice
  /// latency"). An install that already has settings but never picked a
  /// model ran on the old default: that is written down as its choice, so an
  /// update never swaps its engine. Only a new install gets the new default.
  Future<void> keepSpeechModelOfExistingInstall() async {
    if (_prefs.containsKey(_kSttModel)) return;
    await _prefs.setString(_kSttModel, 'whisperStandard');
  }

  static const _kMicDeviceId = 'audio.input.deviceId';
  static const _kContinuousListening = 'audio.input.continuousListening';
  static const _kListenMode = 'audio.input.listenMode';
  static const _kTalkKey = 'audio.input.talkKey';
  static const _kTtsVoice = 'tts.voice.kokoro';
  static const _kTtsVolume = 'tts.volume';
  static const _kTtsSpeed = 'tts.speed';
  static const _kTtsPitch = 'tts.pitch';
  static const _kSpokenReplies = 'tts.spokenReplies';
  static const _kBargeIn = 'tts.bargeIn';
  static const _kConsoleVerbose = 'console.verbose';
  static const _kSidebarCollapsed = 'shell.sidebarCollapsed';
  static const _kKeybindOverridePath = 'keybind.overridePath';
  static const _kKeybindAutoDiscover = 'keybind.autoDiscover';
  static const _kSttModel = 'stt.model';
  static const _kSttHangoverMs = 'stt.silenceHangoverMs';
  static const _kEnabledCommands = 'commands.enabled';
  static const _kCustomKeybinds = 'keybind.customOverrides';
  static const _kIntentEngine = 'intent.engine';
  static const _kSetupCompleted = 'setup.completed';
  static const _kLoreEnabled = 'lore.enabled';
  static const _kLoreModel = 'lore.model';
  static const _kReplyLanguage = 'lore.replyLanguage';
  static const _kCorpusAutoUpdate = 'corpus.autoUpdate';
  static const _kLoreTurnLog = 'lore.turnLog';
  static const _kShowPictures = 'hangar.showPictures';
  static const _kPersonaEnabled = 'persona.enabled';
  static const _kPersonaId = 'persona.id';
  static const _kPersonaAddress = 'persona.address';
  static const _kTelemetryEnabled = 'telemetry.enabled';
  static const _kTelemetryPassphrase = 'telemetry.passphrase';
  static const _kSpokenWarnings = 'telemetry.spokenWarnings';
  static const _kSpokenWarningsOff = 'telemetry.spokenWarnings.off';

  // ---- persona -------------------------------------------------------------

  /// Off until the pilot turns it on: replies are the standard lines.
  bool get personaEnabled => _prefs.getBool(_kPersonaEnabled) ?? false;

  Future<void> setPersonaEnabled(bool on) => _prefs.setBool(_kPersonaEnabled, on);

  /// The chosen persona's id; null means the first one offered.
  String? get personaId => _prefs.getString(_kPersonaId);

  Future<void> setPersonaId(String id) => _prefs.setString(_kPersonaId, id);

  /// What the persona calls the pilot. Null: the persona's own default;
  /// empty: never addressed.
  String? get personaAddress => _prefs.getString(_kPersonaAddress);

  Future<void> setPersonaAddress(String? address) => _write(_kPersonaAddress, address);

  // ---- live game data ------------------------------------------------------

  /// Off until the pilot turns it on.
  bool get telemetryEnabled => _prefs.getBool(_kTelemetryEnabled) ?? false;

  Future<void> setTelemetryEnabled(bool on) => _prefs.setBool(_kTelemetryEnabled, on);

  /// Off until the pilot turns it on.
  bool get spokenWarnings => _prefs.getBool(_kSpokenWarnings) ?? false;

  Future<void> setSpokenWarnings(bool on) => _prefs.setBool(_kSpokenWarnings, on);

  /// The names of the warnings switched off; every other is said. A warning
  /// added later is on, as a stored list of what is on would leave it out.
  List<String> get spokenWarningsOff => _prefs.getStringList(_kSpokenWarningsOff) ?? const [];

  Future<void> setSpokenWarningsOff(List<String> names) => _prefs.setStringList(_kSpokenWarningsOff, names);

  /// The game's passphrase, already protected (`SecretProtector`): never the
  /// plain one.
  String? get telemetryPassphrase => _prefs.getString(_kTelemetryPassphrase);

  Future<void> setTelemetryPassphrase(String? protected) => _write(_kTelemetryPassphrase, protected);

  // ---- microphone ----------------------------------------------------------

  /// Selected microphone device id, or null (OS default).
  String? get selectedMicId => _prefs.getString(_kMicDeviceId);

  Future<void> setSelectedMicId(String? id) => _write(_kMicDeviceId, id);

  /// Whether A.V.A listens at all, in either mode ([listenMode]). On for a new
  /// install ([settleDefaults]).
  bool get continuousListening => _prefs.getBool(_kContinuousListening) ?? true;

  Future<void> setContinuousListening(bool on) =>
      _prefs.setBool(_kContinuousListening, on);

  /// How it listens (`ListenMode.name`), or null (never chosen).
  String? get listenMode => _prefs.getString(_kListenMode);

  Future<void> setListenMode(String mode) => _prefs.setString(_kListenMode, mode);

  /// The push-to-talk key (`HoldKey.stored`), or null (never chosen).
  String? get talkKey => _prefs.getString(_kTalkKey);

  Future<void> setTalkKey(String key) => _prefs.setString(_kTalkKey, key);

  // ---- TTS voice --------------------------------------------------------

  /// Reply volume, 0..1. Defaults to 0.8.
  double get ttsVolume => _prefs.getDouble(_kTtsVolume) ?? 0.8;

  Future<void> setTtsVolume(double v) =>
      _prefs.setDouble(_kTtsVolume, v.clamp(0.0, 1.0));

  /// Reply speech speed, a multiplier on the voice's natural pace
  /// ([kTtsSpeedMin]..[kTtsSpeedMax]). Defaults to 1. Only Kokoro uses it.
  double get ttsSpeed =>
      (_prefs.getDouble(_kTtsSpeed) ?? 1.0).clamp(kTtsSpeedMin, kTtsSpeedMax);

  Future<void> setTtsSpeed(double v) =>
      _prefs.setDouble(_kTtsSpeed, v.clamp(kTtsSpeedMin, kTtsSpeedMax));

  /// Reply pitch shift in semitones ([kTtsPitchMin]..[kTtsPitchMax]). Defaults to
  /// 0 (the voice as trained). Only Kokoro uses it.
  double get ttsPitch =>
      (_prefs.getDouble(_kTtsPitch) ?? 0.0).clamp(kTtsPitchMin, kTtsPitchMax);

  Future<void> setTtsPitch(double v) =>
      _prefs.setDouble(_kTtsPitch, v.clamp(kTtsPitchMin, kTtsPitchMax));

  /// Speak a confirmation after a command runs. When false, the command still
  /// executes — no synthesis, no playback, no mic mute. Default true.
  bool get spokenReplies => _prefs.getBool(_kSpokenReplies) ?? true;

  Future<void> setSpokenReplies(bool on) =>
      _prefs.setBool(_kSpokenReplies, on);

  /// Keep the mic open while A.V.A speaks so the pilot can talk over it
  /// (barge-in). Default false: capture closes during replies until the gate
  /// is measured on more set-ups. Only Windows honours it.
  bool get bargeIn => _prefs.getBool(_kBargeIn) ?? false;

  Future<void> setBargeIn(bool on) => _prefs.setBool(_kBargeIn, on);

  /// The chosen Kokoro voice id, or null (not chosen). Kept under the key it
  /// had when Kokoro was one of three voice sources, so the pilot's pick
  /// survives the update.
  String? get ttsVoiceId => _prefs.getString(_kTtsVoice);

  Future<void> setTtsVoiceId(String? voiceId) => _write(_kTtsVoice, voiceId);

  // ---- console ------------------------------------------------------------

  /// Show every log line (true) or only the command-pipeline lifecycle (false).
  bool get consoleVerbose => _prefs.getBool(_kConsoleVerbose) ?? true;

  Future<void> setConsoleVerbose(bool on) =>
      _prefs.setBool(_kConsoleVerbose, on);

  // ---- shell ----------------------------------------------------------

  /// Left sidebar collapsed to an icon rail. Default expanded.
  bool get sidebarCollapsed => _prefs.getBool(_kSidebarCollapsed) ?? false;

  Future<void> setSidebarCollapsed(bool on) =>
      _prefs.setBool(_kSidebarCollapsed, on);

  // ---- keybinds ----------------------------------------------------------

  /// Explicit path to the player's `actionmaps.xml`, or null (auto/none).
  String? get keybindOverridePath => _prefs.getString(_kKeybindOverridePath);

  Future<void> setKeybindOverridePath(String? path) =>
      _write(_kKeybindOverridePath, path);

  /// Whether to auto-scan the SC install for `actionmaps.xml` when no explicit
  /// path is set. Defaults to true.
  bool get keybindAutoDiscover =>
      _prefs.getBool(_kKeybindAutoDiscover) ?? true;

  Future<void> setKeybindAutoDiscover(bool on) =>
      _prefs.setBool(_kKeybindAutoDiscover, on);

  // ---- speech-to-text ---------------------------------------------------

  /// Speech model id (`SttModel.id`). Default: the Zipformer
  /// (`sherpaTransducer`) for a new install; see
  /// [keepSpeechModelOfExistingInstall] for one that predates it.
  String get sttModel => _prefs.getString(_kSttModel) ?? 'sherpaTransducer';

  Future<void> setSttModel(String id) => _prefs.setString(_kSttModel, id);

  /// Silence (ms) after speech before an utterance is cut. Default 380.
  int get sttSilenceHangoverMs =>
      _prefs.getInt(_kSttHangoverMs) ?? 380;

  Future<void> setSttSilenceHangoverMs(int ms) =>
      _prefs.setInt(_kSttHangoverMs, ms.clamp(200, 1200));

  /// Semantic action ids the user has enabled as voice commands. Empty by
  /// default — nothing is voice-runnable until switched on in the Commands tab.
  Set<String> get enabledCommandIds {
    final raw = _prefs.getStringList(_kEnabledCommands);
    if (raw != null) return raw.toSet();
    // migrate a legacy single-string JSON blob, if any
    final blob = _prefs.getString(_kEnabledCommands);
    if (blob == null) return <String>{};
    try {
      return {for (final e in jsonDecode(blob) as List) e.toString()};
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> setEnabledCommandIds(Set<String> ids) =>
      _prefs.setStringList(_kEnabledCommands, ids.toList()..sort());

  /// User-typed key notation overriding a CIG-canonical `bindingId`, e.g.
  /// `{'v_toggle_landing_system': 'Left Alt + N'}`. Empty by default — nothing
  /// overridden until the user customizes a keybind in the Commands tab.
  Map<String, String> get customKeybinds {
    final blob = _prefs.getString(_kCustomKeybinds);
    if (blob == null) return <String, String>{};
    try {
      return {
        for (final e in (jsonDecode(blob) as Map).entries)
          e.key.toString(): e.value.toString(),
      };
    } catch (_) {
      return <String, String>{};
    }
  }

  Future<void> setCustomKeybinds(Map<String, String> overrides) =>
      _prefs.setString(_kCustomKeybinds, jsonEncode(overrides));

  // ---- intent engine ---------------------------------------------------

  /// Layer-2 engine id: `keyword` / `embedding` (default) / `llama`.
  /// Read through `IntentEngine.fromId`.
  String? get intentEngine => _prefs.getString(_kIntentEngine);

  Future<void> setIntentEngine(String id) =>
      _prefs.setString(_kIntentEngine, id);

  // ---- first-run setup ------------------------------------------------

  /// True once the user has finished or explicitly skipped the setup wizard.
  /// The wizard is also suppressed when every needed dependency already
  /// resolves (a hand-installed rig), in which case this is set silently.
  bool get setupCompleted => _prefs.getBool(_kSetupCompleted) ?? false;

  Future<void> setSetupCompleted(bool done) =>
      _prefs.setBool(_kSetupCompleted, done);

  // ---- lore -------------------------------------------------------------

  /// Ask-A.V.A-about-the-universe feature. No injection, just local
  /// retrieval, so it defaults on.
  bool get loreEnabled => _prefs.getBool(_kLoreEnabled) ?? true;

  Future<void> setLoreEnabled(bool on) => _prefs.setBool(_kLoreEnabled, on);

  /// New game data and prices are fetched from the product site as they are
  /// published.
  bool get corpusAutoUpdate => _prefs.getBool(_kCorpusAutoUpdate) ?? true;

  Future<void> setCorpusAutoUpdate(bool on) => _prefs.setBool(_kCorpusAutoUpdate, on);

  /// Keep the questions asked and the answers given in a file on this
  /// machine, to find what A.V.A gets wrong. Off until the pilot turns it on.
  bool get loreTurnLog => _prefs.getBool(_kLoreTurnLog) ?? false;

  Future<void> setLoreTurnLog(bool on) => _prefs.setBool(_kLoreTurnLog, on);

  /// Which `LoreModel` tier the LLM answer path loads: `fast` (default) or
  /// `quality`. Read through `LoreModel.fromId`.
  String? get loreModel => _prefs.getString(_kLoreModel);

  Future<void> setLoreModel(String id) => _prefs.setString(_kLoreModel, id);

  /// Lore-answer reply language (BCP-47). Retrieval and STT stay English —
  /// this only changes the LLM's output language. Defaults to English; an
  /// unrecognised persisted value (a future removed language) also falls
  /// back to English rather than sending garbage to the prompt.
  String get replyLanguage {
    final tag = _prefs.getString(_kReplyLanguage);
    return kReplyLanguages.any((l) => l.tag == tag) ? tag! : kDefaultReplyLanguageTag;
  }

  Future<void> setReplyLanguage(String tag) {
    assert(kReplyLanguages.any((l) => l.tag == tag), 'unknown reply language "$tag"');
    return _prefs.setString(_kReplyLanguage, tag);
  }

  /// Item and ship pictures in the Hangar and the Loadout, fetched from the
  /// web the first time each is shown and kept on disk: the app's one
  /// runtime download that isn't asked for by a button. On unless the pilot
  /// turned it off (the pilot chose real pictures by default, 2026-09-28);
  /// without a picture a part shows its type's icon.
  bool get showPictures => _prefs.getBool(_kShowPictures) ?? true;

  Future<void> setShowPictures(bool on) => _prefs.setBool(_kShowPictures, on);

  Future<void> _write(String key, String? value) async {
    if (value == null) {
      await _prefs.remove(key);
    } else {
      await _prefs.setString(key, value);
    }
  }
}
