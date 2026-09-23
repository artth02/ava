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
  String get sidebarGames => 'Games';

  @override
  String get sidebarSettings => 'Settings';

  @override
  String get tacticalConsole => 'Logs';

  @override
  String get tacticalCommands => 'Keybinds';

  @override
  String get commandStatusExecuted => 'Executed';

  @override
  String get commandStatusNotInjected => 'Not injected';

  @override
  String get commandStatusIdle => 'Idle';

  @override
  String get commandWaiting => 'No command executed yet';

  @override
  String get keyHoldTag => 'Hold';

  @override
  String get commandNotPressed => 'not pressed';

  @override
  String get logPanelToggle => 'Logs';

  @override
  String get appTagline => 'Advanced Voice Assistant';

  @override
  String get configurationTitle => 'Configuration';

  @override
  String gameDetected(String game) {
    return '$game detected';
  }

  @override
  String gameNotDetected(String game) {
    return '$game not detected';
  }

  @override
  String get logsDetails => 'Details';

  @override
  String get traceDialogTitle => 'Command trace';

  @override
  String traceTotalMs(int ms) {
    return '${ms}ms total';
  }

  @override
  String get traceClose => 'Close';

  @override
  String get traceStatusSkipped => 'Skipped';

  @override
  String get traceStatusDisabled => 'Disabled';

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
  String get tacticalSettings => 'Voice';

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
  String get keybindCustomizeTitle => 'Customize keybind';

  @override
  String get keybindCustomizeHint => 'e.g. Left Alt + N';

  @override
  String get keybindCustomizeSave => 'Save';

  @override
  String get keybindCustomizeReset => 'Reset to default';

  @override
  String get keybindCustomizeCancel => 'Cancel';

  @override
  String get keybindCustomTag => 'Custom';

  @override
  String get keybindUnrecognized => 'unrecognized';

  @override
  String intentEngineReady(String engine) {
    return 'ready ($engine)';
  }

  @override
  String get intentEngineOffline => 'offline';

  @override
  String get statusIntentLabel => 'Intent';

  @override
  String get statusMicLabel => 'Microphone';

  @override
  String get statusSttLabel => 'Speech model';

  @override
  String get statusReady => 'ready';

  @override
  String get statusNotReady => 'not ready';

  @override
  String get statusMicBlocked => 'blocked';

  @override
  String get statusMicNoDevice => 'unavailable';

  @override
  String get statusChecking => 'checking…';

  @override
  String get settingsTtsEngine => 'TTS engine';

  @override
  String get settingsTtsStub =>
      'edge-tts / Kokoro-TTS — configured in a later build';

  @override
  String get settingsMicrophone => 'Voice input';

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
  String get settingsVoice => 'Reply voice';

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
  String get settingsVoiceSpeed => 'Speed';

  @override
  String get settingsVoicePitch => 'Pitch';

  @override
  String get settingsVoiceStyle => 'Style';

  @override
  String get voiceStyleCustom => 'Custom';

  @override
  String get voiceStyleDefault => 'Default';

  @override
  String get voiceStyleCommanding => 'Commanding';

  @override
  String get voiceStyleVelvet => 'Velvet';

  @override
  String get voiceStyleIronVelvet => 'Iron velvet';

  @override
  String installDownload(String name, String size) {
    return 'Download $name ($size)';
  }

  @override
  String installDownloading(String name) {
    return 'Downloading $name…';
  }

  @override
  String installDownloadingProgress(
    String name,
    String received,
    String total,
  ) {
    return 'Downloading $name · $received / $total';
  }

  @override
  String installUnpacking(String name) {
    return 'Unpacking $name…';
  }

  @override
  String installFailed(String error) {
    return 'Download failed: $error';
  }

  @override
  String get installCancel => 'Cancel';

  @override
  String get installRetry => 'Retry';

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
  String get settingsMicLevelError => 'Couldn\'t open this microphone.';

  @override
  String get settingsMicLevelWaiting =>
      'Starts once continuous listening is running.';

  @override
  String get settingsContinuousListening => 'Continuous listening';

  @override
  String get settingsContinuousListeningHint =>
      'Transcribe the mic and run every spoken phrase as a command';

  @override
  String get settingsSpeechProcessing => 'Speech processing';

  @override
  String get settingsVoiceInteraction => 'Voice interaction';

  @override
  String get sttModelFast => 'Whisper Tiny · near-instant';

  @override
  String get sttModelStandard => 'Whisper Standard · recommended';

  @override
  String get sttModelAccurate => 'Whisper Accurate · slower';

  @override
  String get sttModelMoonshine => 'Sherpa Moonshine · fastest';

  @override
  String get sttModelTransducer => 'Sherpa Transducer · command-biased';

  @override
  String get settingsSttDelay => 'End-of-speech delay';

  @override
  String get settingsSttMissing =>
      'Speech engine not installed — drop whisper-cli + a ggml model in the app folder (see README). Voice trigger stays off; the command field still works.';

  @override
  String get settingsIntentModel => 'Command understanding';

  @override
  String get settingsIntentModelHint =>
      'Understands phrasing beyond exact keywords. Falls back to keyword matching until installed.';

  @override
  String get installDownloadAction => 'Download';
}
