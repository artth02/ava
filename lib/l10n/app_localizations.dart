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

  /// No description provided for @assistantSection.
  ///
  /// In en, this message translates to:
  /// **'Assistant'**
  String get assistantSection;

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

  /// The dock's line when a command was recognised but the game window wasn't focused.
  ///
  /// In en, this message translates to:
  /// **'{command}: not sent, the game isn\'t in front.'**
  String dockNotSent(String command);

  /// No description provided for @chatNeedsCallWord.
  ///
  /// In en, this message translates to:
  /// **'Lore is off, so I only take commands. Start with a call word, like \"AVA, landing gear down\".'**
  String get chatNeedsCallWord;

  /// No description provided for @chatLoreOff.
  ///
  /// In en, this message translates to:
  /// **'Lore is off, so I can\'t answer questions.'**
  String get chatLoreOff;

  /// Button on a chat note that says lore is off.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get chatLoreTurnOn;

  /// No description provided for @chatGameDataMissing.
  ///
  /// In en, this message translates to:
  /// **'I don\'t have the game data yet, so I can\'t answer questions.'**
  String get chatGameDataMissing;

  /// Button that checks for and downloads the game database.
  ///
  /// In en, this message translates to:
  /// **'Get the game data'**
  String get chatGameDataGet;

  /// No description provided for @chatGameDataFailed.
  ///
  /// In en, this message translates to:
  /// **'I don\'t have the game data yet. I couldn\'t get it: {problem}.'**
  String chatGameDataFailed(String problem);

  /// No description provided for @chatGameDataRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get chatGameDataRetry;

  /// No description provided for @chatGameDataChecking.
  ///
  /// In en, this message translates to:
  /// **'Looking for the game data…'**
  String get chatGameDataChecking;

  /// No description provided for @chatGameDataDownloading.
  ///
  /// In en, this message translates to:
  /// **'Getting the game data: {received} of {total} MB. I\'ll answer as soon as it\'s in.'**
  String chatGameDataDownloading(String received, String total);

  /// No description provided for @chatGameDataReady.
  ///
  /// In en, this message translates to:
  /// **'I can answer questions now. Ask me again.'**
  String get chatGameDataReady;

  /// Shown when the question asked before it arrived is answered right after.
  ///
  /// In en, this message translates to:
  /// **'I have the game data now.'**
  String get chatGameDataIn;

  /// No description provided for @chatGameDataUpdated.
  ///
  /// In en, this message translates to:
  /// **'Game data updated to {version}.'**
  String chatGameDataUpdated(String version);

  /// No description provided for @chatGameDataUpdatedWith.
  ///
  /// In en, this message translates to:
  /// **'Game data updated to {version}: {added}.'**
  String chatGameDataUpdatedWith(String version, String added);

  /// No description provided for @chatNewShips.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new ship} other{{count} new ships}}'**
  String chatNewShips(int count);

  /// No description provided for @chatNewItems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new item} other{{count} new items}}'**
  String chatNewItems(int count);

  /// No description provided for @chatNewBlueprints.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new blueprint} other{{count} new blueprints}}'**
  String chatNewBlueprints(int count);

  /// No description provided for @chatGameDataNeedsApp.
  ///
  /// In en, this message translates to:
  /// **'The game data needs a newer A.V.A. Update A.V.A first.'**
  String get chatGameDataNeedsApp;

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

  /// No description provided for @replyStop.
  ///
  /// In en, this message translates to:
  /// **'Stop reading'**
  String get replyStop;

  /// No description provided for @replyPlay.
  ///
  /// In en, this message translates to:
  /// **'Play reply'**
  String get replyPlay;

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
  /// **'{game} is running'**
  String gameDetected(String game);

  /// No description provided for @gameNotDetected.
  ///
  /// In en, this message translates to:
  /// **'{game} is not running'**
  String gameNotDetected(String game);

  /// No description provided for @logsDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get logsDetails;

  /// No description provided for @detailsKindCommand.
  ///
  /// In en, this message translates to:
  /// **'Command'**
  String get detailsKindCommand;

  /// No description provided for @detailsKindQuestion.
  ///
  /// In en, this message translates to:
  /// **'Question'**
  String get detailsKindQuestion;

  /// No description provided for @detailsHowItRan.
  ///
  /// In en, this message translates to:
  /// **'How it ran'**
  String get detailsHowItRan;

  /// No description provided for @logsFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get logsFilterAll;

  /// No description provided for @logsFilterCommands.
  ///
  /// In en, this message translates to:
  /// **'Commands'**
  String get logsFilterCommands;

  /// No description provided for @logsFilterQuestions.
  ///
  /// In en, this message translates to:
  /// **'Questions'**
  String get logsFilterQuestions;

  /// No description provided for @logsFilterErrors.
  ///
  /// In en, this message translates to:
  /// **'Errors'**
  String get logsFilterErrors;

  /// No description provided for @logsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search…'**
  String get logsSearch;

  /// No description provided for @loreHowAnswered.
  ///
  /// In en, this message translates to:
  /// **'How it was answered'**
  String get loreHowAnswered;

  /// No description provided for @traceTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get traceTotal;

  /// No description provided for @traceHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get traceHide;

  /// No description provided for @commandLaneTitle.
  ///
  /// In en, this message translates to:
  /// **'Commands'**
  String get commandLaneTitle;

  /// No description provided for @commandLaneEmpty.
  ///
  /// In en, this message translates to:
  /// **'The commands you give show here.'**
  String get commandLaneEmpty;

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

  /// No description provided for @gameRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get gameRunning;

  /// No description provided for @gameNotRunning.
  ///
  /// In en, this message translates to:
  /// **'Not running'**
  String get gameNotRunning;

  /// No description provided for @flyoutOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get flyoutOn;

  /// No description provided for @flyoutOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get flyoutOff;

  /// No description provided for @flyoutKeybindsOn.
  ///
  /// In en, this message translates to:
  /// **'{count} on'**
  String flyoutKeybindsOn(int count);

  /// No description provided for @flyoutLiveWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the game'**
  String get flyoutLiveWaiting;

  /// No description provided for @flyoutLiveNeedsPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Needs a passphrase'**
  String get flyoutLiveNeedsPassphrase;

  /// No description provided for @flyoutLiveRefused.
  ///
  /// In en, this message translates to:
  /// **'Passphrase refused'**
  String get flyoutLiveRefused;

  /// No description provided for @flyoutLiveProblem.
  ///
  /// In en, this message translates to:
  /// **'Not answering'**
  String get flyoutLiveProblem;

  /// No description provided for @flyoutAllConfiguration.
  ///
  /// In en, this message translates to:
  /// **'All configuration'**
  String get flyoutAllConfiguration;

  /// No description provided for @micOff.
  ///
  /// In en, this message translates to:
  /// **'Mic off'**
  String get micOff;

  /// No description provided for @micOffHint.
  ///
  /// In en, this message translates to:
  /// **'Click the mic to listen'**
  String get micOffHint;

  /// No description provided for @micStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get micStarting;

  /// No description provided for @voiceTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn listening on'**
  String get voiceTurnOn;

  /// No description provided for @voiceTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn listening off'**
  String get voiceTurnOff;

  /// No description provided for @voiceAllReady.
  ///
  /// In en, this message translates to:
  /// **'All systems ready'**
  String get voiceAllReady;

  /// No description provided for @voiceBasicMatching.
  ///
  /// In en, this message translates to:
  /// **'Basic command matching'**
  String get voiceBasicMatching;

  /// No description provided for @voiceCantHear.
  ///
  /// In en, this message translates to:
  /// **'Can\'t hear you yet'**
  String get voiceCantHear;

  /// No description provided for @voiceMicBlocked.
  ///
  /// In en, this message translates to:
  /// **'The microphone is blocked. Allow it in your system settings.'**
  String get voiceMicBlocked;

  /// No description provided for @voiceNoMic.
  ///
  /// In en, this message translates to:
  /// **'No microphone found'**
  String get voiceNoMic;

  /// No description provided for @voiceNoSpeechModel.
  ///
  /// In en, this message translates to:
  /// **'The speech model isn\'t installed'**
  String get voiceNoSpeechModel;

  /// No description provided for @voiceTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get voiceTryAgain;

  /// No description provided for @voiceFix.
  ///
  /// In en, this message translates to:
  /// **'Fix'**
  String get voiceFix;

  /// No description provided for @micIdle.
  ///
  /// In en, this message translates to:
  /// **'Mic idle'**
  String get micIdle;

  /// No description provided for @micHoldToTalk.
  ///
  /// In en, this message translates to:
  /// **'Hold {key} to talk'**
  String micHoldToTalk(String key);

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
  /// **'Ask about ships, items, places…'**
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
  /// **'A.V.A says its confirmations and answers aloud'**
  String get settingsSpokenRepliesHint;

  /// No description provided for @settingsBargeIn.
  ///
  /// In en, this message translates to:
  /// **'Talk over replies'**
  String get settingsBargeIn;

  /// No description provided for @settingsBargeInHint.
  ///
  /// In en, this message translates to:
  /// **'Speak while A.V.A is talking to cut it off · best with a headset; on speakers, speak up'**
  String get settingsBargeInHint;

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

  /// No description provided for @voiceHear.
  ///
  /// In en, this message translates to:
  /// **'Hear'**
  String get voiceHear;

  /// No description provided for @voiceChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get voiceChange;

  /// No description provided for @voiceFineTune.
  ///
  /// In en, this message translates to:
  /// **'Fine-tune volume, speed and pitch'**
  String get voiceFineTune;

  /// No description provided for @voiceAdjust.
  ///
  /// In en, this message translates to:
  /// **'Adjust'**
  String get voiceAdjust;

  /// No description provided for @voiceReady.
  ///
  /// In en, this message translates to:
  /// **'ready'**
  String get voiceReady;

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

  /// No description provided for @settingsMicLevelHold.
  ///
  /// In en, this message translates to:
  /// **'Hold {key} and talk to see your voice.'**
  String settingsMicLevelHold(String key);

  /// No description provided for @settingsMicLevelWaiting.
  ///
  /// In en, this message translates to:
  /// **'Starts once listening is running.'**
  String get settingsMicLevelWaiting;

  /// No description provided for @settingsContinuousListening.
  ///
  /// In en, this message translates to:
  /// **'Listening'**
  String get settingsContinuousListening;

  /// No description provided for @settingsContinuousListeningHint.
  ///
  /// In en, this message translates to:
  /// **'A.V.A hears you through the microphone'**
  String get settingsContinuousListeningHint;

  /// No description provided for @listenPushToTalk.
  ///
  /// In en, this message translates to:
  /// **'Push to talk'**
  String get listenPushToTalk;

  /// No description provided for @listenPushToTalkHint.
  ///
  /// In en, this message translates to:
  /// **'Only while you hold a key'**
  String get listenPushToTalkHint;

  /// No description provided for @listenAlwaysOn.
  ///
  /// In en, this message translates to:
  /// **'Always on'**
  String get listenAlwaysOn;

  /// No description provided for @listenAlwaysOnHint.
  ///
  /// In en, this message translates to:
  /// **'Hands free, say “AVA” first'**
  String get listenAlwaysOnHint;

  /// No description provided for @talkKeyTitle.
  ///
  /// In en, this message translates to:
  /// **'Hold to talk'**
  String get talkKeyTitle;

  /// No description provided for @talkKeyHint.
  ///
  /// In en, this message translates to:
  /// **'No need to say “AVA” while you hold it'**
  String get talkKeyHint;

  /// No description provided for @talkKeyHeldTitle.
  ///
  /// In en, this message translates to:
  /// **'Listening…'**
  String get talkKeyHeldTitle;

  /// No description provided for @talkKeyHeldHint.
  ///
  /// In en, this message translates to:
  /// **'Let go when you finish'**
  String get talkKeyHeldHint;

  /// No description provided for @talkKeyPressCap.
  ///
  /// In en, this message translates to:
  /// **'Press a key'**
  String get talkKeyPressCap;

  /// No description provided for @talkKeyPressTitle.
  ///
  /// In en, this message translates to:
  /// **'Press the key you want'**
  String get talkKeyPressTitle;

  /// No description provided for @talkKeyPressHint.
  ///
  /// In en, this message translates to:
  /// **'A mouse side button works too. Esc keeps the current one'**
  String get talkKeyPressHint;

  /// No description provided for @talkKeyCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get talkKeyCancel;

  /// No description provided for @talkKeyConflict.
  ///
  /// In en, this message translates to:
  /// **'Your keybindings use this key too: {names}{more, plural, =0{} other{ and {more} more}}. The game will react while you talk.'**
  String talkKeyConflict(String names, int more);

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
  /// **'Whisper Standard · best on clean speech'**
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
  /// **'Sherpa Zipformer · recommended for commands'**
  String get sttModelTransducer;

  /// No description provided for @settingsSttDelay.
  ///
  /// In en, this message translates to:
  /// **'End-of-speech delay'**
  String get settingsSttDelay;

  /// No description provided for @settingsSttMissing.
  ///
  /// In en, this message translates to:
  /// **'The speech engine could not start (see Logs). Voice commands stay off; the command field still works.'**
  String get settingsSttMissing;

  /// No description provided for @settingsSttModelMissing.
  ///
  /// In en, this message translates to:
  /// **'{model} is not downloaded yet ({size}). Voice commands stay off until it is; the command field still works.'**
  String settingsSttModelMissing(String model, String size);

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

  /// No description provided for @liveDataLabel.
  ///
  /// In en, this message translates to:
  /// **'Live data'**
  String get liveDataLabel;

  /// No description provided for @liveUndersuit.
  ///
  /// In en, this message translates to:
  /// **'Undersuit'**
  String get liveUndersuit;

  /// No description provided for @liveHelmet.
  ///
  /// In en, this message translates to:
  /// **'Helmet'**
  String get liveHelmet;

  /// No description provided for @liveCore.
  ///
  /// In en, this message translates to:
  /// **'Core'**
  String get liveCore;

  /// No description provided for @liveArms.
  ///
  /// In en, this message translates to:
  /// **'Arms'**
  String get liveArms;

  /// No description provided for @liveLegs.
  ///
  /// In en, this message translates to:
  /// **'Legs'**
  String get liveLegs;

  /// No description provided for @liveBackpack.
  ///
  /// In en, this message translates to:
  /// **'Backpack'**
  String get liveBackpack;

  /// No description provided for @liveNotWorn.
  ///
  /// In en, this message translates to:
  /// **'Not worn'**
  String get liveNotWorn;

  /// No description provided for @liveOtherVariant.
  ///
  /// In en, this message translates to:
  /// **'{name} (new variant)'**
  String liveOtherVariant(String name);

  /// No description provided for @liveSection.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get liveSection;

  /// No description provided for @liveOff.
  ///
  /// In en, this message translates to:
  /// **'Turn on Live data in the game\'s configuration (the cog beside Star Citizen) and save the passphrase.'**
  String get liveOff;

  /// No description provided for @liveNoShip.
  ///
  /// In en, this message translates to:
  /// **'Not in a ship'**
  String get liveNoShip;

  /// No description provided for @livePoweredOffHint.
  ///
  /// In en, this message translates to:
  /// **'Power it on to read shields and fuel.'**
  String get livePoweredOffHint;

  /// No description provided for @liveLanded.
  ///
  /// In en, this message translates to:
  /// **'Landed'**
  String get liveLanded;

  /// No description provided for @liveFlying.
  ///
  /// In en, this message translates to:
  /// **'Flying'**
  String get liveFlying;

  /// No description provided for @liveGearUp.
  ///
  /// In en, this message translates to:
  /// **'Gear up'**
  String get liveGearUp;

  /// No description provided for @liveGearDown.
  ///
  /// In en, this message translates to:
  /// **'Gear down'**
  String get liveGearDown;

  /// No description provided for @liveGearLowering.
  ///
  /// In en, this message translates to:
  /// **'Gear coming down'**
  String get liveGearLowering;

  /// No description provided for @liveGearRaising.
  ///
  /// In en, this message translates to:
  /// **'Gear going up'**
  String get liveGearRaising;

  /// No description provided for @liveDoorsOpen.
  ///
  /// In en, this message translates to:
  /// **'Doors open'**
  String get liveDoorsOpen;

  /// No description provided for @liveDoorsClosed.
  ///
  /// In en, this message translates to:
  /// **'Doors closed'**
  String get liveDoorsClosed;

  /// No description provided for @liveDoorsLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get liveDoorsLocked;

  /// No description provided for @liveLightsOn.
  ///
  /// In en, this message translates to:
  /// **'Lights on'**
  String get liveLightsOn;

  /// No description provided for @liveWarnMissile.
  ///
  /// In en, this message translates to:
  /// **'Missile'**
  String get liveWarnMissile;

  /// No description provided for @liveWarnFire.
  ///
  /// In en, this message translates to:
  /// **'Incoming fire'**
  String get liveWarnFire;

  /// No description provided for @liveWarnProximity.
  ///
  /// In en, this message translates to:
  /// **'Proximity'**
  String get liveWarnProximity;

  /// No description provided for @liveWarnShields.
  ///
  /// In en, this message translates to:
  /// **'Shields'**
  String get liveWarnShields;

  /// No description provided for @liveWarnPower.
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get liveWarnPower;

  /// No description provided for @liveWarnWeapons.
  ///
  /// In en, this message translates to:
  /// **'Weapons'**
  String get liveWarnWeapons;

  /// No description provided for @liveWarnThrusters.
  ///
  /// In en, this message translates to:
  /// **'Thrusters'**
  String get liveWarnThrusters;

  /// No description provided for @liveWarnCooling.
  ///
  /// In en, this message translates to:
  /// **'Cooling'**
  String get liveWarnCooling;

  /// No description provided for @liveWarnQuantum.
  ///
  /// In en, this message translates to:
  /// **'Quantum drive'**
  String get liveWarnQuantum;

  /// No description provided for @liveWarnRadar.
  ///
  /// In en, this message translates to:
  /// **'Radar'**
  String get liveWarnRadar;

  /// No description provided for @liveShip.
  ///
  /// In en, this message translates to:
  /// **'Ship'**
  String get liveShip;

  /// No description provided for @liveLastShip.
  ///
  /// In en, this message translates to:
  /// **'{name} · seen {minutes} min ago'**
  String liveLastShip(String name, int minutes);

  /// No description provided for @liveLastShipNow.
  ///
  /// In en, this message translates to:
  /// **'{name} · seen just now'**
  String liveLastShipNow(String name);

  /// No description provided for @liveHull.
  ///
  /// In en, this message translates to:
  /// **'Hull'**
  String get liveHull;

  /// No description provided for @liveShields.
  ///
  /// In en, this message translates to:
  /// **'Shields'**
  String get liveShields;

  /// No description provided for @liveHydrogen.
  ///
  /// In en, this message translates to:
  /// **'Hydrogen'**
  String get liveHydrogen;

  /// No description provided for @liveQuantumFuel.
  ///
  /// In en, this message translates to:
  /// **'Quantum fuel'**
  String get liveQuantumFuel;

  /// No description provided for @liveOf.
  ///
  /// In en, this message translates to:
  /// **'{ready} of {total}'**
  String liveOf(int ready, int total);

  /// No description provided for @livePlace.
  ///
  /// In en, this message translates to:
  /// **'Place'**
  String get livePlace;

  /// No description provided for @liveZone.
  ///
  /// In en, this message translates to:
  /// **'Zone'**
  String get liveZone;

  /// No description provided for @liveArmistice.
  ///
  /// In en, this message translates to:
  /// **'Armistice'**
  String get liveArmistice;

  /// No description provided for @liveAir.
  ///
  /// In en, this message translates to:
  /// **'Air'**
  String get liveAir;

  /// No description provided for @liveBreathable.
  ///
  /// In en, this message translates to:
  /// **'Breathable'**
  String get liveBreathable;

  /// No description provided for @liveNotBreathable.
  ///
  /// In en, this message translates to:
  /// **'Not breathable'**
  String get liveNotBreathable;

  /// No description provided for @livePressure.
  ///
  /// In en, this message translates to:
  /// **'Pressure'**
  String get livePressure;

  /// No description provided for @liveGravity.
  ///
  /// In en, this message translates to:
  /// **'Gravity'**
  String get liveGravity;

  /// No description provided for @liveRadiation.
  ///
  /// In en, this message translates to:
  /// **'Radiation'**
  String get liveRadiation;

  /// No description provided for @liveYou.
  ///
  /// In en, this message translates to:
  /// **'Self'**
  String get liveYou;

  /// No description provided for @liveHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get liveHealth;

  /// No description provided for @liveOxygen.
  ///
  /// In en, this message translates to:
  /// **'Oxygen'**
  String get liveOxygen;

  /// No description provided for @liveHunger.
  ///
  /// In en, this message translates to:
  /// **'Hunger'**
  String get liveHunger;

  /// No description provided for @liveThirst.
  ///
  /// In en, this message translates to:
  /// **'Thirst'**
  String get liveThirst;

  /// No description provided for @livePosture.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get livePosture;

  /// No description provided for @liveOnFoot.
  ///
  /// In en, this message translates to:
  /// **'On foot'**
  String get liveOnFoot;

  /// No description provided for @liveEva.
  ///
  /// In en, this message translates to:
  /// **'EVA'**
  String get liveEva;

  /// No description provided for @liveSeated.
  ///
  /// In en, this message translates to:
  /// **'Seated'**
  String get liveSeated;

  /// No description provided for @livePilotSeat.
  ///
  /// In en, this message translates to:
  /// **'Pilot seat'**
  String get livePilotSeat;

  /// No description provided for @liveGunnerSeat.
  ///
  /// In en, this message translates to:
  /// **'Gunner seat'**
  String get liveGunnerSeat;

  /// No description provided for @liveQuantumDrive.
  ///
  /// In en, this message translates to:
  /// **'Quantum drive'**
  String get liveQuantumDrive;

  /// No description provided for @liveQuantumOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get liveQuantumOff;

  /// No description provided for @liveQuantumIdle.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get liveQuantumIdle;

  /// No description provided for @liveQuantumAligning.
  ///
  /// In en, this message translates to:
  /// **'Aligning'**
  String get liveQuantumAligning;

  /// No description provided for @liveQuantumTravelling.
  ///
  /// In en, this message translates to:
  /// **'Travelling'**
  String get liveQuantumTravelling;

  /// No description provided for @liveQuantumCooldown.
  ///
  /// In en, this message translates to:
  /// **'Cooling down'**
  String get liveQuantumCooldown;

  /// No description provided for @liveDestination.
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get liveDestination;

  /// No description provided for @liveArrivesIn.
  ///
  /// In en, this message translates to:
  /// **'Arrives in'**
  String get liveArrivesIn;

  /// No description provided for @livePillQuantum.
  ///
  /// In en, this message translates to:
  /// **'Quantum travel'**
  String get livePillQuantum;

  /// No description provided for @livePillInShip.
  ///
  /// In en, this message translates to:
  /// **'In ship'**
  String get livePillInShip;

  /// No description provided for @liveOutside.
  ///
  /// In en, this message translates to:
  /// **'Outside'**
  String get liveOutside;

  /// No description provided for @liveAlertNoAir.
  ///
  /// In en, this message translates to:
  /// **'No breathable air'**
  String get liveAlertNoAir;

  /// No description provided for @liveAlertCold.
  ///
  /// In en, this message translates to:
  /// **'Colder than your suit\'s rating'**
  String get liveAlertCold;

  /// No description provided for @liveAlertHot.
  ///
  /// In en, this message translates to:
  /// **'Hotter than your suit\'s rating'**
  String get liveAlertHot;

  /// No description provided for @liveAlertOxygen.
  ///
  /// In en, this message translates to:
  /// **'Oxygen low'**
  String get liveAlertOxygen;

  /// No description provided for @liveAlertHealth.
  ///
  /// In en, this message translates to:
  /// **'Health low'**
  String get liveAlertHealth;

  /// No description provided for @liveAlertRefuel.
  ///
  /// In en, this message translates to:
  /// **'Refuel before you leave'**
  String get liveAlertRefuel;

  /// No description provided for @liveQuantumTo.
  ///
  /// In en, this message translates to:
  /// **'Quantum travel to {place}'**
  String liveQuantumTo(String place);

  /// No description provided for @liveNoContract.
  ///
  /// In en, this message translates to:
  /// **'No contract tracked'**
  String get liveNoContract;

  /// No description provided for @liveMinutesLeft.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min left'**
  String liveMinutesLeft(int minutes);

  /// No description provided for @liveShieldsOff.
  ///
  /// In en, this message translates to:
  /// **'off'**
  String get liveShieldsOff;

  /// No description provided for @liveFacesLabel.
  ///
  /// In en, this message translates to:
  /// **'Faces'**
  String get liveFacesLabel;

  /// No description provided for @liveWeapons.
  ///
  /// In en, this message translates to:
  /// **'Weapons'**
  String get liveWeapons;

  /// No description provided for @liveFlares.
  ///
  /// In en, this message translates to:
  /// **'Flares'**
  String get liveFlares;

  /// No description provided for @liveNoise.
  ///
  /// In en, this message translates to:
  /// **'Noise'**
  String get liveNoise;

  /// No description provided for @liveStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get liveStatus;

  /// No description provided for @liveSurroundings.
  ///
  /// In en, this message translates to:
  /// **'Surroundings'**
  String get liveSurroundings;

  /// No description provided for @liveOutsideTemp.
  ///
  /// In en, this message translates to:
  /// **'outside'**
  String get liveOutsideTemp;

  /// No description provided for @liveSuitRange.
  ///
  /// In en, this message translates to:
  /// **'suit {min} to {max}'**
  String liveSuitRange(int min, int max);

  /// No description provided for @liveSuit.
  ///
  /// In en, this message translates to:
  /// **'Suit'**
  String get liveSuit;

  /// No description provided for @liveSuitTorso.
  ///
  /// In en, this message translates to:
  /// **'torso protection {percent}%'**
  String liveSuitTorso(int percent);

  /// No description provided for @liveSuitRadiation.
  ///
  /// In en, this message translates to:
  /// **'radiation capacity {capacity}'**
  String liveSuitRadiation(int capacity);

  /// No description provided for @liveDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Read from the running game'**
  String get liveDataTitle;

  /// No description provided for @liveDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your ship and where you are, and your armor from the game\'s log. Read on this PC only, never saved or sent.'**
  String get liveDataSubtitle;

  /// No description provided for @liveDataStep1.
  ///
  /// In en, this message translates to:
  /// **'In the game, open Options > Comms, FOIP, VR & Head Tracking'**
  String get liveDataStep1;

  /// No description provided for @liveDataStep2.
  ///
  /// In en, this message translates to:
  /// **'Turn on Game Telemetry'**
  String get liveDataStep2;

  /// No description provided for @liveDataStep3.
  ///
  /// In en, this message translates to:
  /// **'Copy the passphrase and paste it here'**
  String get liveDataStep3;

  /// No description provided for @liveDataSavedOnPc.
  ///
  /// In en, this message translates to:
  /// **'Passphrase saved on this PC'**
  String get liveDataSavedOnPc;

  /// No description provided for @liveDataChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get liveDataChange;

  /// No description provided for @liveDataCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get liveDataCancel;

  /// No description provided for @liveDataShow.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get liveDataShow;

  /// No description provided for @liveDataHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get liveDataHide;

  /// No description provided for @liveWarningsTitle.
  ///
  /// In en, this message translates to:
  /// **'Spoken warnings'**
  String get liveWarningsTitle;

  /// No description provided for @liveWarningsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A.V.A speaks up on her own. Each one also shows in the chat.'**
  String get liveWarningsSubtitle;

  /// No description provided for @liveWarningsSample.
  ///
  /// In en, this message translates to:
  /// **'Hear a sample'**
  String get liveWarningsSample;

  /// No description provided for @liveWarningsHear.
  ///
  /// In en, this message translates to:
  /// **'Hear this warning'**
  String get liveWarningsHear;

  /// No description provided for @liveKindDestination.
  ///
  /// In en, this message translates to:
  /// **'Where you are headed'**
  String get liveKindDestination;

  /// No description provided for @liveKindTrip.
  ///
  /// In en, this message translates to:
  /// **'Quantum trip time and arrival'**
  String get liveKindTrip;

  /// No description provided for @liveWarningsExample.
  ///
  /// In en, this message translates to:
  /// **'Example: {line}'**
  String liveWarningsExample(String line);

  /// No description provided for @liveWarningsUrgent.
  ///
  /// In en, this message translates to:
  /// **'urgent'**
  String get liveWarningsUrgent;

  /// No description provided for @liveWarningsCount.
  ///
  /// In en, this message translates to:
  /// **'{on} of {total} warnings on'**
  String liveWarningsCount(int on, int total);

  /// No description provided for @liveWarningsGroupCount.
  ///
  /// In en, this message translates to:
  /// **'{on} of {total} on'**
  String liveWarningsGroupCount(int on, int total);

  /// No description provided for @liveWarningsOff.
  ///
  /// In en, this message translates to:
  /// **'{name} off'**
  String liveWarningsOff(String name);

  /// No description provided for @liveWarningsReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get liveWarningsReset;

  /// No description provided for @liveKindTakingFire.
  ///
  /// In en, this message translates to:
  /// **'Taking fire'**
  String get liveKindTakingFire;

  /// No description provided for @liveKindCountermeasures.
  ///
  /// In en, this message translates to:
  /// **'Flares and noise'**
  String get liveKindCountermeasures;

  /// No description provided for @liveKindFuel.
  ///
  /// In en, this message translates to:
  /// **'Fuel'**
  String get liveKindFuel;

  /// No description provided for @liveKindSystemFaults.
  ///
  /// In en, this message translates to:
  /// **'System faults'**
  String get liveKindSystemFaults;

  /// No description provided for @liveKindNoAir.
  ///
  /// In en, this message translates to:
  /// **'No air'**
  String get liveKindNoAir;

  /// No description provided for @liveKindNeeds.
  ///
  /// In en, this message translates to:
  /// **'Hunger and thirst'**
  String get liveKindNeeds;

  /// No description provided for @liveKindCrimeStat.
  ///
  /// In en, this message translates to:
  /// **'CrimeStat'**
  String get liveKindCrimeStat;

  /// No description provided for @liveKindWeather.
  ///
  /// In en, this message translates to:
  /// **'Armor and weather'**
  String get liveKindWeather;

  /// No description provided for @liveDataPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Passphrase'**
  String get liveDataPassphrase;

  /// No description provided for @liveDataSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get liveDataSave;

  /// No description provided for @liveDataGameNotRunning.
  ///
  /// In en, this message translates to:
  /// **'Star Citizen isn\'t running.'**
  String get liveDataGameNotRunning;

  /// No description provided for @liveDataPassphraseNeeded.
  ///
  /// In en, this message translates to:
  /// **'Save the game\'s passphrase to connect.'**
  String get liveDataPassphraseNeeded;

  /// No description provided for @liveDataConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get liveDataConnecting;

  /// No description provided for @liveDataConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get liveDataConnected;

  /// No description provided for @liveDataFrozen.
  ///
  /// In en, this message translates to:
  /// **'The game stopped sending. Trying again…'**
  String get liveDataFrozen;

  /// No description provided for @liveDataRefused.
  ///
  /// In en, this message translates to:
  /// **'The game refused the passphrase. Copy it again from the game\'s options.'**
  String get liveDataRefused;

  /// No description provided for @liveDataNotOffered.
  ///
  /// In en, this message translates to:
  /// **'No answer from the game. Check that Game Telemetry is on. Trying again…'**
  String get liveDataNotOffered;

  /// No description provided for @loreEnabledTitle.
  ///
  /// In en, this message translates to:
  /// **'Ask about the universe'**
  String get loreEnabledTitle;

  /// No description provided for @loreEnabledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ships, weapons, where to buy. Answers come only from the game data.'**
  String get loreEnabledSubtitle;

  /// No description provided for @loreTryAsking.
  ///
  /// In en, this message translates to:
  /// **'Try asking'**
  String get loreTryAsking;

  /// No description provided for @loreExampleMine.
  ///
  /// In en, this message translates to:
  /// **'Where can I mine iron?'**
  String get loreExampleMine;

  /// No description provided for @loreExampleFighter.
  ///
  /// In en, this message translates to:
  /// **'What\'s the fastest light fighter?'**
  String get loreExampleFighter;

  /// No description provided for @loreExampleSpeed.
  ///
  /// In en, this message translates to:
  /// **'What\'s the Gladius\'s top speed?'**
  String get loreExampleSpeed;

  /// No description provided for @loreDataName.
  ///
  /// In en, this message translates to:
  /// **'Game data'**
  String get loreDataName;

  /// No description provided for @loreDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Game data for Star Citizen {version}'**
  String loreDataTitle(String version);

  /// No description provided for @loreDataEntries.
  ///
  /// In en, this message translates to:
  /// **'{count} entries'**
  String loreDataEntries(int count);

  /// No description provided for @loreDataUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get loreDataUpToDate;

  /// No description provided for @loreDataUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get loreDataUpdated;

  /// No description provided for @loreDataRestored.
  ///
  /// In en, this message translates to:
  /// **'Previous version restored'**
  String get loreDataRestored;

  /// No description provided for @loreDataMissing.
  ///
  /// In en, this message translates to:
  /// **'No game data yet'**
  String get loreDataMissing;

  /// No description provided for @loreDataMissingHint.
  ///
  /// In en, this message translates to:
  /// **'Press Check now to download it.'**
  String get loreDataMissingHint;

  /// No description provided for @loreDataOutdated.
  ///
  /// In en, this message translates to:
  /// **'The game data is from a different A.V.A version'**
  String get loreDataOutdated;

  /// No description provided for @loreDataOutdatedHint.
  ///
  /// In en, this message translates to:
  /// **'It can\'t be used. Press Check now to get a matching one.'**
  String get loreDataOutdatedHint;

  /// No description provided for @loreAutoUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep game data up to date'**
  String get loreAutoUpdateTitle;

  /// No description provided for @loreAutoUpdateSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Gets new game versions and prices from A.V.A\'s site on its own. Nothing about you is sent.'**
  String get loreAutoUpdateSubtitle;

  /// No description provided for @lorePricesToday.
  ///
  /// In en, this message translates to:
  /// **'Prices from today'**
  String get lorePricesToday;

  /// No description provided for @lorePricesYesterday.
  ///
  /// In en, this message translates to:
  /// **'Prices from yesterday'**
  String get lorePricesYesterday;

  /// No description provided for @lorePricesDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'Prices from {days} days ago'**
  String lorePricesDaysAgo(int days);

  /// No description provided for @loreDataChecked.
  ///
  /// In en, this message translates to:
  /// **'checked {ago}'**
  String loreDataChecked(String ago);

  /// No description provided for @agoJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get agoJustNow;

  /// No description provided for @agoMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min ago'**
  String agoMinutes(int count);

  /// No description provided for @agoHours.
  ///
  /// In en, this message translates to:
  /// **'{count} h ago'**
  String agoHours(int count);

  /// No description provided for @agoDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day ago} other{{count} days ago}}'**
  String agoDays(int count);

  /// No description provided for @loreUpdatePrices.
  ///
  /// In en, this message translates to:
  /// **'Newer prices are available'**
  String get loreUpdatePrices;

  /// No description provided for @loreUpdateDownloadingPrices.
  ///
  /// In en, this message translates to:
  /// **'Downloading newer prices'**
  String get loreUpdateDownloadingPrices;

  /// No description provided for @loreUpdateSwitching.
  ///
  /// In en, this message translates to:
  /// **'Switching to the new data…'**
  String get loreUpdateSwitching;

  /// No description provided for @loreUpdateCheck.
  ///
  /// In en, this message translates to:
  /// **'Check now'**
  String get loreUpdateCheck;

  /// No description provided for @loreUpdateChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get loreUpdateChecking;

  /// No description provided for @loreUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Star Citizen {version} data is available'**
  String loreUpdateAvailable(String version);

  /// No description provided for @loreUpdateCorrected.
  ///
  /// In en, this message translates to:
  /// **'Newer data for Star Citizen {version} is available'**
  String loreUpdateCorrected(String version);

  /// No description provided for @loreUpdateYouHave.
  ///
  /// In en, this message translates to:
  /// **'You have {version}'**
  String loreUpdateYouHave(String version);

  /// No description provided for @loreUpdateSize.
  ///
  /// In en, this message translates to:
  /// **'{size} MB download'**
  String loreUpdateSize(String size);

  /// No description provided for @loreUpdateInstall.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get loreUpdateInstall;

  /// No description provided for @loreUpdateNeedsApp.
  ///
  /// In en, this message translates to:
  /// **'Newer game data needs a newer A.V.A'**
  String get loreUpdateNeedsApp;

  /// No description provided for @loreUpdateNeedsAppHint.
  ///
  /// In en, this message translates to:
  /// **'It is for Star Citizen {version}. Update A.V.A first.'**
  String loreUpdateNeedsAppHint(String version);

  /// No description provided for @loreUpdateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading Star Citizen {version} data'**
  String loreUpdateDownloading(String version);

  /// No description provided for @loreUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update'**
  String get loreUpdateFailed;

  /// No description provided for @loreUpdateRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore previous version'**
  String get loreUpdateRestore;

  /// No description provided for @loreUpdateMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get loreUpdateMore;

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

  /// Hint in the banner's inline nickname field.
  ///
  /// In en, this message translates to:
  /// **'+ nickname'**
  String get hangarNicknameAdd;

  /// No description provided for @hangarAllPlaces.
  ///
  /// In en, this message translates to:
  /// **'All locations'**
  String get hangarAllPlaces;

  /// Cargo or items the pilot kept without saying where.
  ///
  /// In en, this message translates to:
  /// **'No location'**
  String get hangarNoPlace;

  /// No description provided for @hangarAddPlace.
  ///
  /// In en, this message translates to:
  /// **'Add a location'**
  String get hangarAddPlace;

  /// No description provided for @hangarRemovePlace.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String hangarRemovePlace(String name);

  /// No description provided for @hangarPlaceCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 place} other{{count} places}}'**
  String hangarPlaceCount(int count);

  /// No description provided for @hangarItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String hangarItemCount(int count);

  /// No description provided for @hangarNothingHere.
  ///
  /// In en, this message translates to:
  /// **'Nothing kept at {place} yet.'**
  String hangarNothingHere(String place);

  /// No description provided for @hangarBlueprintsKnown.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{none known yet} =1{1 known} other{{count} known}}'**
  String hangarBlueprintsKnown(int count);

  /// No description provided for @hangarHistoryCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{no changes yet} =1{1 change, can be undone} other{{count} changes, each can be undone}}'**
  String hangarHistoryCount(int count);

  /// No description provided for @hangarShipOf.
  ///
  /// In en, this message translates to:
  /// **'{index} of {count}'**
  String hangarShipOf(int index, int count);

  /// A ship with none of the pilot's parts fitted.
  ///
  /// In en, this message translates to:
  /// **'stock'**
  String get hangarStockShip;

  /// No description provided for @hangarPartsChanged.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 part changed} other{{count} parts changed}}'**
  String hangarPartsChanged(int count);

  /// No description provided for @hangarSpecCrew.
  ///
  /// In en, this message translates to:
  /// **'Crew'**
  String get hangarSpecCrew;

  /// No description provided for @hangarSpecCargo.
  ///
  /// In en, this message translates to:
  /// **'Cargo'**
  String get hangarSpecCargo;

  /// No description provided for @hangarSpecScm.
  ///
  /// In en, this message translates to:
  /// **'SCM'**
  String get hangarSpecScm;

  /// No description provided for @hangarSpecHull.
  ///
  /// In en, this message translates to:
  /// **'Hull'**
  String get hangarSpecHull;

  /// No description provided for @hangarSpecInsurance.
  ///
  /// In en, this message translates to:
  /// **'Insurance'**
  String get hangarSpecInsurance;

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

  /// No description provided for @hangarStatAlpha.
  ///
  /// In en, this message translates to:
  /// **'Alpha'**
  String get hangarStatAlpha;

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

  /// No description provided for @hangarDamageTitle.
  ///
  /// In en, this message translates to:
  /// **'Damage'**
  String get hangarDamageTitle;

  /// No description provided for @hangarDamageDps.
  ///
  /// In en, this message translates to:
  /// **'DPS'**
  String get hangarDamageDps;

  /// No description provided for @hangarDamageBurst.
  ///
  /// In en, this message translates to:
  /// **'Burst'**
  String get hangarDamageBurst;

  /// No description provided for @hangarDamageDpsCaption.
  ///
  /// In en, this message translates to:
  /// **'damage per second, every gun'**
  String get hangarDamageDpsCaption;

  /// No description provided for @hangarDamageBurstCaption.
  ///
  /// In en, this message translates to:
  /// **'one volley, every gun'**
  String get hangarDamageBurstCaption;

  /// No description provided for @hangarDamagePilot.
  ///
  /// In en, this message translates to:
  /// **'Pilot guns'**
  String get hangarDamagePilot;

  /// The crew's turret guns, the ones the pilot can't slave.
  ///
  /// In en, this message translates to:
  /// **'Turrets'**
  String get hangarDamageTurrets;

  /// No description provided for @hangarDamageShare.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of the guns'**
  String hangarDamageShare(String percent);

  /// No description provided for @hangarDamageSustained.
  ///
  /// In en, this message translates to:
  /// **'{share} · {sustained} sustained'**
  String hangarDamageSustained(String share, String sustained);

  /// No description provided for @hangarDamageMissiles.
  ///
  /// In en, this message translates to:
  /// **'Missiles'**
  String get hangarDamageMissiles;

  /// No description provided for @hangarDamageMissilesSub.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 missile} other{{count} missiles}}, all at once'**
  String hangarDamageMissilesSub(int count);

  /// No description provided for @hangarDamageBombs.
  ///
  /// In en, this message translates to:
  /// **'Bombs'**
  String get hangarDamageBombs;

  /// No description provided for @hangarDamageBombsSub.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 bomb} other{{count} bombs}}, all at once'**
  String hangarDamageBombsSub(int count);

  /// No description provided for @hangarRegen.
  ///
  /// In en, this message translates to:
  /// **'{regen}/s regen'**
  String hangarRegen(String regen);

  /// Shield stat in quantum travel, when the shields are off.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get hangarShieldsOff;

  /// No description provided for @hangarShieldsOffSub.
  ///
  /// In en, this message translates to:
  /// **'in quantum travel'**
  String get hangarShieldsOffSub;

  /// No description provided for @hangarQuantumSpool.
  ///
  /// In en, this message translates to:
  /// **'spools in {seconds} s'**
  String hangarQuantumSpool(String seconds);

  /// Heading of the card with what the ship adds up to with its parts, pips and mode.
  ///
  /// In en, this message translates to:
  /// **'As fitted'**
  String get hangarReadoutTitle;

  /// Cross-section signature.
  ///
  /// In en, this message translates to:
  /// **'CS'**
  String get hangarStatCs;

  /// How far the radar's aim assist reaches.
  ///
  /// In en, this message translates to:
  /// **'Aim assist'**
  String get hangarStatAimAssist;

  /// No description provided for @hangarSigEm.
  ///
  /// In en, this message translates to:
  /// **'electromagnetic'**
  String get hangarSigEm;

  /// No description provided for @hangarSigIr.
  ///
  /// In en, this message translates to:
  /// **'infrared'**
  String get hangarSigIr;

  /// No description provided for @hangarSigCs.
  ///
  /// In en, this message translates to:
  /// **'cross-section'**
  String get hangarSigCs;

  /// No description provided for @hangarAimAssistFrom.
  ///
  /// In en, this message translates to:
  /// **'from {min} m'**
  String hangarAimAssistFrom(String min);

  /// No description provided for @hangarQualityTitle.
  ///
  /// In en, this message translates to:
  /// **'Quality · {part}'**
  String hangarQualityTitle(String part);

  /// Chip on a crafted part: its crafting quality (1-1000).
  ///
  /// In en, this message translates to:
  /// **'Q {quality}'**
  String hangarQualityShort(int quality);

  /// Tag in the part picker: a blueprint makes this part, so its quality can be set.
  ///
  /// In en, this message translates to:
  /// **'CRAFTABLE'**
  String get hangarCraftable;

  /// No description provided for @hangarCraftableOnly.
  ///
  /// In en, this message translates to:
  /// **'Craftable only'**
  String get hangarCraftableOnly;

  /// Chip on a craftable part the pilot bought: store quality.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get hangarQualityStock;

  /// No description provided for @hangarQualityCrafted.
  ///
  /// In en, this message translates to:
  /// **'Crafted'**
  String get hangarQualityCrafted;

  /// No description provided for @hangarQualityCraftedHint.
  ///
  /// In en, this message translates to:
  /// **'Its stats follow the quality of the materials it was made from.'**
  String get hangarQualityCraftedHint;

  /// No description provided for @hangarQualityBoughtHint.
  ///
  /// In en, this message translates to:
  /// **'Bought from a store: stock stats.'**
  String get hangarQualityBoughtHint;

  /// No description provided for @hangarQualitySave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get hangarQualitySave;

  /// No description provided for @hangarQualityDamage.
  ///
  /// In en, this message translates to:
  /// **'Damage'**
  String get hangarQualityDamage;

  /// No description provided for @hangarQualityCoolant.
  ///
  /// In en, this message translates to:
  /// **'Coolant rating'**
  String get hangarQualityCoolant;

  /// No description provided for @hangarQualityPower.
  ///
  /// In en, this message translates to:
  /// **'Power output'**
  String get hangarQualityPower;

  /// No description provided for @hangarQualityShield.
  ///
  /// In en, this message translates to:
  /// **'Shield strength'**
  String get hangarQualityShield;

  /// No description provided for @hangarQualityAimMax.
  ///
  /// In en, this message translates to:
  /// **'Aim assist reach'**
  String get hangarQualityAimMax;

  /// No description provided for @hangarQualityAimMin.
  ///
  /// In en, this message translates to:
  /// **'Aim assist start'**
  String get hangarQualityAimMin;

  /// No description provided for @hangarQualityIntegrity.
  ///
  /// In en, this message translates to:
  /// **'Integrity'**
  String get hangarQualityIntegrity;

  /// No description provided for @hangarQualityQuantumSpeed.
  ///
  /// In en, this message translates to:
  /// **'Quantum speed'**
  String get hangarQualityQuantumSpeed;

  /// No description provided for @hangarQualityQuantumFuel.
  ///
  /// In en, this message translates to:
  /// **'Quantum fuel use'**
  String get hangarQualityQuantumFuel;

  /// No description provided for @hangarQualityTractorReach.
  ///
  /// In en, this message translates to:
  /// **'Tractor reach'**
  String get hangarQualityTractorReach;

  /// No description provided for @hangarQualityTractorFullStrength.
  ///
  /// In en, this message translates to:
  /// **'Tractor full-strength reach'**
  String get hangarQualityTractorFullStrength;

  /// No description provided for @hangarQualityTractorForce.
  ///
  /// In en, this message translates to:
  /// **'Tractor force'**
  String get hangarQualityTractorForce;

  /// No description provided for @hangarQualityTractorVolume.
  ///
  /// In en, this message translates to:
  /// **'Tractor max volume'**
  String get hangarQualityTractorVolume;

  /// No description provided for @hangarQualityScrapeEfficiency.
  ///
  /// In en, this message translates to:
  /// **'Scraping efficiency'**
  String get hangarQualityScrapeEfficiency;

  /// No description provided for @hangarQualityScrapeRadius.
  ///
  /// In en, this message translates to:
  /// **'Scraping radius'**
  String get hangarQualityScrapeRadius;

  /// No description provided for @hangarQualityScrapeSpeed.
  ///
  /// In en, this message translates to:
  /// **'Scraping speed'**
  String get hangarQualityScrapeSpeed;

  /// Under a stat the corpus doesn't hold yet.
  ///
  /// In en, this message translates to:
  /// **'not in the data yet'**
  String get hangarNotInData;

  /// No description provided for @hangarCoolingOk.
  ///
  /// In en, this message translates to:
  /// **'keeping up'**
  String get hangarCoolingOk;

  /// No description provided for @hangarCoolingOver.
  ///
  /// In en, this message translates to:
  /// **'overheating'**
  String get hangarCoolingOver;

  /// Every cooler switched off: the heat is shown against what they make with every pip on.
  ///
  /// In en, this message translates to:
  /// **'coolers off'**
  String get hangarCoolersOff;

  /// No description provided for @hangarPips.
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get hangarPips;

  /// The flight controller's power column: the game calls this draw thrusters.
  ///
  /// In en, this message translates to:
  /// **'Thrusters'**
  String get hangarPipThrusters;

  /// A power pip column whose part the pilot switched off.
  ///
  /// In en, this message translates to:
  /// **'OFF'**
  String get hangarPipOff;

  /// Button: forget the pips set by hand and share the plant's output out again.
  ///
  /// In en, this message translates to:
  /// **'Rebalance'**
  String get hangarPipsReset;

  /// No description provided for @hangarPowerFree.
  ///
  /// In en, this message translates to:
  /// **'{amount} free'**
  String hangarPowerFree(String amount);

  /// No description provided for @hangarPowerAllUsed.
  ///
  /// In en, this message translates to:
  /// **'all in use'**
  String get hangarPowerAllUsed;

  /// No description provided for @hangarShortBy.
  ///
  /// In en, this message translates to:
  /// **'{amount} short'**
  String hangarShortBy(String amount);

  /// No description provided for @hangarNoPowerLeft.
  ///
  /// In en, this message translates to:
  /// **'The plant makes {total} segments and all are in use: take a pip off something first.'**
  String hangarNoPowerLeft(String total);

  /// The guns' shared power pool, one pip column.
  ///
  /// In en, this message translates to:
  /// **'Weapons'**
  String get hangarWeaponsPool;

  /// No description provided for @hangarOverPower.
  ///
  /// In en, this message translates to:
  /// **'The parts need {amount} segments more than the plant makes, even at their least.'**
  String hangarOverPower(String amount);

  /// Under a gun held by a mount: a mount takes one gun size.
  ///
  /// In en, this message translates to:
  /// **'Takes S{size} guns only'**
  String hangarTakesOnly(int size);

  /// No description provided for @hangarGroupWeapons.
  ///
  /// In en, this message translates to:
  /// **'Weapons'**
  String get hangarGroupWeapons;

  /// No description provided for @hangarGroupTurrets.
  ///
  /// In en, this message translates to:
  /// **'Turrets'**
  String get hangarGroupTurrets;

  /// No description provided for @hangarGroupMissiles.
  ///
  /// In en, this message translates to:
  /// **'Missiles and bombs'**
  String get hangarGroupMissiles;

  /// No description provided for @hangarGroupShields.
  ///
  /// In en, this message translates to:
  /// **'Shields'**
  String get hangarGroupShields;

  /// No description provided for @hangarGroupPower.
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get hangarGroupPower;

  /// No description provided for @hangarGroupCoolers.
  ///
  /// In en, this message translates to:
  /// **'Coolers'**
  String get hangarGroupCoolers;

  /// No description provided for @hangarGroupQuantum.
  ///
  /// In en, this message translates to:
  /// **'Quantum'**
  String get hangarGroupQuantum;

  /// No description provided for @hangarGroupRadar.
  ///
  /// In en, this message translates to:
  /// **'Radar'**
  String get hangarGroupRadar;

  /// No description provided for @hangarGroupUtility.
  ///
  /// In en, this message translates to:
  /// **'Mining, salvage and tractor'**
  String get hangarGroupUtility;

  /// No description provided for @hangarGroupDefense.
  ///
  /// In en, this message translates to:
  /// **'Countermeasures and EMP'**
  String get hangarGroupDefense;

  /// No description provided for @hangarGroupOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get hangarGroupOther;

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
  /// **'Pen {number}'**
  String loadoutSlotOxyPen(int number);

  /// No description provided for @loadoutSlotUtility.
  ///
  /// In en, this message translates to:
  /// **'Utility {number}'**
  String loadoutSlotUtility(int number);

  /// On the backpack slot when nothing worn can carry one (no core, and the undersuit has no backpack mount).
  ///
  /// In en, this message translates to:
  /// **'Needs a core'**
  String get loadoutSlotNeedsCore;

  /// On an armor slot the worn undersuit covers itself (a full suit's arms and legs).
  ///
  /// In en, this message translates to:
  /// **'Part of the suit'**
  String get loadoutSlotPartOfSuit;

  /// The second utility clip, where the game puts the knife.
  ///
  /// In en, this message translates to:
  /// **'Melee'**
  String get loadoutSlotMelee;

  /// No description provided for @loadoutSlotGadget.
  ///
  /// In en, this message translates to:
  /// **'Gadget {number}'**
  String loadoutSlotGadget(int number);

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

  /// Belt group: spare magazine pouches.
  ///
  /// In en, this message translates to:
  /// **'Magazines'**
  String get loadoutBeltMagazines;

  /// Belt group: utility and gadget slots (multi-tool, tractor beam...).
  ///
  /// In en, this message translates to:
  /// **'Utility'**
  String get loadoutBeltUtility;

  /// Belt group: grenade slots.
  ///
  /// In en, this message translates to:
  /// **'Throwables'**
  String get loadoutBeltThrowables;

  /// Belt group: med pen and oxygen pen slots.
  ///
  /// In en, this message translates to:
  /// **'Medical'**
  String get loadoutBeltMedical;

  /// Game configuration section: how A.V.A words her own replies.
  ///
  /// In en, this message translates to:
  /// **'Persona'**
  String get personaSectionLabel;

  /// No description provided for @personaTitle.
  ///
  /// In en, this message translates to:
  /// **'Give A.V.A a personality'**
  String get personaTitle;

  /// No description provided for @personaSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Changes how she words her replies, spoken and written: confirmations, small talk and warnings. Facts in answers are never changed. Off, she keeps her plain wording.'**
  String get personaSubtitle;

  /// No description provided for @personaWhich.
  ///
  /// In en, this message translates to:
  /// **'Personality'**
  String get personaWhich;

  /// No description provided for @personaAddressTitle.
  ///
  /// In en, this message translates to:
  /// **'Call me by a name now and then'**
  String get personaAddressTitle;

  /// No description provided for @personaAddressSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Used in about one reply in four, never twice in a row.'**
  String get personaAddressSubtitle;

  /// No description provided for @personaAddressName.
  ///
  /// In en, this message translates to:
  /// **'What to call you'**
  String get personaAddressName;

  /// No description provided for @personaAddressSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get personaAddressSave;

  /// No description provided for @personaHear.
  ///
  /// In en, this message translates to:
  /// **'Hear a few lines'**
  String get personaHear;

  /// No description provided for @personaHearing.
  ///
  /// In en, this message translates to:
  /// **'Say it again'**
  String get personaHearing;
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
