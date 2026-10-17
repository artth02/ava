import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppL10n
/// returned by `AppL10n.of(context)`.
///
/// Applications need to include `AppL10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppL10n.localizationsDelegates,
///   supportedLocales: AppL10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppL10n.supportedLocales
/// property.
abstract class AppL10n {
  AppL10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppL10n of(BuildContext context) {
    return Localizations.of<AppL10n>(context, AppL10n)!;
  }

  static const LocalizationsDelegate<AppL10n> delegate = _AppL10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'A.V.A'**
  String get appTitle;

  /// No description provided for @sidebarGames.
  ///
  /// In en, this message translates to:
  /// **'Games'**
  String get sidebarGames;

  /// No description provided for @sidebarSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get sidebarSettings;

  /// No description provided for @tacticalConsole.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get tacticalConsole;

  /// No description provided for @tacticalCommands.
  ///
  /// In en, this message translates to:
  /// **'Keybinds'**
  String get tacticalCommands;

  /// No description provided for @commandStatusExecuted.
  ///
  /// In en, this message translates to:
  /// **'Executed'**
  String get commandStatusExecuted;

  /// No description provided for @commandStatusNotInjected.
  ///
  /// In en, this message translates to:
  /// **'Not injected'**
  String get commandStatusNotInjected;

  /// No description provided for @commandStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Not run'**
  String get commandStatusFailed;

  /// No description provided for @commandStatusIgnored.
  ///
  /// In en, this message translates to:
  /// **'Ignored'**
  String get commandStatusIgnored;

  /// No description provided for @keyHoldTag.
  ///
  /// In en, this message translates to:
  /// **'Hold'**
  String get keyHoldTag;

  /// No description provided for @commandNotPressed.
  ///
  /// In en, this message translates to:
  /// **'not pressed'**
  String get commandNotPressed;

  /// No description provided for @chatTab.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chatTab;

  /// No description provided for @chatEmpty.
  ///
  /// In en, this message translates to:
  /// **'Ask A.V.A anything, or say a command.'**
  String get chatEmpty;

  /// No description provided for @chatCollapse.
  ///
  /// In en, this message translates to:
  /// **'Compact view'**
  String get chatCollapse;

  /// No description provided for @chatExpand.
  ///
  /// In en, this message translates to:
  /// **'Show the chat'**
  String get chatExpand;

  /// No description provided for @chatVoiceInput.
  ///
  /// In en, this message translates to:
  /// **'Spoken'**
  String get chatVoiceInput;

  /// No description provided for @chatTypedInput.
  ///
  /// In en, this message translates to:
  /// **'Typed'**
  String get chatTypedInput;

  /// No description provided for @chatNeedsCallWord.
  ///
  /// In en, this message translates to:
  /// **'Lore is off, so I only take commands. Start with a call word, like \"AVA, landing gear down\".'**
  String get chatNeedsCallWord;

  /// No description provided for @chatLoreUnavailable.
  ///
  /// In en, this message translates to:
  /// **'I can\'t answer questions right now: lore is off or the universe data isn\'t installed. Check it in the game\'s configuration.'**
  String get chatLoreUnavailable;

  /// No description provided for @chatUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get chatUndo;

  /// No description provided for @chatUndone.
  ///
  /// In en, this message translates to:
  /// **'Undone'**
  String get chatUndone;

  /// No description provided for @chatStillWaiting.
  ///
  /// In en, this message translates to:
  /// **'I still need an answer to my question. {prompt}'**
  String chatStillWaiting(String prompt);

  /// No description provided for @chatIgnoredNoCommands.
  ///
  /// In en, this message translates to:
  /// **'No commands are turned on. Turn them on under Keybinds in the game\'s configuration.'**
  String get chatIgnoredNoCommands;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Advanced Voice Assistant'**
  String get appTagline;

  /// No description provided for @configurationTitle.
  ///
  /// In en, this message translates to:
  /// **'Configuration'**
  String get configurationTitle;

  /// No description provided for @gameDetected.
  ///
  /// In en, this message translates to:
  /// **'{game} detected'**
  String gameDetected(String game);

  /// No description provided for @gameNotDetected.
  ///
  /// In en, this message translates to:
  /// **'{game} not detected'**
  String gameNotDetected(String game);

  /// No description provided for @logsDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get logsDetails;

  /// No description provided for @traceDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Command trace'**
  String get traceDialogTitle;

  /// No description provided for @traceTotalMs.
  ///
  /// In en, this message translates to:
  /// **'{ms}ms total'**
  String traceTotalMs(int ms);

  /// No description provided for @traceClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get traceClose;

  /// No description provided for @traceStatusSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get traceStatusSkipped;

  /// No description provided for @traceStatusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get traceStatusDisabled;

  /// No description provided for @cmdEnabledCount.
  ///
  /// In en, this message translates to:
  /// **'{enabled} of {total} enabled'**
  String cmdEnabledCount(int enabled, int total);

  /// No description provided for @cmdEnableAll.
  ///
  /// In en, this message translates to:
  /// **'Enable all'**
  String get cmdEnableAll;

  /// No description provided for @cmdDisableAll.
  ///
  /// In en, this message translates to:
  /// **'Disable all'**
  String get cmdDisableAll;

  /// No description provided for @cmdCatFlight.
  ///
  /// In en, this message translates to:
  /// **'Flight'**
  String get cmdCatFlight;

  /// No description provided for @cmdCatPower.
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get cmdCatPower;

  /// No description provided for @cmdCatQuantum.
  ///
  /// In en, this message translates to:
  /// **'Quantum'**
  String get cmdCatQuantum;

  /// No description provided for @cmdCatCombat.
  ///
  /// In en, this message translates to:
  /// **'Combat'**
  String get cmdCatCombat;

  /// No description provided for @cmdCatScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning & industry'**
  String get cmdCatScanning;

  /// No description provided for @cmdCatShip.
  ///
  /// In en, this message translates to:
  /// **'Ship systems'**
  String get cmdCatShip;

  /// No description provided for @cmdCatHud.
  ///
  /// In en, this message translates to:
  /// **'HUD & apps'**
  String get cmdCatHud;

  /// No description provided for @cmdCatSeat.
  ///
  /// In en, this message translates to:
  /// **'Seat & bailout'**
  String get cmdCatSeat;

  /// No description provided for @cmdCatOnFoot.
  ///
  /// In en, this message translates to:
  /// **'On foot'**
  String get cmdCatOnFoot;

  /// No description provided for @consoleVerbose.
  ///
  /// In en, this message translates to:
  /// **'Verbose'**
  String get consoleVerbose;

  /// No description provided for @consoleAwaiting.
  ///
  /// In en, this message translates to:
  /// **'AWAITING COMMAND'**
  String get consoleAwaiting;

  /// No description provided for @consoleQuietHint.
  ///
  /// In en, this message translates to:
  /// **'NO PIPELINE ACTIVITY YET\nturn on Verbose for all logs'**
  String get consoleQuietHint;

  /// No description provided for @consoleHiddenCount.
  ///
  /// In en, this message translates to:
  /// **'{count} verbose {count, plural, one{line} other{lines}} hidden'**
  String consoleHiddenCount(int count);

  /// No description provided for @tacticalSettings.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get tacticalSettings;

  /// No description provided for @micIdle.
  ///
  /// In en, this message translates to:
  /// **'Mic idle'**
  String get micIdle;

  /// No description provided for @micListening.
  ///
  /// In en, this message translates to:
  /// **'Listening'**
  String get micListening;

  /// No description provided for @searchBindingsHint.
  ///
  /// In en, this message translates to:
  /// **'Filter bindings…'**
  String get searchBindingsHint;

  /// No description provided for @devQueryHint.
  ///
  /// In en, this message translates to:
  /// **'Ask anything…'**
  String get devQueryHint;

  /// No description provided for @devQuerySend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get devQuerySend;

  /// No description provided for @bindingsInjectable.
  ///
  /// In en, this message translates to:
  /// **'injectable'**
  String get bindingsInjectable;

  /// No description provided for @bindingsUnbound.
  ///
  /// In en, this message translates to:
  /// **'unbound'**
  String get bindingsUnbound;

  /// No description provided for @bindingsUsingDefaults.
  ///
  /// In en, this message translates to:
  /// **'Using bundled defaults'**
  String get bindingsUsingDefaults;

  /// No description provided for @bindingsManual.
  ///
  /// In en, this message translates to:
  /// **'manual'**
  String get bindingsManual;

  /// No description provided for @bindingsBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get bindingsBrowse;

  /// No description provided for @bindingsClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get bindingsClear;

  /// No description provided for @bindingsRescan.
  ///
  /// In en, this message translates to:
  /// **'Re-scan the install'**
  String get bindingsRescan;

  /// No description provided for @bindingsAutoDetect.
  ///
  /// In en, this message translates to:
  /// **'Auto-detect'**
  String get bindingsAutoDetect;

  /// No description provided for @bindingsFoundCount.
  ///
  /// In en, this message translates to:
  /// **'{count} found'**
  String bindingsFoundCount(int count);

  /// No description provided for @keybindCustomizeTitle.
  ///
  /// In en, this message translates to:
  /// **'Customize keybind'**
  String get keybindCustomizeTitle;

  /// No description provided for @keybindCustomizeHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Left Alt + N'**
  String get keybindCustomizeHint;

  /// No description provided for @keybindCustomizeSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get keybindCustomizeSave;

  /// No description provided for @keybindCustomizeReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get keybindCustomizeReset;

  /// No description provided for @keybindCustomizeCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get keybindCustomizeCancel;

  /// No description provided for @keybindCustomTag.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get keybindCustomTag;

  /// No description provided for @keybindUnrecognized.
  ///
  /// In en, this message translates to:
  /// **'unrecognized'**
  String get keybindUnrecognized;

  /// No description provided for @intentEngineReady.
  ///
  /// In en, this message translates to:
  /// **'ready ({engine})'**
  String intentEngineReady(String engine);

  /// No description provided for @intentEngineOffline.
  ///
  /// In en, this message translates to:
  /// **'offline'**
  String get intentEngineOffline;

  /// No description provided for @statusIntentLabel.
  ///
  /// In en, this message translates to:
  /// **'Intent'**
  String get statusIntentLabel;

  /// No description provided for @statusMicLabel.
  ///
  /// In en, this message translates to:
  /// **'Microphone'**
  String get statusMicLabel;

  /// No description provided for @statusSttLabel.
  ///
  /// In en, this message translates to:
  /// **'Speech model'**
  String get statusSttLabel;

  /// No description provided for @statusReady.
  ///
  /// In en, this message translates to:
  /// **'ready'**
  String get statusReady;

  /// No description provided for @statusNotReady.
  ///
  /// In en, this message translates to:
  /// **'not ready'**
  String get statusNotReady;

  /// No description provided for @statusMicBlocked.
  ///
  /// In en, this message translates to:
  /// **'blocked'**
  String get statusMicBlocked;

  /// No description provided for @statusMicNoDevice.
  ///
  /// In en, this message translates to:
  /// **'unavailable'**
  String get statusMicNoDevice;

  /// No description provided for @statusChecking.
  ///
  /// In en, this message translates to:
  /// **'checking…'**
  String get statusChecking;

  /// No description provided for @settingsTtsEngine.
  ///
  /// In en, this message translates to:
  /// **'TTS engine'**
  String get settingsTtsEngine;

  /// No description provided for @settingsMicrophone.
  ///
  /// In en, this message translates to:
  /// **'Voice input'**
  String get settingsMicrophone;

  /// No description provided for @settingsMicRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh device list'**
  String get settingsMicRefresh;

  /// No description provided for @settingsMicNone.
  ///
  /// In en, this message translates to:
  /// **'No input devices found'**
  String get settingsMicNone;

  /// No description provided for @settingsMicSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get settingsMicSystemDefault;

  /// No description provided for @settingsMicDefaultTag.
  ///
  /// In en, this message translates to:
  /// **'default'**
  String get settingsMicDefaultTag;

  /// No description provided for @settingsMicPermissionNeeded.
  ///
  /// In en, this message translates to:
  /// **'Microphone access is not granted'**
  String get settingsMicPermissionNeeded;

  /// No description provided for @settingsMicGrant.
  ///
  /// In en, this message translates to:
  /// **'Grant access'**
  String get settingsMicGrant;

  /// No description provided for @settingsVoice.
  ///
  /// In en, this message translates to:
  /// **'Reply voice'**
  String get settingsVoice;

  /// No description provided for @settingsSpokenReplies.
  ///
  /// In en, this message translates to:
  /// **'Spoken replies'**
  String get settingsSpokenReplies;

  /// No description provided for @settingsSpokenRepliesHint.
  ///
  /// In en, this message translates to:
  /// **'A.V.A speaks a short confirmation after each command'**
  String get settingsSpokenRepliesHint;

  /// No description provided for @settingsSpokenRepliesOff.
  ///
  /// In en, this message translates to:
  /// **'Commands run silently · no voice output.'**
  String get settingsSpokenRepliesOff;

  /// No description provided for @settingsVoiceSource.
  ///
  /// In en, this message translates to:
  /// **'Voice source'**
  String get settingsVoiceSource;

  /// No description provided for @voiceSourceEdge.
  ///
  /// In en, this message translates to:
  /// **'Edge · online neural'**
  String get voiceSourceEdge;

  /// No description provided for @voiceSourceKokoro.
  ///
  /// In en, this message translates to:
  /// **'Kokoro · offline neural'**
  String get voiceSourceKokoro;

  /// No description provided for @voiceSourceSystem.
  ///
  /// In en, this message translates to:
  /// **'System · OS built-in'**
  String get voiceSourceSystem;

  /// No description provided for @settingsVoiceVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get settingsVoiceVolume;

  /// No description provided for @settingsVoiceSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get settingsVoiceSpeed;

  /// No description provided for @settingsVoicePitch.
  ///
  /// In en, this message translates to:
  /// **'Pitch'**
  String get settingsVoicePitch;

  /// No description provided for @settingsVoiceStyle.
  ///
  /// In en, this message translates to:
  /// **'Style'**
  String get settingsVoiceStyle;

  /// No description provided for @voiceStyleCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get voiceStyleCustom;

  /// No description provided for @voiceStyleDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get voiceStyleDefault;

  /// No description provided for @voiceStyleCommanding.
  ///
  /// In en, this message translates to:
  /// **'Commanding'**
  String get voiceStyleCommanding;

  /// No description provided for @voiceStyleVelvet.
  ///
  /// In en, this message translates to:
  /// **'Velvet'**
  String get voiceStyleVelvet;

  /// No description provided for @voiceStyleIronVelvet.
  ///
  /// In en, this message translates to:
  /// **'Iron velvet'**
  String get voiceStyleIronVelvet;

  /// No description provided for @installDownload.
  ///
  /// In en, this message translates to:
  /// **'Download {name} ({size})'**
  String installDownload(String name, String size);

  /// No description provided for @installDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading {name}…'**
  String installDownloading(String name);

  /// No description provided for @installDownloadingProgress.
  ///
  /// In en, this message translates to:
  /// **'Downloading {name} · {received} / {total}'**
  String installDownloadingProgress(String name, String received, String total);

  /// No description provided for @installUnpacking.
  ///
  /// In en, this message translates to:
  /// **'Unpacking {name}…'**
  String installUnpacking(String name);

  /// No description provided for @installFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed: {error}'**
  String installFailed(String error);

  /// No description provided for @installCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get installCancel;

  /// No description provided for @installRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get installRetry;

  /// No description provided for @voiceTest.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get voiceTest;

  /// No description provided for @voiceUnsupported.
  ///
  /// In en, this message translates to:
  /// **'not in this build'**
  String get voiceUnsupported;

  /// No description provided for @settingsVoiceRefresh.
  ///
  /// In en, this message translates to:
  /// **'Re-check voice availability'**
  String get settingsVoiceRefresh;

  /// No description provided for @voiceReady.
  ///
  /// In en, this message translates to:
  /// **'ready'**
  String get voiceReady;

  /// No description provided for @voiceNeedsNetwork.
  ///
  /// In en, this message translates to:
  /// **'needs internet'**
  String get voiceNeedsNetwork;

  /// No description provided for @voiceNeedsModel.
  ///
  /// In en, this message translates to:
  /// **'not downloaded'**
  String get voiceNeedsModel;

  /// No description provided for @voiceEngineOnline.
  ///
  /// In en, this message translates to:
  /// **'online'**
  String get voiceEngineOnline;

  /// No description provided for @voiceEngineOffline.
  ///
  /// In en, this message translates to:
  /// **'offline'**
  String get voiceEngineOffline;

  /// No description provided for @micBlocked.
  ///
  /// In en, this message translates to:
  /// **'Mic blocked'**
  String get micBlocked;

  /// No description provided for @micNoEngine.
  ///
  /// In en, this message translates to:
  /// **'Voice: no engine'**
  String get micNoEngine;

  /// No description provided for @micHearing.
  ///
  /// In en, this message translates to:
  /// **'Hearing…'**
  String get micHearing;

  /// No description provided for @micTranscribing.
  ///
  /// In en, this message translates to:
  /// **'Transcribing…'**
  String get micTranscribing;

  /// No description provided for @settingsMicLevelHint.
  ///
  /// In en, this message translates to:
  /// **'Speak normally · bars must cross the line to trigger listening.'**
  String get settingsMicLevelHint;

  /// No description provided for @settingsMicLevelError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open this microphone.'**
  String get settingsMicLevelError;

  /// No description provided for @settingsMicLevelWaiting.
  ///
  /// In en, this message translates to:
  /// **'Starts once continuous listening is running.'**
  String get settingsMicLevelWaiting;

  /// No description provided for @settingsContinuousListening.
  ///
  /// In en, this message translates to:
  /// **'Continuous listening'**
  String get settingsContinuousListening;

  /// No description provided for @settingsContinuousListeningHint.
  ///
  /// In en, this message translates to:
  /// **'Transcribe the mic and run every spoken phrase as a command'**
  String get settingsContinuousListeningHint;

  /// No description provided for @settingsSpeechProcessing.
  ///
  /// In en, this message translates to:
  /// **'Speech processing'**
  String get settingsSpeechProcessing;

  /// No description provided for @settingsVoiceInteraction.
  ///
  /// In en, this message translates to:
  /// **'Voice interaction'**
  String get settingsVoiceInteraction;

  /// No description provided for @sttModelFast.
  ///
  /// In en, this message translates to:
  /// **'Whisper Tiny · near-instant'**
  String get sttModelFast;

  /// No description provided for @sttModelStandard.
  ///
  /// In en, this message translates to:
  /// **'Whisper Standard · recommended'**
  String get sttModelStandard;

  /// No description provided for @sttModelAccurate.
  ///
  /// In en, this message translates to:
  /// **'Whisper Accurate · slower'**
  String get sttModelAccurate;

  /// No description provided for @sttModelMoonshine.
  ///
  /// In en, this message translates to:
  /// **'Sherpa Moonshine · fastest'**
  String get sttModelMoonshine;

  /// No description provided for @sttModelTransducer.
  ///
  /// In en, this message translates to:
  /// **'Sherpa Transducer · command-biased'**
  String get sttModelTransducer;

  /// No description provided for @settingsSttDelay.
  ///
  /// In en, this message translates to:
  /// **'End-of-speech delay'**
  String get settingsSttDelay;

  /// No description provided for @settingsSttMissing.
  ///
  /// In en, this message translates to:
  /// **'Speech engine not installed · drop whisper-cli + a ggml model in the app folder (see README). Voice trigger stays off; the command field still works.'**
  String get settingsSttMissing;

  /// No description provided for @settingsIntentModel.
  ///
  /// In en, this message translates to:
  /// **'Command understanding'**
  String get settingsIntentModel;

  /// No description provided for @settingsIntentModelHint.
  ///
  /// In en, this message translates to:
  /// **'Understands phrasing beyond exact keywords. Falls back to keyword matching until installed.'**
  String get settingsIntentModelHint;

  /// No description provided for @installDownloadAction.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get installDownloadAction;

  /// No description provided for @loreSectionLabel.
  ///
  /// In en, this message translates to:
  /// **'Lore'**
  String get loreSectionLabel;

  /// No description provided for @loreEnabledTitle.
  ///
  /// In en, this message translates to:
  /// **'Ask about the universe'**
  String get loreEnabledTitle;

  /// No description provided for @loreEnabledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ships, weapons, where to buy · grounded in the placed corpus, never invented.'**
  String get loreEnabledSubtitle;

  /// No description provided for @loreCorpusNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'No corpus installed.'**
  String get loreCorpusNotInstalled;

  /// No description provided for @loreCorpusOutdated.
  ///
  /// In en, this message translates to:
  /// **'The installed corpus is from a different A.V.A version and can\'t be used. Reinstall A.V.A to get a matching one.'**
  String get loreCorpusOutdated;

  /// No description provided for @loreCorpusStatus.
  ///
  /// In en, this message translates to:
  /// **'Corpus v{corpusVersion} · SC {gameVersion} · {chunkCount} entries'**
  String loreCorpusStatus(
    String corpusVersion,
    String gameVersion,
    String chunkCount,
  );

  /// No description provided for @loreWaitingFor.
  ///
  /// In en, this message translates to:
  /// **'Waiting for: {facet} ({options})'**
  String loreWaitingFor(String facet, String options);

  /// No description provided for @loreWaitingForLocation.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your location: name a planet, moon or station'**
  String get loreWaitingForLocation;

  /// No description provided for @loreCancelAction.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get loreCancelAction;

  /// No description provided for @loreTraceTitle.
  ///
  /// In en, this message translates to:
  /// **'Lore reply'**
  String get loreTraceTitle;

  /// No description provided for @loreTraceMode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get loreTraceMode;

  /// Trace mode badge: the template draft was reworded into natural speech by the local LLM.
  ///
  /// In en, this message translates to:
  /// **'LLM polish'**
  String get loreTraceModePolished;

  /// Trace label above the template draft a polished lore reply was reworded from.
  ///
  /// In en, this message translates to:
  /// **'DRAFT BEFORE POLISH'**
  String get loreTraceDraft;

  /// No description provided for @loreTraceModeTemplate.
  ///
  /// In en, this message translates to:
  /// **'Template'**
  String get loreTraceModeTemplate;

  /// No description provided for @loreTraceOutcome.
  ///
  /// In en, this message translates to:
  /// **'Outcome'**
  String get loreTraceOutcome;

  /// Trace row: what the lore pipeline took the question to mean (asked-about attribute, resolved entity, intent).
  ///
  /// In en, this message translates to:
  /// **'Understood as'**
  String get loreTraceUnderstood;

  /// No description provided for @loreTraceOutcomeAnswered.
  ///
  /// In en, this message translates to:
  /// **'Answered'**
  String get loreTraceOutcomeAnswered;

  /// No description provided for @loreTraceOutcomeAsked.
  ///
  /// In en, this message translates to:
  /// **'Asked a clarifying question'**
  String get loreTraceOutcomeAsked;

  /// No description provided for @loreTraceOutcomeTaught.
  ///
  /// In en, this message translates to:
  /// **'Explained the facet'**
  String get loreTraceOutcomeTaught;

  /// No description provided for @loreTraceOutcomeNotFound.
  ///
  /// In en, this message translates to:
  /// **'Not found in the corpus'**
  String get loreTraceOutcomeNotFound;

  /// No description provided for @loreTraceOutcomeCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get loreTraceOutcomeCancelled;

  /// No description provided for @loreTraceOutcomeExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get loreTraceOutcomeExpired;

  /// No description provided for @loreTraceOutcomeNoted.
  ///
  /// In en, this message translates to:
  /// **'Noted'**
  String get loreTraceOutcomeNoted;

  /// No description provided for @loreTraceSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get loreTraceSources;

  /// No description provided for @loreTraceUsedFacts.
  ///
  /// In en, this message translates to:
  /// **'Facts used'**
  String get loreTraceUsedFacts;

  /// No description provided for @loreTraceStages.
  ///
  /// In en, this message translates to:
  /// **'Time by stage'**
  String get loreTraceStages;

  /// No description provided for @loreTraceStageSkipped.
  ///
  /// In en, this message translates to:
  /// **'skipped'**
  String get loreTraceStageSkipped;

  /// No description provided for @loreLatencyMs.
  ///
  /// In en, this message translates to:
  /// **'{ms} ms'**
  String loreLatencyMs(int ms);

  /// No description provided for @loreShowPicturesTitle.
  ///
  /// In en, this message translates to:
  /// **'Show pictures'**
  String get loreShowPicturesTitle;

  /// No description provided for @loreShowPicturesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ship and part pictures in the Hangar, downloaded from starcitizen.tools the first time each is shown and kept on this computer. Without one, an item shows an icon of its type (icons by game-icons.net, CC BY 3.0).'**
  String get loreShowPicturesSubtitle;

  /// Main page tab beside Chat and Logs: the pilot's ships, cargo, items and blueprints.
  ///
  /// In en, this message translates to:
  /// **'Hangar'**
  String get hangarTab;

  /// No description provided for @hangarTabShips.
  ///
  /// In en, this message translates to:
  /// **'Ships'**
  String get hangarTabShips;

  /// No description provided for @hangarTabCargo.
  ///
  /// In en, this message translates to:
  /// **'Cargo'**
  String get hangarTabCargo;

  /// No description provided for @hangarTabItems.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get hangarTabItems;

  /// No description provided for @hangarTabBlueprints.
  ///
  /// In en, this message translates to:
  /// **'Blueprints'**
  String get hangarTabBlueprints;

  /// No description provided for @hangarTabHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get hangarTabHistory;

  /// No description provided for @hangarNoCorpus.
  ///
  /// In en, this message translates to:
  /// **'The Hangar needs the universe data. Check Configuration, Lore.'**
  String get hangarNoCorpus;

  /// No description provided for @hangarSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name'**
  String get hangarSearchHint;

  /// No description provided for @hangarAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get hangarAdd;

  /// No description provided for @hangarAddShip.
  ///
  /// In en, this message translates to:
  /// **'Add a ship'**
  String get hangarAddShip;

  /// No description provided for @hangarAddCargo.
  ///
  /// In en, this message translates to:
  /// **'Add cargo'**
  String get hangarAddCargo;

  /// No description provided for @hangarAddItem.
  ///
  /// In en, this message translates to:
  /// **'Add an item'**
  String get hangarAddItem;

  /// No description provided for @hangarAddBlueprint.
  ///
  /// In en, this message translates to:
  /// **'Add a blueprint'**
  String get hangarAddBlueprint;

  /// No description provided for @hangarRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get hangarRemove;

  /// No description provided for @hangarNoShips.
  ///
  /// In en, this message translates to:
  /// **'No ships yet. Add one here, or tell A.V.A \"I bought a Gladius\".'**
  String get hangarNoShips;

  /// No description provided for @hangarNoCargo.
  ///
  /// In en, this message translates to:
  /// **'No cargo yet. Add some here, or tell A.V.A \"I mined 32 SCU of Iron\".'**
  String get hangarNoCargo;

  /// No description provided for @hangarNoItems.
  ///
  /// In en, this message translates to:
  /// **'No items yet. Add one here, or tell A.V.A \"I got a Medical Pen\".'**
  String get hangarNoItems;

  /// No description provided for @hangarNoBlueprints.
  ///
  /// In en, this message translates to:
  /// **'No blueprints yet. Add one here, or tell A.V.A \"I got the Killshot Rifle blueprint\".'**
  String get hangarNoBlueprints;

  /// No description provided for @hangarNoHistory.
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded yet.'**
  String get hangarNoHistory;

  /// No description provided for @hangarPickShip.
  ///
  /// In en, this message translates to:
  /// **'Pick a ship to see its loadout.'**
  String get hangarPickShip;

  /// No description provided for @hangarNickname.
  ///
  /// In en, this message translates to:
  /// **'Nickname'**
  String get hangarNickname;

  /// No description provided for @hangarResetStock.
  ///
  /// In en, this message translates to:
  /// **'Reset to stock'**
  String get hangarResetStock;

  /// No description provided for @hangarRemoveShip.
  ///
  /// In en, this message translates to:
  /// **'Remove ship'**
  String get hangarRemoveShip;

  /// Badge on a loadout port holding a part the pilot fitted (not stock).
  ///
  /// In en, this message translates to:
  /// **'YOURS'**
  String get hangarYours;

  /// No description provided for @hangarEmptyPort.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get hangarEmptyPort;

  /// No description provided for @hangarNoLoadout.
  ///
  /// In en, this message translates to:
  /// **'No swappable parts on record for this ship.'**
  String get hangarNoLoadout;

  /// No description provided for @hangarPickPart.
  ///
  /// In en, this message translates to:
  /// **'Choose a part'**
  String get hangarPickPart;

  /// No description provided for @hangarStockOption.
  ///
  /// In en, this message translates to:
  /// **'Back to stock: {name}'**
  String hangarStockOption(String name);

  /// No description provided for @hangarNoParts.
  ///
  /// In en, this message translates to:
  /// **'Nothing in the data fits this port.'**
  String get hangarNoParts;

  /// No description provided for @hangarPrice.
  ///
  /// In en, this message translates to:
  /// **'{price} aUEC'**
  String hangarPrice(String price);

  /// No description provided for @hangarScu.
  ///
  /// In en, this message translates to:
  /// **'{scu} SCU'**
  String hangarScu(String scu);

  /// No description provided for @hangarSellFor.
  ///
  /// In en, this message translates to:
  /// **'Best sale: {value} aUEC at {where}'**
  String hangarSellFor(String value, String where);

  /// No description provided for @hangarNoBuyer.
  ///
  /// In en, this message translates to:
  /// **'No terminal buys it.'**
  String get hangarNoBuyer;

  /// No description provided for @hangarAmountScu.
  ///
  /// In en, this message translates to:
  /// **'Amount (SCU)'**
  String get hangarAmountScu;

  /// No description provided for @hangarQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get hangarQuantity;

  /// No description provided for @hangarAllKinds.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get hangarAllKinds;

  /// Badge on a blueprint the pilot has.
  ///
  /// In en, this message translates to:
  /// **'OWNED'**
  String get hangarOwned;

  /// No description provided for @hangarDefaultBlueprint.
  ///
  /// In en, this message translates to:
  /// **'Available from the start.'**
  String get hangarDefaultBlueprint;

  /// No description provided for @hangarDropsFrom.
  ///
  /// In en, this message translates to:
  /// **'Can drop from'**
  String get hangarDropsFrom;

  /// No description provided for @hangarNoDrops.
  ///
  /// In en, this message translates to:
  /// **'No mission drops on record.'**
  String get hangarNoDrops;

  /// No description provided for @hangarNeeds.
  ///
  /// In en, this message translates to:
  /// **'Needs'**
  String get hangarNeeds;

  /// No description provided for @hangarUndoRefused.
  ///
  /// In en, this message translates to:
  /// **'Something changed it since: undo the later change first.'**
  String get hangarUndoRefused;

  /// History row: the change came from something the pilot said aloud.
  ///
  /// In en, this message translates to:
  /// **'said'**
  String get hangarSourceVoice;

  /// No description provided for @hangarSourceTyped.
  ///
  /// In en, this message translates to:
  /// **'typed'**
  String get hangarSourceTyped;

  /// No description provided for @hangarSourceManual.
  ///
  /// In en, this message translates to:
  /// **'Hangar'**
  String get hangarSourceManual;

  /// Power mode: shields on, quantum drive off.
  ///
  /// In en, this message translates to:
  /// **'Shields up'**
  String get hangarModeShields;

  /// Power mode: quantum drive on, shields off.
  ///
  /// In en, this message translates to:
  /// **'Quantum travel'**
  String get hangarModeQuantum;

  /// No description provided for @hangarStatPower.
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get hangarStatPower;

  /// No description provided for @hangarStatCooling.
  ///
  /// In en, this message translates to:
  /// **'Cooling'**
  String get hangarStatCooling;

  /// No description provided for @hangarStatEm.
  ///
  /// In en, this message translates to:
  /// **'EM'**
  String get hangarStatEm;

  /// No description provided for @hangarStatIr.
  ///
  /// In en, this message translates to:
  /// **'IR'**
  String get hangarStatIr;

  /// No description provided for @hangarStatDps.
  ///
  /// In en, this message translates to:
  /// **'Pilot DPS'**
  String get hangarStatDps;

  /// No description provided for @hangarStatAlpha.
  ///
  /// In en, this message translates to:
  /// **'Alpha'**
  String get hangarStatAlpha;

  /// No description provided for @hangarStatMissiles.
  ///
  /// In en, this message translates to:
  /// **'Missiles'**
  String get hangarStatMissiles;

  /// No description provided for @hangarStatShields.
  ///
  /// In en, this message translates to:
  /// **'Shields'**
  String get hangarStatShields;

  /// No description provided for @hangarStatQuantum.
  ///
  /// In en, this message translates to:
  /// **'Quantum'**
  String get hangarStatQuantum;

  /// No description provided for @hangarUsedOf.
  ///
  /// In en, this message translates to:
  /// **'{used} of {total}'**
  String hangarUsedOf(String used, String total);

  /// No description provided for @hangarSustained.
  ///
  /// In en, this message translates to:
  /// **'{value} sustained'**
  String hangarSustained(String value);

  /// No description provided for @hangarMissileDamage.
  ///
  /// In en, this message translates to:
  /// **'{count}, {damage} damage'**
  String hangarMissileDamage(int count, String damage);

  /// No description provided for @hangarShieldValue.
  ///
  /// In en, this message translates to:
  /// **'{hp} HP, {regen}/s'**
  String hangarShieldValue(String hp, String regen);

  /// Shield stat in quantum travel, when the shields are off.
  ///
  /// In en, this message translates to:
  /// **'off'**
  String get hangarShieldsOff;

  /// No description provided for @hangarPips.
  ///
  /// In en, this message translates to:
  /// **'POWER PIPS'**
  String get hangarPips;

  /// Button: every part back to its most power segments.
  ///
  /// In en, this message translates to:
  /// **'All at most'**
  String get hangarPipsReset;

  /// The guns' shared power pool, one pip row.
  ///
  /// In en, this message translates to:
  /// **'Weapons'**
  String get hangarWeaponsPool;

  /// No description provided for @hangarOverPower.
  ///
  /// In en, this message translates to:
  /// **'{amount} segments more than the plant makes: take pips off something.'**
  String hangarOverPower(String amount);

  /// No description provided for @hangarOverCooling.
  ///
  /// In en, this message translates to:
  /// **'More heat than the coolers carry off.'**
  String get hangarOverCooling;

  /// No description provided for @hangarUnknownParts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 part isn\'t in the data: its draw is missing.} other{{count} parts aren\'t in the data: their draw is missing.}}'**
  String hangarUnknownParts(int count);

  /// Main page tab beside Chat, Logs and Hangar: the pilot's personal gear loadouts and their stats.
  ///
  /// In en, this message translates to:
  /// **'Loadout'**
  String get loadoutTab;

  /// No description provided for @loadoutEmpty.
  ///
  /// In en, this message translates to:
  /// **'No loadouts yet. Create one to see its protection and weapon stats.'**
  String get loadoutEmpty;

  /// No description provided for @loadoutNew.
  ///
  /// In en, this message translates to:
  /// **'New loadout'**
  String get loadoutNew;

  /// No description provided for @loadoutDefaultName.
  ///
  /// In en, this message translates to:
  /// **'Loadout {number}'**
  String loadoutDefaultName(int number);

  /// No description provided for @loadoutNameHint.
  ///
  /// In en, this message translates to:
  /// **'Loadout name'**
  String get loadoutNameHint;

  /// No description provided for @loadoutDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get loadoutDuplicate;

  /// No description provided for @loadoutDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get loadoutDelete;

  /// Badge on the loadout the pilot says they wear now.
  ///
  /// In en, this message translates to:
  /// **'WEARING'**
  String get loadoutWearing;

  /// No description provided for @loadoutWearThis.
  ///
  /// In en, this message translates to:
  /// **'I\'m wearing this'**
  String get loadoutWearThis;

  /// Badge on an item in the pilot's Hangar inventory.
  ///
  /// In en, this message translates to:
  /// **'OWNED'**
  String get loadoutOwned;

  /// No description provided for @loadoutOwnedOnly.
  ///
  /// In en, this message translates to:
  /// **'Owned only'**
  String get loadoutOwnedOnly;

  /// No description provided for @loadoutClearSlot.
  ///
  /// In en, this message translates to:
  /// **'Empty this slot'**
  String get loadoutClearSlot;

  /// No description provided for @loadoutGroupArmor.
  ///
  /// In en, this message translates to:
  /// **'Armor'**
  String get loadoutGroupArmor;

  /// No description provided for @loadoutGroupWeapons.
  ///
  /// In en, this message translates to:
  /// **'Weapons'**
  String get loadoutGroupWeapons;

  /// No description provided for @loadoutGroupUtility.
  ///
  /// In en, this message translates to:
  /// **'Utility'**
  String get loadoutGroupUtility;

  /// No description provided for @loadoutGroupThrowables.
  ///
  /// In en, this message translates to:
  /// **'Throwables'**
  String get loadoutGroupThrowables;

  /// No description provided for @loadoutGroupConsumables.
  ///
  /// In en, this message translates to:
  /// **'Consumables'**
  String get loadoutGroupConsumables;

  /// No description provided for @loadoutGroupMagazines.
  ///
  /// In en, this message translates to:
  /// **'Spare magazines'**
  String get loadoutGroupMagazines;

  /// No description provided for @loadoutSlotUndersuit.
  ///
  /// In en, this message translates to:
  /// **'Undersuit'**
  String get loadoutSlotUndersuit;

  /// No description provided for @loadoutSlotHelmet.
  ///
  /// In en, this message translates to:
  /// **'Helmet'**
  String get loadoutSlotHelmet;

  /// No description provided for @loadoutSlotCore.
  ///
  /// In en, this message translates to:
  /// **'Core (torso)'**
  String get loadoutSlotCore;

  /// No description provided for @loadoutSlotArms.
  ///
  /// In en, this message translates to:
  /// **'Arms'**
  String get loadoutSlotArms;

  /// No description provided for @loadoutSlotLegs.
  ///
  /// In en, this message translates to:
  /// **'Legs'**
  String get loadoutSlotLegs;

  /// No description provided for @loadoutSlotBackpack.
  ///
  /// In en, this message translates to:
  /// **'Backpack'**
  String get loadoutSlotBackpack;

  /// No description provided for @loadoutSlotPrimary.
  ///
  /// In en, this message translates to:
  /// **'Primary weapon'**
  String get loadoutSlotPrimary;

  /// No description provided for @loadoutSlotSecondary.
  ///
  /// In en, this message translates to:
  /// **'Secondary weapon'**
  String get loadoutSlotSecondary;

  /// No description provided for @loadoutSlotSidearm.
  ///
  /// In en, this message translates to:
  /// **'Sidearm'**
  String get loadoutSlotSidearm;

  /// No description provided for @loadoutSlotOptic.
  ///
  /// In en, this message translates to:
  /// **'Optic'**
  String get loadoutSlotOptic;

  /// No description provided for @loadoutSlotBarrel.
  ///
  /// In en, this message translates to:
  /// **'Barrel'**
  String get loadoutSlotBarrel;

  /// No description provided for @loadoutSlotUnderbarrel.
  ///
  /// In en, this message translates to:
  /// **'Underbarrel'**
  String get loadoutSlotUnderbarrel;

  /// No description provided for @loadoutSlotMagazine.
  ///
  /// In en, this message translates to:
  /// **'Magazine'**
  String get loadoutSlotMagazine;

  /// No description provided for @loadoutSlotSpareMagazine.
  ///
  /// In en, this message translates to:
  /// **'Spare magazine {number}'**
  String loadoutSlotSpareMagazine(int number);

  /// No description provided for @loadoutSlotThrowable.
  ///
  /// In en, this message translates to:
  /// **'Throwable {number}'**
  String loadoutSlotThrowable(int number);

  /// No description provided for @loadoutSlotMedPen.
  ///
  /// In en, this message translates to:
  /// **'Med pen {number}'**
  String loadoutSlotMedPen(int number);

  /// No description provided for @loadoutSlotOxyPen.
  ///
  /// In en, this message translates to:
  /// **'Oxygen pen {number}'**
  String loadoutSlotOxyPen(int number);

  /// No description provided for @loadoutSlotUtility.
  ///
  /// In en, this message translates to:
  /// **'Utility {number}'**
  String loadoutSlotUtility(int number);

  /// No description provided for @loadoutProtection.
  ///
  /// In en, this message translates to:
  /// **'Protection'**
  String get loadoutProtection;

  /// No description provided for @loadoutAreaHead.
  ///
  /// In en, this message translates to:
  /// **'Head'**
  String get loadoutAreaHead;

  /// No description provided for @loadoutAreaTorso.
  ///
  /// In en, this message translates to:
  /// **'Torso'**
  String get loadoutAreaTorso;

  /// No description provided for @loadoutAreaArms.
  ///
  /// In en, this message translates to:
  /// **'Arms'**
  String get loadoutAreaArms;

  /// No description provided for @loadoutAreaLegs.
  ///
  /// In en, this message translates to:
  /// **'Legs'**
  String get loadoutAreaLegs;

  /// No description provided for @loadoutDamage.
  ///
  /// In en, this message translates to:
  /// **'Damage'**
  String get loadoutDamage;

  /// No description provided for @loadoutStun.
  ///
  /// In en, this message translates to:
  /// **'Stun'**
  String get loadoutStun;

  /// No description provided for @loadoutNoProtection.
  ///
  /// In en, this message translates to:
  /// **'Nothing worn protects yet.'**
  String get loadoutNoProtection;

  /// No description provided for @loadoutGforce.
  ///
  /// In en, this message translates to:
  /// **'G-force tolerance'**
  String get loadoutGforce;

  /// No description provided for @loadoutTemperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get loadoutTemperature;

  /// No description provided for @loadoutRadiation.
  ///
  /// In en, this message translates to:
  /// **'Radiation'**
  String get loadoutRadiation;

  /// No description provided for @loadoutPockets.
  ///
  /// In en, this message translates to:
  /// **'Pockets'**
  String get loadoutPockets;

  /// No description provided for @loadoutWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get loadoutWeight;

  /// Header over the belt slots (utility, throwables, consumables, magazines) in the Loadout layout.
  ///
  /// In en, this message translates to:
  /// **'Carried'**
  String get loadoutCarried;

  /// Header over the weapon slots in the Loadout layout.
  ///
  /// In en, this message translates to:
  /// **'Equipment'**
  String get loadoutEquipment;

  /// Filter showing every carried slot.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get loadoutFilterAll;

  /// No description provided for @loadoutLimitedBy.
  ///
  /// In en, this message translates to:
  /// **'limited by {names}'**
  String loadoutLimitedBy(String names);

  /// No description provided for @loadoutSpareMagazines.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 spare magazine} other{{count} spare magazines}}'**
  String loadoutSpareMagazines(int count);

  /// No description provided for @loadoutWeaponAlpha.
  ///
  /// In en, this message translates to:
  /// **'Per shot'**
  String get loadoutWeaponAlpha;

  /// No description provided for @loadoutWeaponRpm.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get loadoutWeaponRpm;

  /// No description provided for @loadoutWeaponMagazine.
  ///
  /// In en, this message translates to:
  /// **'Magazine'**
  String get loadoutWeaponMagazine;

  /// No description provided for @loadoutWeaponRange.
  ///
  /// In en, this message translates to:
  /// **'Range'**
  String get loadoutWeaponRange;

  /// No description provided for @loadoutWeaponFalloff.
  ///
  /// In en, this message translates to:
  /// **'Full damage to'**
  String get loadoutWeaponFalloff;

  /// No description provided for @loadoutWeaponSpread.
  ///
  /// In en, this message translates to:
  /// **'Spread (hip)'**
  String get loadoutWeaponSpread;

  /// No description provided for @loadoutWeaponRecoil.
  ///
  /// In en, this message translates to:
  /// **'Recoil'**
  String get loadoutWeaponRecoil;

  /// No description provided for @loadoutWeaponZoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get loadoutWeaponZoom;

  /// No description provided for @loadoutWeaponVelocity.
  ///
  /// In en, this message translates to:
  /// **'Projectile speed'**
  String get loadoutWeaponVelocity;

  /// No description provided for @loadoutHeightNote.
  ///
  /// In en, this message translates to:
  /// **'Height isn\'t in the game data: every character is the same size.'**
  String get loadoutHeightNote;

  /// Shows a loadout as the body with its slots around it.
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get loadoutLayout;

  /// Shows a loadout as a grouped list of slots.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get loadoutList;
}

class _AppL10nDelegate extends LocalizationsDelegate<AppL10n> {
  const _AppL10nDelegate();

  @override
  Future<AppL10n> load(Locale locale) {
    return SynchronousFuture<AppL10n>(lookupAppL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppL10nDelegate old) => false;
}

AppL10n lookupAppL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppL10nEn();
  }

  throw FlutterError(
    'AppL10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
