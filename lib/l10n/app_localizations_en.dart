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
  String get commandStatusFailed => 'Not run';

  @override
  String get commandStatusIgnored => 'Ignored';

  @override
  String get keyHoldTag => 'Hold';

  @override
  String get commandNotPressed => 'not pressed';

  @override
  String get chatTab => 'Chat';

  @override
  String get chatEmpty => 'Ask A.V.A anything, or say a command.';

  @override
  String get chatCollapse => 'Compact view';

  @override
  String get chatExpand => 'Show the chat';

  @override
  String get chatVoiceInput => 'Spoken';

  @override
  String get chatTypedInput => 'Typed';

  @override
  String get chatNeedsCallWord =>
      'Lore is off, so I only take commands. Start with a call word, like \"AVA, landing gear down\".';

  @override
  String get chatLoreUnavailable =>
      'I can\'t answer questions right now: lore is off or the universe data isn\'t installed. Check it in the game\'s configuration.';

  @override
  String get chatUndo => 'Undo';

  @override
  String get chatUndone => 'Undone';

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
  String get devQueryHint => 'Ask anything…';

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
      'Commands run silently · no voice output.';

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
      'Speak normally · bars must cross the line to trigger listening.';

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
      'Speech engine not installed · drop whisper-cli + a ggml model in the app folder (see README). Voice trigger stays off; the command field still works.';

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
  String get loreEnabledTitle => 'Ask about the universe';

  @override
  String get loreEnabledSubtitle =>
      'Ships, weapons, where to buy · grounded in the placed corpus, never invented.';

  @override
  String get loreCorpusNotInstalled => 'No corpus installed.';

  @override
  String get loreCorpusOutdated =>
      'The installed corpus is from a different A.V.A version and can\'t be used. Reinstall A.V.A to get a matching one.';

  @override
  String loreCorpusStatus(
    String corpusVersion,
    String gameVersion,
    String chunkCount,
  ) {
    return 'Corpus v$corpusVersion · SC $gameVersion · $chunkCount entries';
  }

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
  String get loreTraceTitle => 'Lore reply';

  @override
  String get loreTraceMode => 'Mode';

  @override
  String get loreTraceModePolished => 'LLM polish';

  @override
  String get loreTraceDraft => 'DRAFT BEFORE POLISH';

  @override
  String get loreTraceModeTemplate => 'Template';

  @override
  String get loreTraceOutcome => 'Outcome';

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
  String get loreTraceStages => 'Time by stage';

  @override
  String get loreTraceStageSkipped => 'skipped';

  @override
  String loreLatencyMs(int ms) {
    return '$ms ms';
  }

  @override
  String get loreShowPicturesTitle => 'Show pictures';

  @override
  String get loreShowPicturesSubtitle =>
      'Ship and part pictures in the Hangar, downloaded from starcitizen.tools the first time each is shown and kept on this computer. Without one, an item shows an icon of its type (icons by game-icons.net, CC BY 3.0).';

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
  String get hangarStatDps => 'Pilot DPS';

  @override
  String get hangarStatAlpha => 'Alpha';

  @override
  String get hangarStatMissiles => 'Missiles';

  @override
  String get hangarStatShields => 'Shields';

  @override
  String get hangarStatQuantum => 'Quantum';

  @override
  String hangarUsedOf(String used, String total) {
    return '$used of $total';
  }

  @override
  String hangarSustained(String value) {
    return '$value sustained';
  }

  @override
  String hangarMissileDamage(int count, String damage) {
    return '$count, $damage damage';
  }

  @override
  String hangarShieldValue(String hp, String regen) {
    return '$hp HP, $regen/s';
  }

  @override
  String get hangarShieldsOff => 'off';

  @override
  String get hangarPips => 'POWER PIPS';

  @override
  String get hangarPipsReset => 'All at most';

  @override
  String get hangarWeaponsPool => 'Weapons';

  @override
  String hangarOverPower(String amount) {
    return '$amount segments more than the plant makes: take pips off something.';
  }

  @override
  String get hangarOverCooling => 'More heat than the coolers carry off.';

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
  String get loadoutWearing => 'WEARING';

  @override
  String get loadoutWearThis => 'I\'m wearing this';

  @override
  String get loadoutOwned => 'OWNED';

  @override
  String get loadoutOwnedOnly => 'Owned only';

  @override
  String get loadoutClearSlot => 'Empty this slot';

  @override
  String get loadoutGroupArmor => 'Armor';

  @override
  String get loadoutGroupWeapons => 'Weapons';

  @override
  String get loadoutGroupUtility => 'Utility';

  @override
  String get loadoutGroupThrowables => 'Throwables';

  @override
  String get loadoutGroupConsumables => 'Consumables';

  @override
  String get loadoutGroupMagazines => 'Spare magazines';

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
    return 'Oxygen pen $number';
  }

  @override
  String loadoutSlotUtility(int number) {
    return 'Utility $number';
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
  String get loadoutDamage => 'Damage';

  @override
  String get loadoutStun => 'Stun';

  @override
  String get loadoutNoProtection => 'Nothing worn protects yet.';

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
  String get loadoutEquipment => 'Equipment';

  @override
  String get loadoutFilterAll => 'All';

  @override
  String loadoutLimitedBy(String names) {
    return 'limited by $names';
  }

  @override
  String loadoutSpareMagazines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count spare magazines',
      one: '1 spare magazine',
    );
    return '$_temp0';
  }

  @override
  String get loadoutWeaponAlpha => 'Per shot';

  @override
  String get loadoutWeaponRpm => 'Rate';

  @override
  String get loadoutWeaponMagazine => 'Magazine';

  @override
  String get loadoutWeaponRange => 'Range';

  @override
  String get loadoutWeaponFalloff => 'Full damage to';

  @override
  String get loadoutWeaponSpread => 'Spread (hip)';

  @override
  String get loadoutWeaponRecoil => 'Recoil';

  @override
  String get loadoutWeaponZoom => 'Zoom';

  @override
  String get loadoutWeaponVelocity => 'Projectile speed';

  @override
  String get loadoutHeightNote =>
      'Height isn\'t in the game data: every character is the same size.';

  @override
  String get loadoutLayout => 'Layout';

  @override
  String get loadoutList => 'List';
}
