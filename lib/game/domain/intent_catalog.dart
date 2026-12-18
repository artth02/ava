/// Static catalogue of semantic intents A.V.A understands for Star Citizen.
///
/// Single source of truth shared by:
///  * `EmbeddingIntentParser` (embeds each spec's anchor phrases) and
///    [FakeIntentParser] (keyword matching, offline fallback),
///  * the Tactical Core, which resolves [IntentSpec.bindingIds] against the
///    active [KeybindRepository] and speaks one of [IntentSpec.replies] (or
///    a read-back, see `command_reply.dart`) after the keystroke(s) land.
///
/// [bindingIds] holds one or more **CIG-canonical action names** (as in
/// `defaultProfile.xml` / a player's `actionmaps.xml`), so a player's rebinds
/// merge over the bundled defaults by the same key. Most intents have exactly
/// one; a "linked command" macro (e.g. "get ready to take off") lists several,
/// resolved and injected in order. Keep entries in sync with
/// `assets/game/defaults/star_citizen_keybinds.json` — `default_keymap_repository_test`
/// asserts every id resolves there.
library;

/// One recognised command.
class IntentSpec {
  const IntentSpec({
    required this.action,
    required this.category,
    required this.bindingIds,
    required this.label,
    required this.keywords,
    required this.replies,
    this.readBacks = const [],
    this.short,
    this.asked = const [],
  });

  /// Semantic id emitted in `VoiceIntent.action`.
  final String action;

  /// Grouping for the Commands screen (`flight`, `power`, `combat`, …).
  final String category;

  /// CIG-canonical action name(s) this resolves to, injected in order.
  final List<String> bindingIds;

  /// Short English label for the console / bindings UI.
  final String label;

  /// Lowercase substrings that imply this intent (offline parser).
  final List<String> keywords;

  /// Spoken confirmations, said *after* the keystroke is injected: one is
  /// picked per run (`ReplyPicker`, never the one said last). For a toggle
  /// they stay neutral ("Switching the lights."), never a state A.V.A can't
  /// see.
  final List<String> replies;

  /// Read-backs of what the pilot asked, first match wins: words heard →
  /// lines ("lights off" → "Lights off."). Matched on whole words.
  final List<(List<String>, List<String>)> readBacks;

  /// A shorter name for a command card, when [label] is long.
  final String? short;

  /// What the card says for what was asked, first match wins: words heard
  /// → that title ("land" → "Request landing" for the one ATC binding).
  final List<(List<String>, String)> asked;
}

const List<IntentSpec> kIntentCatalog = <IntentSpec>[
  // ---- flight state ------------------------------------------------------
  IntentSpec(
    action: 'flight_ready',
    category: 'flight',
    bindingIds: ['v_flight_ready'],
    label: 'Flight-ready sequence',
    keywords: ['flight ready', 'spool up', 'ready for flight', 'startup', 'start the ship', 'turn on the ship', 'turn on ship', 'turn the ship on', 'boot the ship', 'power up the ship'],
    replies: ['Systems coming online.', 'Powering her up.', 'Starting up.'],
  ),
  IntentSpec(
    action: 'toggle_power',
    category: 'flight',
    bindingIds: ['v_power_toggle'],
    label: 'Toggle ship power',
    keywords: ['ship power', 'power on', 'power off', 'toggle power', 'all power', 'turn off the ship', 'turn the ship off', 'shut down the ship'],
    replies: ['Switching ship power.', 'Copy, ship power.'],
    readBacks: [
      (['power off', 'turn off', 'shut down'], ['Powering down.', 'Shutting her down.']),
      (['power on', 'turn on'], ['Powering up.', 'Power coming on.']),
    ],
  ),
  IntentSpec(
    action: 'request_atc',
    category: 'flight',
    bindingIds: ['v_atc_request'],
    label: 'Request landing / takeoff (ATC)',
    keywords: ['atc', 'request landing', 'request takeoff', 'request take off', 'permission to land', 'hangar'],
    replies: ['Requesting clearance.', 'Calling the tower.'],
    readBacks: [
      (['land', 'landing'], ['Requesting landing clearance.', 'Asking the tower to land.']),
      (['take off', 'takeoff', 'depart', 'departure', 'launch'],
          ['Requesting departure.', 'Asking the tower for takeoff.']),
    ],
    short: 'Request ATC',
    asked: [
      (['land'], 'Request landing'),
      (['take off', 'takeoff', 'take-off', 'depart', 'launch'], 'Request take-off'),
    ],
  ),
  IntentSpec(
    action: 'toggle_landing_gear',
    category: 'flight',
    bindingIds: ['v_toggle_landing_system'],
    label: 'Toggle landing gear',
    keywords: ['landing gear', 'gear up', 'gear down', 'raise gear', 'lower gear'],
    replies: ['Cycling the landing gear.', 'Copy, landing gear.'],
    readBacks: [
      (['down', 'lower', 'deploy'], ['Gear down.', 'Lowering the gear.', 'Bringing the gear down.']),
      (['up', 'raise', 'retract'], ['Gear up.', 'Raising the gear.', 'Bringing the gear up.']),
    ],
  ),
  IntentSpec(
    action: 'autoland',
    category: 'flight',
    bindingIds: ['v_autoland'],
    label: 'Auto-land',
    keywords: ['auto land', 'autoland', 'land the ship', 'automatic landing'],
    replies: ['Auto-landing.', 'Taking us down.', 'Starting the auto-land.'],
  ),
  IntentSpec(
    action: 'toggle_vtol',
    category: 'flight',
    bindingIds: ['v_toggle_vtol'],
    label: 'Toggle VTOL',
    keywords: ['vtol', 'hover mode'],
    replies: ['Switching VTOL.', 'Copy, VTOL.'],
    readBacks: [
      (['off', 'disable'], ['VTOL off.']),
      (['on', 'enable', 'engage'], ['VTOL on.', 'Thrusters to VTOL.']),
    ],
  ),
  IntentSpec(
    action: 'toggle_wings',
    category: 'flight',
    bindingIds: ['v_toggle_wings'],
    label: 'Toggle wings',
    keywords: ['wings', 'unfold wings', 'fold wings', 'deploy wings', 'retract wings'],
    replies: ['Cycling the wings.', 'Copy, wings.'],
    readBacks: [
      (['fold', 'retract'], ['Folding the wings.', 'Wings in.']),
      (['unfold', 'deploy', 'extend'], ['Deploying the wings.', 'Wings out.']),
    ],
  ),
  // ---- flight movement --------------------------------------------------
  IntentSpec(
    action: 'space_brake',
    category: 'flight',
    bindingIds: ['v_space_brake'],
    label: 'Space brake',
    keywords: ['brake', 'space brake', 'stop the ship', 'full stop'],
    replies: ['Braking.', 'Full stop.', 'Bringing us to a stop.'],
  ),
  IntentSpec(
    action: 'afterburner',
    category: 'flight',
    bindingIds: ['v_afterburner'],
    label: 'Afterburner / boost',
    keywords: ['afterburner', 'boost', 'burn', 'full throttle'],
    replies: ['Boosting.', 'Burners lit.', 'Giving it everything.'],
    asked: [
      (['afterburner', 'burn'], 'Afterburner'),
      (['boost', 'throttle'], 'Boost'),
    ],
  ),
  IntentSpec(
    action: 'toggle_cruise_control',
    category: 'flight',
    bindingIds: ['v_ifcs_toggle_cruise_control'],
    label: 'Toggle cruise control',
    keywords: ['cruise control', 'cruise'],
    replies: ['Switching cruise control.', 'Copy, cruise control.'],
    readBacks: [
      (['off', 'disengage', 'cancel'], ['Cruise off.']),
      (['on', 'engage', 'set'], ['Cruise on.', 'Holding speed.']),
    ],
  ),
  IntentSpec(
    action: 'toggle_decoupled',
    category: 'flight',
    bindingIds: ['v_ifcs_toggle_vector_decoupling'],
    label: 'Toggle decoupled mode',
    keywords: ['decoupled', 'decouple', 'coupled mode', 'vector decoupling'],
    // "decoupled" alone (as in "toggle decoupled") names the mode, not a way.
    replies: ['Switching decoupled mode.', 'Copy, decoupled mode.'],
    readBacks: [
      (['coupled mode', 'recouple'], ['Back to coupled.', 'Coupled mode.']),
      (['decouple'], ['Decoupling.', 'Going decoupled.']),
    ],
  ),
  // ---- quantum ---------------------------------------------------------
  IntentSpec(
    action: 'quantum_mode',
    category: 'quantum',
    bindingIds: ['v_toggle_qdrive_engagement'],
    label: 'Toggle quantum / nav mode',
    keywords: ['quantum', 'quantum mode', 'nav mode', 'quantum drive'],
    replies: ['Quantum mode.', 'Switching quantum mode.'],
    readBacks: [
      (['nav'], ['Nav mode.', 'Switching nav mode.']),
    ],
    short: 'Quantum mode',
    asked: [
      (['nav'], 'Nav mode'),
    ],
  ),
  IntentSpec(
    action: 'quantum_jump',
    category: 'quantum',
    bindingIds: ['v_toggle_qdrive_spooling'],
    label: 'Spool / engage quantum drive',
    keywords: ['spool', 'jump', 'engage quantum', 'quantum jump', 'quantum travel'],
    replies: ['Spooling.', 'Spooling the drive.', 'Spooling up quantum.'],
    short: 'Quantum jump',
    asked: [
      (['spool'], 'Spool quantum'),
    ],
  ),
  // ---- power pips (engineering assignment) -----------------------------
  // "increase" / "decrease" move one pip toward / away from a system; "max" is
  // the same key held. No bare "engines" / "shields" keyword lives here: a bare
  // word scores a perfect keyword hit for *any* sentence containing it, so
  // "shield left" or "decrease engine power" would toggle a system instead of
  // reaching the specific command (or the embedding parser).
  IntentSpec(
    action: 'power_to_weapons',
    category: 'power',
    bindingIds: ['v_engineering_assignment_weapons_increase'],
    label: 'Divert power to weapons',
    keywords: ['power to weapons', 'weapons power', 'divert to weapons', 'more power to weapons', 'increase weapons power', 'add power to weapons'],
    replies: ['Power to weapons.', 'Routing power to weapons.', 'More power to the guns.'],
  ),
  IntentSpec(
    action: 'power_to_engines',
    category: 'power',
    bindingIds: ['v_engineering_assignment_engine_increase'],
    label: 'Divert power to engines',
    keywords: ['power to engines', 'engine power', 'divert to engines', 'more power to engines', 'increase engine power', 'increase engines power', 'add power to engines'],
    replies: ['Power to engines.', 'Routing power to engines.', 'More power to the engines.'],
  ),
  IntentSpec(
    action: 'power_to_shields',
    category: 'power',
    bindingIds: ['v_engineering_assignment_shields_increase'],
    label: 'Divert power to shields',
    keywords: ['power to shields', 'shield power', 'divert to shields', 'more power to shields', 'increase shield power', 'increase shields power', 'add power to shields'],
    replies: ['Power to shields.', 'Routing power to shields.', 'More power to the shields.'],
  ),
  IntentSpec(
    action: 'power_from_weapons',
    category: 'power',
    bindingIds: ['v_engineering_assignment_weapons_decrease'],
    label: 'Take power from weapons',
    keywords: ['less power to weapons', 'decrease weapons power', 'reduce weapons power', 'lower weapons power', 'weapons power down', 'remove power from weapons', 'take power from weapons'],
    replies: ['Less power to weapons.', 'Pulling power from weapons.', 'Easing off the guns.'],
  ),
  IntentSpec(
    action: 'power_from_engines',
    category: 'power',
    bindingIds: ['v_engineering_assignment_engine_decrease'],
    label: 'Take power from engines',
    keywords: ['less power to engines', 'decrease engine power', 'decrease engines power', 'reduce engine power', 'lower engine power', 'engine power down', 'remove power from engines', 'take power from engines'],
    replies: ['Less power to engines.', 'Pulling power from engines.', 'Easing off the engines.'],
  ),
  IntentSpec(
    action: 'power_from_shields',
    category: 'power',
    bindingIds: ['v_engineering_assignment_shields_decrease'],
    label: 'Take power from shields',
    keywords: ['less power to shields', 'decrease shield power', 'decrease shields power', 'reduce shield power', 'lower shield power', 'shield power down', 'remove power from shields', 'take power from shields'],
    replies: ['Less power to shields.', 'Pulling power from shields.', 'Easing off the shields.'],
  ),
  IntentSpec(
    action: 'weapons_power_max',
    category: 'power',
    bindingIds: ['v_engineering_assignment_weapons_max'],
    label: 'Max power to weapons',
    keywords: ['max power to weapons', 'maximum power to weapons', 'full power to weapons', 'all power to weapons', 'max weapons power', 'weapons power max'],
    replies: ['Weapons at maximum.', 'Full power to weapons.', 'Everything to the guns.'],
  ),
  IntentSpec(
    action: 'engines_power_max',
    category: 'power',
    bindingIds: ['v_engineering_assignment_engine_max'],
    label: 'Max power to engines',
    keywords: ['max power to engines', 'maximum power to engines', 'full power to engines', 'all power to engines', 'max engine power', 'engine power max'],
    replies: ['Engines at maximum.', 'Full power to engines.', 'Everything to the engines.'],
  ),
  IntentSpec(
    action: 'shields_power_max',
    category: 'power',
    bindingIds: ['v_engineering_assignment_shields_max'],
    label: 'Max power to shields',
    keywords: ['max power to shields', 'maximum power to shields', 'full power to shields', 'all power to shields', 'max shield power', 'shield power max'],
    replies: ['Shields at maximum.', 'Full power to shields.', 'Everything to the shields.'],
  ),
  IntentSpec(
    action: 'reset_power',
    category: 'power',
    bindingIds: ['v_engineering_assignment_reset'],
    label: 'Reset power priority',
    keywords: ['reset power', 'balance power', 'even power', 'default power'],
    replies: ['Power balanced.', 'Evening out the power.', 'Power back to even.'],
  ),
  // ---- power on / off ---------------------------------------------------
  IntentSpec(
    action: 'toggle_engines',
    category: 'power',
    bindingIds: ['v_power_toggle_thrusters'],
    label: 'Toggle thruster power',
    keywords: ['toggle engines', 'toggle thrusters', 'engines off', 'engines on', 'thrusters off', 'thrusters on', 'engine power off', 'turn off the engines', 'turn on the engines'],
    replies: ['Switching thruster power.', 'Copy, thrusters.'],
    readBacks: [
      (['off'], ['Thrusters off.', 'Cutting the thrusters.']),
      (['on'], ['Thrusters on.', 'Bringing the thrusters up.']),
    ],
  ),
  IntentSpec(
    action: 'toggle_weapons_power',
    category: 'power',
    bindingIds: ['v_power_toggle_weapons'],
    label: 'Toggle weapon power',
    keywords: ['weapons power', 'toggle weapons', 'guns off', 'guns online'],
    replies: ['Switching weapon power.', 'Copy, weapon power.'],
    readBacks: [
      (['off'], ['Weapons off.', 'Guns cold.']),
      (['on', 'online'], ['Weapons online.', 'Guns hot.']),
    ],
  ),
  IntentSpec(
    action: 'toggle_shields',
    category: 'power',
    bindingIds: ['v_power_toggle_shields'],
    label: 'Toggle shield power',
    keywords: ['toggle shields', 'toggle shield', 'shields on', 'shields off', 'raise shields', 'raise the shields', 'drop shields', 'drop the shields', 'lower shields', 'lower the shields', 'shields up', 'shields down', 'activate shields', 'disable shields'],
    replies: ['Switching shield power.', 'Copy, shields.'],
    readBacks: [
      (['down', 'off', 'drop', 'lower', 'disable'], ['Shields down.', 'Dropping shields.']),
      (['up', 'on', 'raise', 'activate'], ['Shields up.', 'Raising shields.']),
    ],
  ),
  // ---- shield distribution (per face) -----------------------------------
  // Both word orders, singular and plural, and the nautical / cockpit
  // synonyms — the offline parser is substring-based, so each phrasing a
  // player might say is spelled out.
  IntentSpec(
    action: 'shields_front',
    category: 'power',
    bindingIds: ['v_shield_raise_level_forward'],
    label: 'Boost front shields',
    keywords: ['front shields', 'front shield', 'forward shields', 'forward shield', 'shields front', 'shield front', 'shields forward', 'shield forward', 'shields to the front', 'shields to front', 'shields to the nose', 'angle shields front', 'boost front shields'],
    replies: ['Shields forward.', 'Shields to the front.', 'Angling shields forward.'],
  ),
  IntentSpec(
    action: 'shields_back',
    category: 'power',
    bindingIds: ['v_shield_raise_level_back'],
    label: 'Boost rear shields',
    keywords: ['rear shields', 'rear shield', 'back shields', 'back shield', 'aft shields', 'aft shield', 'shields rear', 'shield rear', 'shields back', 'shield back', 'shields aft', 'shield aft', 'shields to the rear', 'shields to the back', 'shields to the tail'],
    replies: ['Shields aft.', 'Shields to the rear.', 'Covering our tail.'],
  ),
  IntentSpec(
    action: 'shields_left',
    category: 'power',
    bindingIds: ['v_shield_raise_level_left'],
    label: 'Boost left shields',
    keywords: ['left shields', 'left shield', 'port shields', 'port shield', 'shields left', 'shield left', 'shields port', 'shield port', 'shields to the left', 'shields to the port side'],
    replies: ['Shields left.', 'Shields to port.', 'Angling shields left.'],
  ),
  IntentSpec(
    action: 'shields_right',
    category: 'power',
    bindingIds: ['v_shield_raise_level_right'],
    label: 'Boost right shields',
    keywords: ['right shields', 'right shield', 'starboard shields', 'starboard shield', 'shields right', 'shield right', 'shields starboard', 'shield starboard', 'shields to the right', 'shields to the starboard side'],
    replies: ['Shields right.', 'Shields to starboard.', 'Angling shields right.'],
  ),
  IntentSpec(
    action: 'reset_shield_balance',
    category: 'power',
    bindingIds: ['v_shield_reset_level'],
    label: 'Reset shield balance',
    keywords: ['reset shields', 'reset shield', 'reset the shields', 'reset shield levels', 'reset shield level', 'balance shields', 'balance the shields', 'even shields'],
    replies: ['Shields balanced.', 'Evening out the shields.'],
  ),
  // ---- combat ---------------------------------------------------------
  IntentSpec(
    action: 'launch_decoy',
    category: 'combat',
    bindingIds: ['v_weapon_countermeasure_decoy_launch'],
    label: 'Launch decoy',
    keywords: ['decoy', 'flare', 'launch decoy', 'countermeasure', 'countermeasures', 'flares', 'pop flares', 'drop flares', 'release decoy', 'deploy decoy', 'flair', 'flairs'],
    replies: ['Decoy away.', 'Flares out.', 'Decoys out.'],
  ),
  IntentSpec(
    action: 'launch_noise',
    category: 'combat',
    bindingIds: ['v_weapon_countermeasure_noise_launch'],
    label: 'Launch noise',
    keywords: ['noise', 'chaff', 'launch noise', 'jam', 'release noise', 'pop noise', 'drop chaff', 'deploy noise'],
    replies: ['Noise away.', 'Chaff out.', 'Noise out.'],
  ),
  IntentSpec(
    action: 'gimbal_lock',
    category: 'combat',
    bindingIds: ['v_toggle_gimballock'],
    label: 'Toggle gimbal lock',
    keywords: ['gimbal lock', 'gimbal', 'fixed weapons', 'lock guns'],
    // No read-back: "gimbal lock" holds "lock" whichever way it goes.
    replies: ['Switching gimbal lock.', 'Copy, gimbal lock.'],
  ),
  IntentSpec(
    action: 'cycle_weapon_fire_mode',
    category: 'combat',
    bindingIds: ['v_weapon_cycle_fire_mode'],
    label: 'Cycle weapon fire mode',
    keywords: ['fire mode', 'staggered fire', 'cycle fire'],
    replies: ['Cycling fire mode.', 'Switching fire mode.', 'New fire mode.'],
  ),
  IntentSpec(
    action: 'cycle_target',
    category: 'combat',
    bindingIds: ['v_target_cycle_all_fwd'],
    label: 'Cycle target',
    keywords: ['next target', 'cycle target', 'target next'],
    replies: ['Next target.', 'Next one.', 'Switching targets.'],
  ),
  IntentSpec(
    action: 'cycle_hostile',
    category: 'combat',
    bindingIds: ['v_target_cycle_hostile_fwd'],
    label: 'Cycle hostile target',
    keywords: ['next hostile', 'cycle enemy', 'target enemy', 'nearest hostile'],
    replies: ['Next hostile.', 'Targeting the next hostile.', 'Next bandit.'],
  ),
  IntentSpec(
    action: 'pin_target',
    category: 'combat',
    bindingIds: ['v_target_pin_selected'],
    label: 'Pin target',
    keywords: ['pin target', 'lock target', 'pin selected'],
    replies: ['Target pinned.', 'Pinned.', 'Pinning that one.'],
  ),
  IntentSpec(
    action: 'unlock_target',
    category: 'combat',
    bindingIds: ['v_target_unlock'],
    label: 'Unlock target',
    keywords: ['unlock target', 'drop target', 'clear target'],
    replies: ['Target cleared.', 'Target dropped.', 'Lock released.'],
  ),
  // ---- utility / scanning -------------------------------------------
  IntentSpec(
    action: 'scanning_mode',
    category: 'scanning',
    bindingIds: ['scanning_toggle'],
    label: 'Toggle scanning mode',
    keywords: ['scan mode', 'scanning mode', 'scanner'],
    replies: ['Scan mode.', 'Switching scan mode.'],
  ),
  IntentSpec(
    action: 'scan_ping',
    category: 'scanning',
    bindingIds: ['scanning_active_pulse'],
    label: 'Radar ping',
    keywords: ['ping', 'scan ping', 'radar ping', 'pulse', 'ping the area'],
    replies: ['Pinging.', 'Ping out.', 'Sending a ping.'],
  ),
  IntentSpec(
    action: 'mining_mode',
    category: 'scanning',
    bindingIds: ['v_toggle_mining_mode'],
    label: 'Toggle mining mode',
    keywords: ['mining mode', 'mining', 'mine'],
    replies: ['Mining mode.', 'Switching mining mode.'],
  ),
  IntentSpec(
    action: 'salvage_mode',
    category: 'scanning',
    bindingIds: ['v_toggle_salvage_mode'],
    label: 'Toggle salvage mode',
    keywords: ['salvage mode', 'salvage', 'scraping'],
    replies: ['Salvage mode.', 'Switching salvage mode.'],
  ),
  IntentSpec(
    action: 'salvage_gimbal',
    category: 'scanning',
    bindingIds: ['v_salvage_toggle_gimbal_mode'],
    label: 'Toggle salvage gimbal',
    keywords: ['salvage gimbal', 'lock salvage beam'],
    replies: ['Switching the salvage gimbal.', 'Copy, salvage gimbal.'],
  ),
  IntentSpec(
    action: 'toggle_radar_zoom',
    category: 'scanning',
    bindingIds: ['v_toggle_radar_zoom'],
    label: 'Toggle radar zoom',
    keywords: ['radar zoom', 'zoom radar', 'radar range'],
    replies: ['Radar zoom.', 'Switching radar range.'],
  ),
  // ---- lights / ship state ----------------------------------------
  IntentSpec(
    action: 'toggle_lights',
    category: 'ship',
    bindingIds: ['v_lights'],
    label: 'Toggle ship lights',
    keywords: ['lights', 'ship lights', 'exterior lights'],
    replies: ['Switching the lights.', 'Copy, lights.'],
    readBacks: [
      (['off'], ['Lights off.', 'Going dark.']),
      (['on'], ['Lights on.']),
    ],
  ),
  IntentSpec(
    action: 'toggle_night_vision',
    category: 'ship',
    bindingIds: ['v_headlights_mode'],
    label: 'Cycle headlight / night vision mode',
    keywords: ['night vision', 'light amplification', 'nvg', 'headlight mode'],
    replies: ['Cycling the headlights.', 'Switching headlight mode.'],
    short: 'Night vision',
    asked: [
      (['headlight'], 'Headlight mode'),
    ],
  ),
  IntentSpec(
    action: 'lock_doors',
    category: 'ship',
    bindingIds: ['v_lock_all_doors'],
    label: 'Lock / unlock doors',
    keywords: ['lock doors', 'unlock doors', 'seal the ship', 'doors'],
    replies: ['Switching the door locks.', 'Copy, door locks.'],
    readBacks: [
      (['unlock'], ['Unlocking the doors.', 'Doors unlocked.']),
      (['lock', 'seal'], ['Locking the doors.', 'Doors locked.']),
    ],
    short: 'Doors',
    // "unlock" first: it holds "lock".
    asked: [
      (['unlock'], 'Unlock doors'),
      (['lock', 'seal'], 'Lock doors'),
    ],
  ),
  IntentSpec(
    action: 'open_doors',
    category: 'ship',
    bindingIds: ['v_open_all_doors'],
    label: 'Open all doors',
    keywords: ['open doors', 'open the doors', 'open all doors', 'doors open'],
    replies: ['Doors open.', 'Opening the doors.', 'Opening her up.'],
  ),
  IntentSpec(
    action: 'close_doors',
    category: 'ship',
    bindingIds: ['v_close_all_doors'],
    label: 'Close all doors',
    keywords: ['close doors', 'close the doors', 'shut the doors', 'close all doors'],
    replies: ['Doors closed.', 'Closing the doors.', 'Sealing her up.'],
  ),
  // ---- HUD / apps ----------------------------------------------------
  IntentSpec(
    action: 'open_mobiglas',
    category: 'hud',
    bindingIds: ['v_hud_toggle_mobiglas'],
    label: 'Open mobiGlas',
    keywords: ['mobiglas', 'mobi glass', 'open mobi'],
    replies: ['mobiGlas.', 'Copy, mobiGlas.'],
  ),
  IntentSpec(
    action: 'open_comms',
    category: 'hud',
    bindingIds: ['v_hud_comms_app'],
    label: 'Open comms',
    keywords: ['comms', 'communication', 'comm link'],
    replies: ['Comms.', 'Copy, comms.'],
  ),
  IntentSpec(
    action: 'toggle_chat',
    category: 'hud',
    bindingIds: ['v_hud_chat'],
    label: 'Toggle chat',
    keywords: ['chat', 'global chat', 'open chat'],
    replies: ['Chat.', 'Copy, chat.'],
  ),
  // ---- seat / bailout ---------------------------------------------
  IntentSpec(
    action: 'exit_seat',
    category: 'seat',
    bindingIds: ['v_toggle_seat'],
    label: 'Exit seat',
    keywords: ['exit seat', 'get up', 'leave the seat', 'stand up'],
    replies: ['Getting up.', 'Out of the seat.'],
  ),
  IntentSpec(
    action: 'self_destruct',
    category: 'seat',
    bindingIds: ['v_self_destruct'],
    label: 'Self-destruct',
    keywords: ['self destruct', 'self-destruct', 'blow the ship', 'detonate'],
    // One line on purpose: this one should sound the same every time.
    replies: ['Self-destruct armed.'],
  ),
  IntentSpec(
    action: 'eject',
    category: 'seat',
    bindingIds: ['v_eject'],
    label: 'Eject',
    keywords: ['eject', 'punch out', 'bail out', 'get me out'],
    replies: ['Ejecting.', 'Punching out.'],
  ),
  IntentSpec(
    action: 'emergency_exit',
    category: 'seat',
    bindingIds: ['v_emergency_exit'],
    label: 'Emergency exit',
    keywords: ['emergency exit', 'force exit', 'climb out'],
    replies: ['Emergency exit.', 'Getting you out.'],
  ),
  // ---- on foot --------------------------------------------------
  IntentSpec(
    action: 'toggle_flashlight',
    category: 'onfoot',
    bindingIds: ['flashlight'],
    label: 'Toggle flashlight',
    keywords: ['flashlight', 'torch', 'headlamp'],
    replies: ['Switching the flashlight.', 'Copy, flashlight.'],
    readBacks: [
      (['off'], ['Light off.']),
      (['on'], ['Light on.']),
    ],
  ),
  IntentSpec(
    action: 'open_inventory',
    category: 'onfoot',
    bindingIds: ['personal_inventory'],
    label: 'Open personal inventory',
    keywords: ['inventory', 'personal inventory', 'open inventory', 'backpack'],
    replies: ['Inventory.', 'Copy, inventory.'],
  ),
  IntentSpec(
    action: 'interaction_mode',
    category: 'onfoot',
    bindingIds: ['interaction_mode'],
    label: 'Interaction mode',
    keywords: ['interaction mode', 'interact mode', 'pit'],
    replies: ['Interaction mode.', 'Copy, interaction mode.'],
  ),
  IntentSpec(
    action: 'reload_weapon',
    category: 'onfoot',
    bindingIds: ['reload'],
    label: 'Reload weapon',
    keywords: ['reload', 'mag', 'new magazine'],
    replies: ['Reloading.', 'Changing mags.', 'Fresh mag.'],
  ),
  IntentSpec(
    action: 'holster_weapon',
    category: 'onfoot',
    bindingIds: ['weapon_holster'],
    label: 'Holster weapon',
    keywords: ['holster', 'put weapon away', 'lower weapon'],
    replies: ['Holstered.', 'Weapon away.', 'Putting it away.'],
  ),
  IntentSpec(
    action: 'throw_grenade',
    category: 'onfoot',
    bindingIds: ['throw_grenade'],
    label: 'Throw grenade',
    keywords: ['grenade', 'frag out', 'throw grenade'],
    replies: ['Grenade out.', 'Frag out.'],
  ),
  // ---- linked-command macros -----------------------------------------
  // Shorthand phrases for a fixed sequence of existing actions above.
  IntentSpec(
    action: 'prep_for_takeoff',
    category: 'flight',
    bindingIds: ['v_flight_ready', 'v_atc_request'],
    label: 'Prep for takeoff',
    keywords: ['get ready to take off', 'ready for takeoff', 'prepare for takeoff', 'prep for departure', 'get ready to leave', 'get ready for departure'],
    replies: ['Prepping for departure.', 'Getting us ready to leave.', 'Starting up and calling the tower.'],
  ),
];

/// Fast lookups.
final Map<String, IntentSpec> kIntentByAction = <String, IntentSpec>{
  for (final IntentSpec s in kIntentCatalog) s.action: s,
};

/// All semantic action ids, for the LLM system prompt enum constraint.
List<String> get kIntentActionIds =>
    kIntentCatalog.map((IntentSpec s) => s.action).toList(growable: false);

/// What a command card calls [spec] when [said] ran it: the title for what
/// was asked ([IntentSpec.asked]), else its short name, else its label.
String commandTitle(IntentSpec spec, String said) {
  final words = said.toLowerCase();
  for (final (keys, title) in spec.asked) {
    if (keys.any(words.contains)) return title;
  }
  return spec.short ?? spec.label;
}
