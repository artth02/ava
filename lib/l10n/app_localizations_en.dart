// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppL10nEn extends AppL10n {
  AppL10nEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'A.V.A';

  @override
  String get sidebarProfiles => 'Profiles';

  @override
  String get statusDiscovered => 'Auto-discovered';

  @override
  String get statusMissing => 'Not found';

  @override
  String get statusUnknown => 'Not scanned';

  @override
  String get tacticalConsole => 'Console';

  @override
  String get tacticalCommands => 'Commands';

  @override
  String cmdEnabledCount(int enabled, int total) {
    return '$enabled of $total enabled';
  }

  @override
  String get cmdEnableAll => 'Enable all';

  @override
  String get cmdDisableAll => 'Disable all';

  @override
  String get cmdCatFlight => 'Flight';

  @override
  String get cmdCatPower => 'Power';

  @override
  String get cmdCatQuantum => 'Quantum';

  @override
  String get cmdCatCombat => 'Combat';

  @override
  String get cmdCatScanning => 'Scanning & industry';

  @override
  String get cmdCatShip => 'Ship systems';

  @override
  String get cmdCatHud => 'HUD & apps';

  @override
  String get cmdCatSeat => 'Seat & bailout';

  @override
  String get cmdCatOnFoot => 'On foot';

  @override
  String get consoleVerbose => 'Verbose';

  @override
  String get consoleAwaiting => 'AWAITING COMMAND';

  @override
  String get consoleQuietHint =>
      'NO PIPELINE ACTIVITY YET\nturn on Verbose for all logs';

  @override
  String consoleHiddenCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'lines',
      one: 'line',
    );
    return '$count verbose $_temp0 hidden';
  }

  @override
  String get tacticalKeybinds => 'Bindings';

  @override
  String get tacticalSettings => 'Voice & Language';

  @override
  String get micIdle => 'Mic idle';

  @override
  String get micListening => 'Listening';

  @override
  String get searchBindingsHint => 'Filter bindings…';

  @override
  String get devQueryHint => 'Type a command (dev)…';

  @override
  String get devQuerySend => 'Send';

  @override
  String get bindingsInjectable => 'injectable';

  @override
  String get bindingsUnbound => 'unbound';

  @override
  String get bindingsUsingDefaults => 'Using bundled defaults';

  @override
  String get bindingsManual => 'manual';

  @override
  String get bindingsBrowse => 'Browse';

  @override
  String get bindingsClear => 'Clear';

  @override
  String get bindingsRescan => 'Re-scan the install';

  @override
  String get bindingsAutoDetect => 'Auto-detect';

  @override
  String bindingsFoundCount(int count) {
    return '$count found';
  }

  @override
  String get ollamaReady => 'Ollama ready';

  @override
  String get ollamaExternal => 'Ollama (external)';

  @override
  String get ollamaOffline => 'Ollama offline — keyword mode';

  @override
  String get languageEnglish => 'English';

  @override
  String get languagePortuguese => 'Português';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsTtsEngine => 'TTS engine';

  @override
  String get settingsTtsStub =>
      'edge-tts / Kokoro-TTS — configured in a later build';

  @override
  String get settingsMicrophone => 'Microphone';

  @override
  String get settingsMicRefresh => 'Refresh device list';

  @override
  String get settingsMicNone => 'No input devices found';

  @override
  String get settingsMicSystemDefault => 'System default';

  @override
  String get settingsMicDefaultTag => 'default';

  @override
  String get settingsMicPermissionNeeded => 'Microphone access is not granted';

  @override
  String get settingsMicGrant => 'Grant access';

  @override
  String get settingsUiLanguage => 'Interface language';

  @override
  String get settingsUiLanguageHint => 'Language of menus and labels';

  @override
  String get settingsAssistantLanguage => 'Assistant language';

  @override
  String get settingsAssistantLanguageHint =>
      'Language you speak commands in and A.V.A replies in';

  @override
  String get settingsVoice => 'Voice';

  @override
  String get settingsVoiceHint =>
      'Reply voice for the selected assistant language';

  @override
  String get settingsSpokenReplies => 'Spoken replies';

  @override
  String get settingsSpokenRepliesHint =>
      'A.V.A speaks a short confirmation after each command';

  @override
  String get settingsSpokenRepliesOff =>
      'Commands run silently — no voice output.';

  @override
  String get settingsVoiceSource => 'Voice source';

  @override
  String get voiceSourceEdge => 'Edge · online neural';

  @override
  String get voiceSourceKokoro => 'Kokoro · offline neural';

  @override
  String get voiceSourceSystem => 'System · OS built-in';

  @override
  String get settingsVoiceVolume => 'Volume';

  @override
  String get voiceTest => 'Test';

  @override
  String get voiceUnsupported => 'not in this build';

  @override
  String get settingsVoiceRefresh => 'Re-check voice availability';

  @override
  String get voiceReady => 'ready';

  @override
  String get voiceNeedsNetwork => 'needs internet';

  @override
  String get voiceNeedsModel => 'not downloaded';

  @override
  String get voiceEngineOnline => 'online';

  @override
  String get voiceEngineOffline => 'offline';

  @override
  String get micBlocked => 'Mic blocked';

  @override
  String get micNoEngine => 'Voice: no engine';

  @override
  String get micHearing => 'Hearing…';

  @override
  String get micTranscribing => 'Transcribing…';

  @override
  String get settingsMicLevelHint =>
      'Speak normally — bars must cross the line to trigger listening.';

  @override
  String get settingsContinuousListening => 'Continuous listening';

  @override
  String get settingsContinuousListeningHint =>
      'Transcribe the mic and run every spoken phrase as a command';

  @override
  String get settingsSttModel => 'Speech model';

  @override
  String get sttModelTiny => 'tiny — fastest';

  @override
  String get sttModelBase => 'base — more accurate';

  @override
  String get sttModelSmall => 'small — best for Portuguese';

  @override
  String get sttModelTurbo => 'turbo — most accurate, larger';

  @override
  String get sttModelAuto => 'auto — largest installed';

  @override
  String get settingsSttDelay => 'End-of-speech delay';

  @override
  String get settingsSttMissing =>
      'Speech engine not installed — drop whisper-cli + a ggml model in the app folder (see README). Voice trigger stays off; the command field still works.';
}
