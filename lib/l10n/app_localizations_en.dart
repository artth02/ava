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
  String get commandStatusFailed => 'Not run';

  @override
  String get commandStatusIgnored => 'Ignored';

  @override
  String get keyHoldTag => 'Hold';

  @override
  String get commandNotPressed => 'not pressed';

  @override
  String get assistantSection => 'Assistant';

  @override
  String get chatVoiceInput => 'Spoken';

  @override
  String get chatTypedInput => 'Typed';

  @override
  String dockNotSent(String command) {
    return '$command: not sent, the game isn\'t in front.';
  }

  @override
  String get chatNeedsCallWord =>
      'Lore is off, so I only take commands. Start with a call word, like \"AVA, landing gear down\".';

  @override
  String get chatLoreOff => 'Lore is off, so I can\'t answer questions.';

  @override
  String get chatLoreTurnOn => 'Turn on';

  @override
  String get chatGameDataMissing =>
      'I don\'t have the game data yet, so I can\'t answer questions.';

  @override
  String get chatGameDataGet => 'Get the game data';

  @override
  String chatGameDataFailed(String problem) {
    return 'I don\'t have the game data yet. I couldn\'t get it: $problem.';
  }

  @override
  String get chatGameDataRetry => 'Try again';

  @override
  String get chatGameDataChecking => 'Looking for the game data…';

  @override
  String chatGameDataDownloading(String received, String total) {
    return 'Getting the game data: $received of $total MB. I\'ll answer as soon as it\'s in.';
  }

  @override
  String get chatGameDataReady => 'I can answer questions now. Ask me again.';

  @override
  String get chatGameDataIn => 'I have the game data now.';

  @override
  String chatGameDataUpdated(String version) {
    return 'Game data updated to $version.';
  }

  @override
  String chatGameDataUpdatedWith(String version, String added) {
    return 'Game data updated to $version: $added.';
  }

  @override
  String chatNewShips(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new ships',
      one: '1 new ship',
    );
    return '$_temp0';
  }

  @override
  String chatNewItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new items',
      one: '1 new item',
    );
    return '$_temp0';
  }

  @override
  String chatNewBlueprints(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new blueprints',
      one: '1 new blueprint',
    );
    return '$_temp0';
  }

  @override
  String get chatGameDataNeedsApp =>
      'The game data needs a newer A.V.A. Update A.V.A first.';

  @override
  String get chatUndo => 'Undo';

  @override
  String get chatUndone => 'Undone';

  @override
  String get replyStop => 'Stop reading';

  @override
  String get replyPlay => 'Play reply';

  @override
  String chatStillWaiting(String prompt) {
    return 'I still need an answer to my question. $prompt';
  }

  @override
  String get chatIgnoredNoCommands =>
      'No commands are turned on. Turn them on under Keybinds in the game\'s configuration.';

  @override
  String get appTagline => 'Advanced Voice Assistant';

  @override
  String get configurationTitle => 'Configuration';

  @override
  String gameDetected(String game) {
    return '$game is running';
  }

  @override
  String gameNotDetected(String game) {
    return '$game is not running';
  }

  @override
  String get logsDetails => 'Details';

  @override
  String get detailsKindCommand => 'Command';

  @override
  String get detailsKindQuestion => 'Question';

  @override
  String get detailsHowItRan => 'How it ran';

  @override
  String get logsFilterAll => 'All';

  @override
  String get logsFilterCommands => 'Commands';

  @override
  String get logsFilterQuestions => 'Questions';

  @override
  String get logsFilterErrors => 'Errors';

  @override
  String get logsSearch => 'Search…';

  @override
  String get loreHowAnswered => 'How it was answered';

  @override
  String get traceTotal => 'Total';

  @override
  String get traceHide => 'Hide';

  @override
  String get commandLaneTitle => 'Commands';

  @override
  String get commandLaneEmpty => 'The commands you give show here.';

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
  String get gameRunning => 'Running';

  @override
  String get gameNotRunning => 'Not running';

  @override
  String get flyoutOn => 'On';

  @override
  String get flyoutOff => 'Off';

  @override
  String flyoutKeybindsOn(int count) {
    return '$count on';
  }

  @override
  String get flyoutLiveWaiting => 'Waiting for the game';

  @override
  String get flyoutLiveNeedsPassphrase => 'Needs a passphrase';

  @override
  String get flyoutLiveRefused => 'Passphrase refused';

  @override
  String get flyoutLiveProblem => 'Not answering';

  @override
  String get flyoutAllConfiguration => 'All configuration';

  @override
  String get micOff => 'Mic off';

  @override
  String get micOffHint => 'Click the mic to listen';

  @override
  String get micStarting => 'Starting…';

  @override
  String get voiceTurnOn => 'Turn listening on';

  @override
  String get voiceTurnOff => 'Turn listening off';

  @override
  String get voiceAllReady => 'All systems ready';

  @override
  String get voiceBasicMatching => 'Basic command matching';

  @override
  String get voiceCantHear => 'Can\'t hear you yet';

  @override
  String get voiceMicBlocked =>
      'The microphone is blocked. Allow it in your system settings.';

  @override
  String get voiceNoMic => 'No microphone found';

  @override
  String get voiceNoSpeechModel => 'The speech model isn\'t installed';

  @override
  String get voiceTryAgain => 'Try again';

  @override
  String get voiceFix => 'Fix';

  @override
  String get micIdle => 'Mic idle';

  @override
  String micHoldToTalk(String key) {
    return 'Hold $key to talk';
  }

  @override
  String get micListening => 'Listening';

  @override
  String get searchBindingsHint => 'Filter bindings…';

  @override
  String get devQueryHint => 'Ask about ships, items, places…';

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
  String get statusChecking => 'checking…';

  @override
  String get settingsTtsEngine => 'TTS engine';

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
      'A.V.A says its confirmations and answers aloud';

  @override
  String get settingsBargeIn => 'Talk over replies';

  @override
  String get settingsBargeInHint =>
      'Speak while A.V.A is talking to cut it off · best with a headset; on speakers, speak up';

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
  String get voiceHear => 'Hear';

  @override
  String get voiceChange => 'Change';

  @override
  String get voiceFineTune => 'Fine-tune volume, speed and pitch';

  @override
  String get voiceAdjust => 'Adjust';

  @override
  String get voiceReady => 'ready';

  @override
  String get voiceNeedsModel => 'not downloaded';

  @override
  String get voiceEngineOnline => 'online';

  @override
  String get voiceEngineOffline => 'offline';

  @override
  String get micHearing => 'Hearing…';

  @override
  String get micTranscribing => 'Transcribing…';

  @override
  String get settingsMicLevelHint =>
      'Speak normally · bars must cross the line to trigger listening.';

  @override
  String get settingsMicLevelError => 'Couldn\'t open this microphone.';

  @override
  String settingsMicLevelHold(String key) {
    return 'Hold $key and talk to see your voice.';
  }

  @override
  String get settingsMicLevelWaiting => 'Starts once listening is running.';

  @override
  String get settingsContinuousListening => 'Listening';

  @override
  String get settingsContinuousListeningHint =>
      'A.V.A hears you through the microphone';

  @override
  String get listenPushToTalk => 'Push to talk';

  @override
  String get listenPushToTalkHint => 'Only while you hold a key';

  @override
  String get listenAlwaysOn => 'Always on';

  @override
  String get listenAlwaysOnHint => 'Hands free, say “AVA” first';

  @override
  String get talkKeyTitle => 'Hold to talk';

  @override
  String get talkKeyHint => 'No need to say “AVA” while you hold it';

  @override
  String get talkKeyHeldTitle => 'Listening…';

  @override
  String get talkKeyHeldHint => 'Let go when you finish';

  @override
  String get talkKeyPressCap => 'Press a key';

  @override
  String get talkKeyPressTitle => 'Press the key you want';

  @override
  String get talkKeyPressHint =>
      'A mouse side button works too. Esc keeps the current one';

  @override
  String get talkKeyCancel => 'Cancel';

  @override
  String talkKeyConflict(String names, int more) {
    String _temp0 = intl.Intl.pluralLogic(
      more,
      locale: localeName,
      other: ' and $more more',
      zero: '',
    );
    return 'Your keybindings use this key too: $names$_temp0. The game will react while you talk.';
  }

  @override
  String get settingsSpeechProcessing => 'Speech processing';

  @override
  String get settingsVoiceInteraction => 'Voice interaction';

  @override
  String get sttModelFast => 'Whisper Tiny · near-instant';

  @override
  String get sttModelStandard => 'Whisper Standard · best on clean speech';

  @override
  String get sttModelAccurate => 'Whisper Accurate · slower';

  @override
  String get sttModelMoonshine => 'Sherpa Moonshine · fastest';

  @override
  String get sttModelTransducer =>
      'Sherpa Zipformer · recommended for commands';

  @override
  String get settingsSttDelay => 'End-of-speech delay';

  @override
  String get settingsSttMissing =>
      'The speech engine could not start (see Logs). Voice commands stay off; the command field still works.';

  @override
  String settingsSttModelMissing(String model, String size) {
    return '$model is not downloaded yet ($size). Voice commands stay off until it is; the command field still works.';
  }

  @override
  String get settingsIntentModel => 'Command understanding';

  @override
  String get settingsIntentModelHint =>
      'Understands phrasing beyond exact keywords. Falls back to keyword matching until installed.';

  @override
  String get installDownloadAction => 'Download';

  @override
  String get loreSectionLabel => 'Lore';

  @override
  String get liveDataLabel => 'Live data';

  @override
  String get liveUndersuit => 'Undersuit';

  @override
  String get liveHelmet => 'Helmet';

  @override
  String get liveCore => 'Core';

  @override
  String get liveArms => 'Arms';

  @override
  String get liveLegs => 'Legs';

  @override
  String get liveBackpack => 'Backpack';

  @override
  String get liveNotWorn => 'Not worn';

  @override
  String liveOtherVariant(String name) {
    return '$name (new variant)';
  }

  @override
  String get liveSection => 'Live';

  @override
  String get liveOff =>
      'Turn on Live data in the game\'s configuration (the cog beside Star Citizen) and save the passphrase.';

  @override
  String get liveNoShip => 'Not in a ship';

  @override
  String get livePoweredOffHint => 'Power it on to read shields and fuel.';

  @override
  String get liveLanded => 'Landed';

  @override
  String get liveFlying => 'Flying';

  @override
  String get liveGearUp => 'Gear up';

  @override
  String get liveGearDown => 'Gear down';

  @override
  String get liveGearLowering => 'Gear coming down';

  @override
  String get liveGearRaising => 'Gear going up';

  @override
  String get liveDoorsOpen => 'Doors open';

  @override
  String get liveDoorsClosed => 'Doors closed';

  @override
  String get liveDoorsLocked => 'Locked';

  @override
  String get liveLightsOn => 'Lights on';

  @override
  String get liveWarnMissile => 'Missile';

  @override
  String get liveWarnFire => 'Incoming fire';

  @override
  String get liveWarnProximity => 'Proximity';

  @override
  String get liveWarnShields => 'Shields';

  @override
  String get liveWarnPower => 'Power';

  @override
  String get liveWarnWeapons => 'Weapons';

  @override
  String get liveWarnThrusters => 'Thrusters';

  @override
  String get liveWarnCooling => 'Cooling';

  @override
  String get liveWarnQuantum => 'Quantum drive';

  @override
  String get liveWarnRadar => 'Radar';

  @override
  String get liveShip => 'Ship';

  @override
  String liveLastShip(String name, int minutes) {
    return '$name · seen $minutes min ago';
  }

  @override
  String liveLastShipNow(String name) {
    return '$name · seen just now';
  }

  @override
  String get liveHull => 'Hull';

  @override
  String get liveShields => 'Shields';

  @override
  String get liveHydrogen => 'Hydrogen';

  @override
  String get liveQuantumFuel => 'Quantum fuel';

  @override
  String liveOf(int ready, int total) {
    return '$ready of $total';
  }

  @override
  String get livePlace => 'Place';

  @override
  String get liveZone => 'Zone';

  @override
  String get liveArmistice => 'Armistice';

  @override
  String get liveAir => 'Air';

  @override
  String get liveBreathable => 'Breathable';

  @override
  String get liveNotBreathable => 'Not breathable';

  @override
  String get livePressure => 'Pressure';

  @override
  String get liveGravity => 'Gravity';

  @override
  String get liveRadiation => 'Radiation';

  @override
  String get liveYou => 'Self';

  @override
  String get liveHealth => 'Health';

  @override
  String get liveOxygen => 'Oxygen';

  @override
  String get liveHunger => 'Hunger';

  @override
  String get liveThirst => 'Thirst';

  @override
  String get livePosture => 'Position';

  @override
  String get liveOnFoot => 'On foot';

  @override
  String get liveEva => 'EVA';

  @override
  String get liveSeated => 'Seated';

  @override
  String get livePilotSeat => 'Pilot seat';

  @override
  String get liveGunnerSeat => 'Gunner seat';

  @override
  String get liveQuantumDrive => 'Quantum drive';

  @override
  String get liveQuantumOff => 'Off';

  @override
  String get liveQuantumIdle => 'Ready';

  @override
  String get liveQuantumAligning => 'Aligning';

  @override
  String get liveQuantumTravelling => 'Travelling';

  @override
  String get liveQuantumCooldown => 'Cooling down';

  @override
  String get liveDestination => 'Destination';

  @override
  String get liveArrivesIn => 'Arrives in';

  @override
  String get livePillQuantum => 'Quantum travel';

  @override
  String get livePillInShip => 'In ship';

  @override
  String get liveOutside => 'Outside';

  @override
  String get liveAlertNoAir => 'No breathable air';

  @override
  String get liveAlertCold => 'Colder than your suit\'s rating';

  @override
  String get liveAlertHot => 'Hotter than your suit\'s rating';

  @override
  String get liveAlertOxygen => 'Oxygen low';

  @override
  String get liveAlertHealth => 'Health low';

  @override
  String get liveAlertRefuel => 'Refuel before you leave';

  @override
  String liveQuantumTo(String place) {
    return 'Quantum travel to $place';
  }

  @override
  String get liveNoContract => 'No contract tracked';

  @override
  String liveMinutesLeft(int minutes) {
    return '$minutes min left';
  }

  @override
  String get liveShieldsOff => 'off';

  @override
  String get liveFacesLabel => 'Faces';

  @override
  String get liveWeapons => 'Weapons';

  @override
  String get liveFlares => 'Flares';

  @override
  String get liveNoise => 'Noise';

  @override
  String get liveStatus => 'Status';

  @override
  String get liveSurroundings => 'Surroundings';

  @override
  String get liveOutsideTemp => 'outside';

  @override
  String liveSuitRange(int min, int max) {
    return 'suit $min to $max';
  }

  @override
  String get liveSuit => 'Suit';

  @override
  String liveSuitTorso(int percent) {
    return 'torso protection $percent%';
  }

  @override
  String liveSuitRadiation(int capacity) {
    final intl.NumberFormat capacityNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String capacityString = capacityNumberFormat.format(capacity);

    return 'radiation capacity $capacityString';
  }

  @override
  String get liveDataTitle => 'Read from the running game';

  @override
  String get liveDataSubtitle =>
      'Your ship and where you are, and your armor from the game\'s log. Read on this PC only, never saved or sent.';

  @override
  String get liveDataStep1 =>
      'In the game, open Options > Comms, FOIP, VR & Head Tracking';

  @override
  String get liveDataStep2 => 'Turn on Game Telemetry';

  @override
  String get liveDataStep3 => 'Copy the passphrase and paste it here';

  @override
  String get liveDataSavedOnPc => 'Passphrase saved on this PC';

  @override
  String get liveDataChange => 'Change';

  @override
  String get liveDataCancel => 'Cancel';

  @override
  String get liveDataShow => 'Show';

  @override
  String get liveDataHide => 'Hide';

  @override
  String get liveWarningsTitle => 'Spoken warnings';

  @override
  String get liveWarningsSubtitle =>
      'A.V.A speaks up on her own. Each one also shows in the chat.';

  @override
  String get liveWarningsSample => 'Hear a sample';

  @override
  String get liveWarningsHear => 'Hear this warning';

  @override
  String get liveKindDestination => 'Where you are headed';

  @override
  String get liveKindTrip => 'Quantum trip time and arrival';

  @override
  String liveWarningsExample(String line) {
    return 'Example: $line';
  }

  @override
  String get liveWarningsUrgent => 'urgent';

  @override
  String liveWarningsCount(int on, int total) {
    return '$on of $total warnings on';
  }

  @override
  String liveWarningsGroupCount(int on, int total) {
    return '$on of $total on';
  }

  @override
  String liveWarningsOff(String name) {
    return '$name off';
  }

  @override
  String get liveWarningsReset => 'Reset to default';

  @override
  String get liveKindTakingFire => 'Taking fire';

  @override
  String get liveKindCountermeasures => 'Flares and noise';

  @override
  String get liveKindFuel => 'Fuel';

  @override
  String get liveKindSystemFaults => 'System faults';

  @override
  String get liveKindNoAir => 'No air';

  @override
  String get liveKindNeeds => 'Hunger and thirst';

  @override
  String get liveKindCrimeStat => 'CrimeStat';

  @override
  String get liveKindWeather => 'Armor and weather';

  @override
  String get liveDataPassphrase => 'Passphrase';

  @override
  String get liveDataSave => 'Save';

  @override
  String get liveDataGameNotRunning => 'Star Citizen isn\'t running.';

  @override
  String get liveDataPassphraseNeeded =>
      'Save the game\'s passphrase to connect.';

  @override
  String get liveDataConnecting => 'Connecting…';

  @override
  String get liveDataConnected => 'Connected';

  @override
  String get liveDataFrozen => 'The game stopped sending. Trying again…';

  @override
  String get liveDataRefused =>
      'The game refused the passphrase. Copy it again from the game\'s options.';

  @override
  String get liveDataNotOffered =>
      'No answer from the game. Check that Game Telemetry is on. Trying again…';

  @override
  String get loreEnabledTitle => 'Ask about the universe';

  @override
  String get loreEnabledSubtitle =>
      'Ships, weapons, where to buy. Answers come only from the game data.';

  @override
  String get loreTryAsking => 'Try asking';

  @override
  String get loreExampleMine => 'Where can I mine iron?';

  @override
  String get loreExampleFighter => 'What\'s the fastest light fighter?';

  @override
  String get loreExampleSpeed => 'What\'s the Gladius\'s top speed?';

  @override
  String get loreDataName => 'Game data';

  @override
  String loreDataTitle(String version) {
    return 'Game data for Star Citizen $version';
  }

  @override
  String loreDataEntries(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString entries';
  }

  @override
  String get loreDataUpToDate => 'Up to date';

  @override
  String get loreDataUpdated => 'Updated';

  @override
  String get loreDataRestored => 'Previous version restored';

  @override
  String get loreDataMissing => 'No game data yet';

  @override
  String get loreDataMissingHint => 'Press Check now to download it.';

  @override
  String get loreDataOutdated =>
      'The game data is from a different A.V.A version';

  @override
  String get loreDataOutdatedHint =>
      'It can\'t be used. Press Check now to get a matching one.';

  @override
  String get loreAutoUpdateTitle => 'Keep game data up to date';

  @override
  String get loreAutoUpdateSubtitle =>
      'Gets new game versions and prices from A.V.A\'s site on its own. Nothing about you is sent.';

  @override
  String get lorePricesToday => 'Prices from today';

  @override
  String get lorePricesYesterday => 'Prices from yesterday';

  @override
  String lorePricesDaysAgo(int days) {
    return 'Prices from $days days ago';
  }

  @override
  String loreDataChecked(String ago) {
    return 'checked $ago';
  }

  @override
  String get agoJustNow => 'just now';

  @override
  String agoMinutes(int count) {
    return '$count min ago';
  }

  @override
  String agoHours(int count) {
    return '$count h ago';
  }

  @override
  String agoDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get loreUpdatePrices => 'Newer prices are available';

  @override
  String get loreUpdateDownloadingPrices => 'Downloading newer prices';

  @override
  String get loreUpdateSwitching => 'Switching to the new data…';

  @override
  String get loreUpdateCheck => 'Check now';

  @override
  String get loreUpdateChecking => 'Checking for updates…';

  @override
  String loreUpdateAvailable(String version) {
    return 'Star Citizen $version data is available';
  }

  @override
  String loreUpdateCorrected(String version) {
    return 'Newer data for Star Citizen $version is available';
  }

  @override
  String loreUpdateYouHave(String version) {
    return 'You have $version';
  }

  @override
  String loreUpdateSize(String size) {
    return '$size MB download';
  }

  @override
  String get loreUpdateInstall => 'Download';

  @override
  String get loreUpdateNeedsApp => 'Newer game data needs a newer A.V.A';

  @override
  String loreUpdateNeedsAppHint(String version) {
    return 'It is for Star Citizen $version. Update A.V.A first.';
  }

  @override
  String loreUpdateDownloading(String version) {
    return 'Downloading Star Citizen $version data';
  }

  @override
  String get loreUpdateFailed => 'Couldn\'t update';

  @override
  String get loreUpdateRestore => 'Restore previous version';

  @override
  String get loreUpdateMore => 'More';

  @override
  String loreWaitingFor(String facet, String options) {
    return 'Waiting for: $facet ($options)';
  }

  @override
  String get loreWaitingForLocation =>
      'Waiting for your location: name a planet, moon or station';

  @override
  String get loreCancelAction => 'Cancel';

  @override
  String get loreTraceModePolished => 'LLM polish';

  @override
  String get loreTraceDraft => 'DRAFT BEFORE POLISH';

  @override
  String get loreTraceModeTemplate => 'Template';

  @override
  String get loreTraceUnderstood => 'Understood as';

  @override
  String get loreTraceOutcomeAnswered => 'Answered';

  @override
  String get loreTraceOutcomeAsked => 'Asked a clarifying question';

  @override
  String get loreTraceOutcomeTaught => 'Explained the facet';

  @override
  String get loreTraceOutcomeNotFound => 'Not found in the corpus';

  @override
  String get loreTraceOutcomeCancelled => 'Cancelled';

  @override
  String get loreTraceOutcomeExpired => 'Expired';

  @override
  String get loreTraceOutcomeNoted => 'Noted';

  @override
  String get loreTraceSources => 'Sources';

  @override
  String get loreTraceUsedFacts => 'Facts used';

  @override
  String get loreTraceStageSkipped => 'skipped';

  @override
  String loreLatencyMs(int ms) {
    return '$ms ms';
  }

  @override
  String get hangarTab => 'Hangar';

  @override
  String get hangarTabShips => 'Ships';

  @override
  String get hangarTabCargo => 'Cargo';

  @override
  String get hangarTabItems => 'Items';

  @override
  String get hangarTabBlueprints => 'Blueprints';

  @override
  String get hangarTabHistory => 'History';

  @override
  String get hangarNoCorpus =>
      'The Hangar needs the universe data. Check Configuration, Lore.';

  @override
  String get hangarSearchHint => 'Search by name';

  @override
  String get hangarAdd => 'Add';

  @override
  String get hangarAddShip => 'Add a ship';

  @override
  String get hangarAddCargo => 'Add cargo';

  @override
  String get hangarAddItem => 'Add an item';

  @override
  String get hangarAddBlueprint => 'Add a blueprint';

  @override
  String get hangarRemove => 'Remove';

  @override
  String get hangarNoShips =>
      'No ships yet. Add one here, or tell A.V.A \"I bought a Gladius\".';

  @override
  String get hangarNoCargo =>
      'No cargo yet. Add some here, or tell A.V.A \"I mined 32 SCU of Iron\".';

  @override
  String get hangarNoItems =>
      'No items yet. Add one here, or tell A.V.A \"I got a Medical Pen\".';

  @override
  String get hangarNoBlueprints =>
      'No blueprints yet. Add one here, or tell A.V.A \"I got the Killshot Rifle blueprint\".';

  @override
  String get hangarNoHistory => 'Nothing recorded yet.';

  @override
  String get hangarPickShip => 'Pick a ship to see its loadout.';

  @override
  String get hangarNickname => 'Nickname';

  @override
  String get hangarNicknameAdd => '+ nickname';

  @override
  String get hangarAllPlaces => 'All locations';

  @override
  String get hangarNoPlace => 'No location';

  @override
  String get hangarAddPlace => 'Add a location';

  @override
  String hangarRemovePlace(String name) {
    return 'Remove $name';
  }

  @override
  String hangarPlaceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places',
      one: '1 place',
    );
    return '$_temp0';
  }

  @override
  String hangarItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String hangarNothingHere(String place) {
    return 'Nothing kept at $place yet.';
  }

  @override
  String hangarBlueprintsKnown(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count known',
      one: '1 known',
      zero: 'none known yet',
    );
    return '$_temp0';
  }

  @override
  String hangarHistoryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes, each can be undone',
      one: '1 change, can be undone',
      zero: 'no changes yet',
    );
    return '$_temp0';
  }

  @override
  String hangarShipOf(int index, int count) {
    return '$index of $count';
  }

  @override
  String get hangarStockShip => 'stock';

  @override
  String hangarPartsChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count parts changed',
      one: '1 part changed',
    );
    return '$_temp0';
  }

  @override
  String get hangarSpecCrew => 'Crew';

  @override
  String get hangarSpecCargo => 'Cargo';

  @override
  String get hangarSpecScm => 'SCM';

  @override
  String get hangarSpecHull => 'Hull';

  @override
  String get hangarSpecInsurance => 'Insurance';

  @override
  String get hangarResetStock => 'Reset to stock';

  @override
  String get hangarRemoveShip => 'Remove ship';

  @override
  String get hangarYours => 'YOURS';

  @override
  String get hangarEmptyPort => 'Empty';

  @override
  String get hangarNoLoadout => 'No swappable parts on record for this ship.';

  @override
  String get hangarPickPart => 'Choose a part';

  @override
  String hangarStockOption(String name) {
    return 'Back to stock: $name';
  }

  @override
  String get hangarNoParts => 'Nothing in the data fits this port.';

  @override
  String hangarPrice(String price) {
    return '$price aUEC';
  }

  @override
  String hangarScu(String scu) {
    return '$scu SCU';
  }

  @override
  String hangarSellFor(String value, String where) {
    return 'Best sale: $value aUEC at $where';
  }

  @override
  String get hangarNoBuyer => 'No terminal buys it.';

  @override
  String get hangarAmountScu => 'Amount (SCU)';

  @override
  String get hangarQuantity => 'Quantity';

  @override
  String get hangarAllKinds => 'All';

  @override
  String get hangarOwned => 'OWNED';

  @override
  String get hangarDefaultBlueprint => 'Available from the start.';

  @override
  String get hangarDropsFrom => 'Can drop from';

  @override
  String get hangarNoDrops => 'No mission drops on record.';

  @override
  String get hangarNeeds => 'Needs';

  @override
  String get hangarUndoRefused =>
      'Something changed it since: undo the later change first.';

  @override
  String get hangarSourceVoice => 'said';

  @override
  String get hangarSourceTyped => 'typed';

  @override
  String get hangarSourceManual => 'Hangar';

  @override
  String get hangarModeShields => 'Shields up';

  @override
  String get hangarModeQuantum => 'Quantum travel';

  @override
  String get hangarStatPower => 'Power';

  @override
  String get hangarStatCooling => 'Cooling';

  @override
  String get hangarStatEm => 'EM';

  @override
  String get hangarStatIr => 'IR';

  @override
  String get hangarStatAlpha => 'Alpha';

  @override
  String get hangarStatShields => 'Shields';

  @override
  String get hangarStatQuantum => 'Quantum';

  @override
  String hangarUsedOf(String used, String total) {
    return '$used of $total';
  }

  @override
  String get hangarDamageTitle => 'Damage';

  @override
  String get hangarDamageDps => 'DPS';

  @override
  String get hangarDamageBurst => 'Burst';

  @override
  String get hangarDamageDpsCaption => 'damage per second, every gun';

  @override
  String get hangarDamageBurstCaption => 'one volley, every gun';

  @override
  String get hangarDamagePilot => 'Pilot guns';

  @override
  String get hangarDamageTurrets => 'Turrets';

  @override
  String hangarDamageShare(String percent) {
    return '$percent% of the guns';
  }

  @override
  String hangarDamageSustained(String share, String sustained) {
    return '$share · $sustained sustained';
  }

  @override
  String get hangarDamageMissiles => 'Missiles';

  @override
  String hangarDamageMissilesSub(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count missiles',
      one: '1 missile',
    );
    return '$_temp0, all at once';
  }

  @override
  String get hangarDamageBombs => 'Bombs';

  @override
  String hangarDamageBombsSub(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bombs',
      one: '1 bomb',
    );
    return '$_temp0, all at once';
  }

  @override
  String hangarRegen(String regen) {
    return '$regen/s regen';
  }

  @override
  String get hangarShieldsOff => 'Off';

  @override
  String get hangarShieldsOffSub => 'in quantum travel';

  @override
  String hangarQuantumSpool(String seconds) {
    return 'spools in $seconds s';
  }

  @override
  String get hangarReadoutTitle => 'As fitted';

  @override
  String get hangarStatCs => 'CS';

  @override
  String get hangarStatAimAssist => 'Aim assist';

  @override
  String get hangarSigEm => 'electromagnetic';

  @override
  String get hangarSigIr => 'infrared';

  @override
  String get hangarSigCs => 'cross-section';

  @override
  String hangarAimAssistFrom(String min) {
    return 'from $min m';
  }

  @override
  String hangarQualityTitle(String part) {
    return 'Quality · $part';
  }

  @override
  String hangarQualityShort(int quality) {
    return 'Q $quality';
  }

  @override
  String get hangarCraftable => 'CRAFTABLE';

  @override
  String get hangarCraftableOnly => 'Craftable only';

  @override
  String get hangarQualityStock => 'Stock';

  @override
  String get hangarQualityCrafted => 'Crafted';

  @override
  String get hangarQualityCraftedHint =>
      'Its stats follow the quality of the materials it was made from.';

  @override
  String get hangarQualityBoughtHint => 'Bought from a store: stock stats.';

  @override
  String get hangarQualitySave => 'Save';

  @override
  String get hangarQualityDamage => 'Damage';

  @override
  String get hangarQualityCoolant => 'Coolant rating';

  @override
  String get hangarQualityPower => 'Power output';

  @override
  String get hangarQualityShield => 'Shield strength';

  @override
  String get hangarQualityAimMax => 'Aim assist reach';

  @override
  String get hangarQualityAimMin => 'Aim assist start';

  @override
  String get hangarQualityIntegrity => 'Integrity';

  @override
  String get hangarQualityQuantumSpeed => 'Quantum speed';

  @override
  String get hangarQualityQuantumFuel => 'Quantum fuel use';

  @override
  String get hangarQualityTractorReach => 'Tractor reach';

  @override
  String get hangarQualityTractorFullStrength => 'Tractor full-strength reach';

  @override
  String get hangarQualityTractorForce => 'Tractor force';

  @override
  String get hangarQualityTractorVolume => 'Tractor max volume';

  @override
  String get hangarQualityScrapeEfficiency => 'Scraping efficiency';

  @override
  String get hangarQualityScrapeRadius => 'Scraping radius';

  @override
  String get hangarQualityScrapeSpeed => 'Scraping speed';

  @override
  String get hangarNotInData => 'not in the data yet';

  @override
  String get hangarCoolingOk => 'keeping up';

  @override
  String get hangarCoolingOver => 'overheating';

  @override
  String get hangarCoolersOff => 'coolers off';

  @override
  String get hangarPips => 'Power';

  @override
  String get hangarPipThrusters => 'Thrusters';

  @override
  String get hangarPipOff => 'OFF';

  @override
  String get hangarPipsReset => 'Rebalance';

  @override
  String hangarPowerFree(String amount) {
    return '$amount free';
  }

  @override
  String get hangarPowerAllUsed => 'all in use';

  @override
  String hangarShortBy(String amount) {
    return '$amount short';
  }

  @override
  String hangarNoPowerLeft(String total) {
    return 'The plant makes $total segments and all are in use: take a pip off something first.';
  }

  @override
  String get hangarWeaponsPool => 'Weapons';

  @override
  String hangarOverPower(String amount) {
    return 'The parts need $amount segments more than the plant makes, even at their least.';
  }

  @override
  String hangarTakesOnly(int size) {
    return 'Takes S$size guns only';
  }

  @override
  String get hangarGroupWeapons => 'Weapons';

  @override
  String get hangarGroupTurrets => 'Turrets';

  @override
  String get hangarGroupMissiles => 'Missiles and bombs';

  @override
  String get hangarGroupShields => 'Shields';

  @override
  String get hangarGroupPower => 'Power';

  @override
  String get hangarGroupCoolers => 'Coolers';

  @override
  String get hangarGroupQuantum => 'Quantum';

  @override
  String get hangarGroupRadar => 'Radar';

  @override
  String get hangarGroupUtility => 'Mining, salvage and tractor';

  @override
  String get hangarGroupDefense => 'Countermeasures and EMP';

  @override
  String get hangarGroupOther => 'Other';

  @override
  String hangarUnknownParts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count parts aren\'t in the data: their draw is missing.',
      one: '1 part isn\'t in the data: its draw is missing.',
    );
    return '$_temp0';
  }

  @override
  String get loadoutTab => 'Loadout';

  @override
  String get loadoutEmpty =>
      'No loadouts yet. Create one to see its protection and weapon stats.';

  @override
  String get loadoutNew => 'New loadout';

  @override
  String loadoutDefaultName(int number) {
    return 'Loadout $number';
  }

  @override
  String get loadoutNameHint => 'Loadout name';

  @override
  String get loadoutDuplicate => 'Duplicate';

  @override
  String get loadoutDelete => 'Delete';

  @override
  String get loadoutWearThis => 'I\'m wearing this';

  @override
  String get loadoutOwned => 'OWNED';

  @override
  String get loadoutOwnedOnly => 'Owned only';

  @override
  String get loadoutClearSlot => 'Empty this slot';

  @override
  String get loadoutSlotUndersuit => 'Undersuit';

  @override
  String get loadoutSlotHelmet => 'Helmet';

  @override
  String get loadoutSlotCore => 'Core (torso)';

  @override
  String get loadoutSlotArms => 'Arms';

  @override
  String get loadoutSlotLegs => 'Legs';

  @override
  String get loadoutSlotBackpack => 'Backpack';

  @override
  String get loadoutSlotPrimary => 'Primary weapon';

  @override
  String get loadoutSlotSecondary => 'Secondary weapon';

  @override
  String get loadoutSlotSidearm => 'Sidearm';

  @override
  String get loadoutSlotOptic => 'Optic';

  @override
  String get loadoutSlotBarrel => 'Barrel';

  @override
  String get loadoutSlotUnderbarrel => 'Underbarrel';

  @override
  String get loadoutSlotMagazine => 'Magazine';

  @override
  String loadoutSlotSpareMagazine(int number) {
    return 'Spare magazine $number';
  }

  @override
  String loadoutSlotThrowable(int number) {
    return 'Throwable $number';
  }

  @override
  String loadoutSlotMedPen(int number) {
    return 'Med pen $number';
  }

  @override
  String loadoutSlotOxyPen(int number) {
    return 'Pen $number';
  }

  @override
  String loadoutSlotUtility(int number) {
    return 'Utility $number';
  }

  @override
  String get loadoutSlotNeedsCore => 'Needs a core';

  @override
  String get loadoutSlotPartOfSuit => 'Part of the suit';

  @override
  String get loadoutSlotMelee => 'Melee';

  @override
  String loadoutSlotGadget(int number) {
    return 'Gadget $number';
  }

  @override
  String get loadoutProtection => 'Protection';

  @override
  String get loadoutAreaHead => 'Head';

  @override
  String get loadoutAreaTorso => 'Torso';

  @override
  String get loadoutAreaArms => 'Arms';

  @override
  String get loadoutAreaLegs => 'Legs';

  @override
  String get loadoutGforce => 'G-force tolerance';

  @override
  String get loadoutTemperature => 'Temperature';

  @override
  String get loadoutRadiation => 'Radiation';

  @override
  String get loadoutPockets => 'Pockets';

  @override
  String get loadoutWeight => 'Weight';

  @override
  String get loadoutCarried => 'Carried';

  @override
  String get loadoutBeltMagazines => 'Magazines';

  @override
  String get loadoutBeltUtility => 'Utility';

  @override
  String get loadoutBeltThrowables => 'Throwables';

  @override
  String get loadoutBeltMedical => 'Medical';

  @override
  String get personaSectionLabel => 'Persona';

  @override
  String get personaTitle => 'Give A.V.A a personality';

  @override
  String get personaSubtitle =>
      'Changes how she words her replies, spoken and written: confirmations, small talk and warnings. Facts in answers are never changed. Off, she keeps her plain wording.';

  @override
  String get personaWhich => 'Personality';

  @override
  String get personaAddressTitle => 'Call me by a name now and then';

  @override
  String get personaAddressSubtitle =>
      'Used in about one reply in four, never twice in a row.';

  @override
  String get personaAddressName => 'What to call you';

  @override
  String get personaAddressSave => 'Save';

  @override
  String get personaHear => 'Hear a few lines';

  @override
  String get personaHearing => 'Say it again';
}
