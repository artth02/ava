/// Static catalogue of semantic intents A.V.A understands for Star Citizen.
///
/// Single source of truth shared by:
///  * `EmbeddingIntentParser` (embeds each spec's anchor phrases) and
///    [FakeIntentParser] (keyword matching, offline fallback),
///  * the Tactical Core, which resolves [IntentSpec.bindingIds] against the
///    active [KeybindRepository] and speaks [IntentSpec.reply] after the
///    keystroke(s) land.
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
    required this.reply,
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

  /// Spoken confirmation, said *after* the keystroke is injected.
  final String reply;
}

const List<IntentSpec> kIntentCatalog = <IntentSpec>[
  // ---- flight state ------------------------------------------------------
  IntentSpec(
    action: 'flight_ready',
    category: 'flight',
    bindingIds: ['v_flight_ready'],
    label: 'Flight-ready sequence',
    keywords: ['flight ready', 'spool up', 'ready for flight', 'startup', 'start the ship', 'turn on the ship', 'turn on ship', 'turn the ship on', 'boot the ship', 'power up the ship'],
    reply: 'Systems online.',
  ),
  IntentSpec(
    action: 'toggle_power',
    category: 'flight',
    bindingIds: ['v_toggle_power'],
    label: 'Toggle ship power',
    keywords: ['ship power', 'power on', 'power off', 'toggle power', 'all power', 'turn off the ship', 'turn the ship off', 'shut down the ship'],
    reply: 'Power toggled.',
  ),
  IntentSpec(
    action: 'request_atc',
    category: 'flight',
    bindingIds: ['v_atc_request'],
    label: 'Request landing / takeoff (ATC)',
    keywords: ['atc', 'request landing', 'request takeoff', 'request take off', 'permission to land', 'hangar'],
    reply: 'Clearance requested.',
  ),
  IntentSpec(
    action: 'toggle_landing_gear',
    category: 'flight',
    bindingIds: ['v_toggle_landing_gear'],
    label: 'Toggle landing gear',
    keywords: ['landing gear', 'gear up', 'gear down', 'raise gear', 'lower gear'],
    reply: 'Gear cycled.',
  ),
  IntentSpec(
    action: 'autoland',
    category: 'flight',
    bindingIds: ['v_autoland'],
    label: 'Auto-land',
    keywords: ['auto land', 'autoland', 'land the ship', 'automatic landing'],
    reply: 'Auto-landing.',
  ),
  IntentSpec(
    action: 'toggle_vtol',
    category: 'flight',
    bindingIds: ['v_toggle_vtol'],
    label: 'Toggle VTOL',
    keywords: ['vtol', 'hover mode'],
    reply: 'VTOL toggled.',
  ),
  // ---- flight movement --------------------------------------------------
  IntentSpec(
    action: 'space_brake',
    category: 'flight',
    bindingIds: ['v_space_brake'],
    label: 'Space brake',
    keywords: ['brake', 'space brake', 'stop the ship', 'full stop'],
    reply: 'Braking.',
  ),
  IntentSpec(
    action: 'afterburner',
    category: 'flight',
    bindingIds: ['v_afterburner'],
    label: 'Afterburner / boost',
    keywords: ['afterburner', 'boost', 'burn', 'full throttle'],
    reply: 'Boosting.',
  ),
  IntentSpec(
    action: 'toggle_cruise_control',
    category: 'flight',
    bindingIds: ['v_ifcs_toggle_cruise_control'],
    label: 'Toggle cruise control',
    keywords: ['cruise control', 'cruise'],
    reply: 'Cruise toggled.',
  ),
  IntentSpec(
    action: 'toggle_decoupled',
    category: 'flight',
    bindingIds: ['v_ifcs_toggle_vector_decoupling'],
    label: 'Toggle decoupled mode',
    keywords: ['decoupled', 'decouple', 'coupled mode', 'vector decoupling'],
    reply: 'Decoupled toggled.',
  ),
  // ---- quantum ---------------------------------------------------------
  IntentSpec(
    action: 'quantum_mode',
    category: 'quantum',
    bindingIds: ['v_toggle_qdrive_engagement'],
    label: 'Toggle quantum / nav mode',
    keywords: ['quantum', 'quantum mode', 'nav mode', 'quantum drive'],
    reply: 'Quantum mode.',
  ),
  IntentSpec(
    action: 'quantum_jump',
    category: 'quantum',
    bindingIds: ['v_toggle_qdrive_spooling'],
    label: 'Spool / engage quantum drive',
    keywords: ['spool', 'jump', 'engage quantum', 'quantum jump', 'quantum travel'],
    reply: 'Spooling.',
  ),
  // ---- power triangle -------------------------------------------------
  IntentSpec(
    action: 'power_to_weapons',
    category: 'power',
    bindingIds: ['v_power_first_preset'],
    label: 'Divert power to weapons',
    keywords: ['power to weapons', 'weapons power', 'divert to weapons'],
    reply: 'Power to weapons.',
  ),
  IntentSpec(
    action: 'power_to_engines',
    category: 'power',
    bindingIds: ['v_power_second_preset'],
    label: 'Divert power to engines',
    keywords: ['power to engines', 'engine power', 'divert to engines'],
    reply: 'Power to engines.',
  ),
  IntentSpec(
    action: 'power_to_shields',
    category: 'power',
    bindingIds: ['v_power_third_preset'],
    label: 'Divert power to shields',
    keywords: ['power to shields', 'shield power', 'divert to shields'],
    reply: 'Power to shields.',
  ),
  IntentSpec(
    action: 'reset_power',
    category: 'power',
    bindingIds: ['v_power_reset_priority'],
    label: 'Reset power priority',
    keywords: ['reset power', 'balance power', 'even power', 'default power'],
    reply: 'Power balanced.',
  ),
  IntentSpec(
    action: 'toggle_engines',
    category: 'power',
    bindingIds: ['v_toggle_power_thrusters'],
    label: 'Toggle thruster power',
    keywords: ['engines', 'thrusters', 'toggle engines', 'engine power off'],
    reply: 'Thrusters toggled.',
  ),
  IntentSpec(
    action: 'toggle_weapons_power',
    category: 'power',
    bindingIds: ['v_toggle_power_weapons'],
    label: 'Toggle weapon power',
    keywords: ['weapons power', 'toggle weapons', 'guns off', 'guns online'],
    reply: 'Weapons toggled.',
  ),
  IntentSpec(
    action: 'toggle_shields',
    category: 'power',
    bindingIds: ['v_toggle_power_shields'],
    label: 'Toggle shield power',
    keywords: ['shields', 'shield', 'raise shields', 'drop shields', 'shields up', 'shields down'],
    reply: 'Shields toggled.',
  ),
  IntentSpec(
    action: 'shields_front',
    category: 'power',
    bindingIds: ['v_shield_raise_level_front'],
    label: 'Boost front shields',
    keywords: ['front shields', 'shields forward', 'angle shields front'],
    reply: 'Shields forward.',
  ),
  IntentSpec(
    action: 'shields_back',
    category: 'power',
    bindingIds: ['v_shield_raise_level_back'],
    label: 'Boost rear shields',
    keywords: ['rear shields', 'back shields', 'shields aft'],
    reply: 'Shields aft.',
  ),
  IntentSpec(
    action: 'reset_shield_balance',
    category: 'power',
    bindingIds: ['v_shield_reset_balance'],
    label: 'Reset shield balance',
    keywords: ['balance shields', 'even shields', 'reset shields'],
    reply: 'Shields balanced.',
  ),
  // ---- combat ---------------------------------------------------------
  IntentSpec(
    action: 'launch_decoy',
    category: 'combat',
    bindingIds: ['v_weapon_countermeasure_decoy_launch'],
    label: 'Launch decoy',
    keywords: ['decoy', 'flare', 'launch decoy', 'countermeasure', 'flares'],
    reply: 'Decoy away.',
  ),
  IntentSpec(
    action: 'launch_noise',
    category: 'combat',
    bindingIds: ['v_weapon_countermeasure_noise_launch'],
    label: 'Launch noise',
    keywords: ['noise', 'chaff', 'launch noise', 'jam'],
    reply: 'Noise away.',
  ),
  IntentSpec(
    action: 'gimbal_lock',
    category: 'combat',
    bindingIds: ['v_toggle_gimballock'],
    label: 'Toggle gimbal lock',
    keywords: ['gimbal lock', 'gimbal', 'fixed weapons', 'lock guns'],
    reply: 'Gimbal toggled.',
  ),
  IntentSpec(
    action: 'cycle_weapon_fire_mode',
    category: 'combat',
    bindingIds: ['v_weapon_cycle_fire_mode'],
    label: 'Cycle weapon fire mode',
    keywords: ['fire mode', 'staggered fire', 'cycle fire'],
    reply: 'Fire mode.',
  ),
  IntentSpec(
    action: 'cycle_target',
    category: 'combat',
    bindingIds: ['v_target_cycle_all_fwd'],
    label: 'Cycle target',
    keywords: ['next target', 'cycle target', 'target next'],
    reply: 'Next target.',
  ),
  IntentSpec(
    action: 'cycle_hostile',
    category: 'combat',
    bindingIds: ['v_target_cycle_hostile_fwd'],
    label: 'Cycle hostile target',
    keywords: ['next hostile', 'cycle enemy', 'target enemy', 'nearest hostile'],
    reply: 'Next hostile.',
  ),
  IntentSpec(
    action: 'pin_target',
    category: 'combat',
    bindingIds: ['v_target_pin_selected_toggle'],
    label: 'Pin target',
    keywords: ['pin target', 'lock target', 'pin selected'],
    reply: 'Target pinned.',
  ),
  IntentSpec(
    action: 'unlock_target',
    category: 'combat',
    bindingIds: ['v_target_unlock_selected'],
    label: 'Unlock target',
    keywords: ['unlock target', 'drop target', 'clear target'],
    reply: 'Target cleared.',
  ),
  // ---- utility / scanning -------------------------------------------
  IntentSpec(
    action: 'scanning_mode',
    category: 'scanning',
    bindingIds: ['scanning_toggle'],
    label: 'Toggle scanning mode',
    keywords: ['scan mode', 'scanning mode', 'scanner'],
    reply: 'Scan mode.',
  ),
  IntentSpec(
    action: 'scan_ping',
    category: 'scanning',
    bindingIds: ['scanning_active_pulse'],
    label: 'Radar ping',
    keywords: ['ping', 'scan ping', 'radar ping', 'pulse', 'ping the area'],
    reply: 'Pinging.',
  ),
  IntentSpec(
    action: 'mining_mode',
    category: 'scanning',
    bindingIds: ['v_toggle_mining_mode'],
    label: 'Toggle mining mode',
    keywords: ['mining mode', 'mining', 'mine'],
    reply: 'Mining mode.',
  ),
  IntentSpec(
    action: 'salvage_mode',
    category: 'scanning',
    bindingIds: ['v_toggle_salvage_mode'],
    label: 'Toggle salvage mode',
    keywords: ['salvage mode', 'salvage', 'scraping'],
    reply: 'Salvage mode.',
  ),
  IntentSpec(
    action: 'salvage_gimbal',
    category: 'scanning',
    bindingIds: ['v_salvage_toggle_gimbal'],
    label: 'Toggle salvage gimbal',
    keywords: ['salvage gimbal', 'lock salvage beam'],
    reply: 'Gimbal toggled.',
  ),
  IntentSpec(
    action: 'toggle_radar_zoom',
    category: 'scanning',
    bindingIds: ['v_toggle_radar_zoom'],
    label: 'Toggle radar zoom',
    keywords: ['radar zoom', 'zoom radar', 'radar range'],
    reply: 'Radar zoom.',
  ),
  // ---- lights / ship state ----------------------------------------
  IntentSpec(
    action: 'toggle_lights',
    category: 'ship',
    bindingIds: ['v_lights'],
    label: 'Toggle ship lights',
    keywords: ['lights', 'ship lights', 'exterior lights'],
    reply: 'Lights toggled.',
  ),
  IntentSpec(
    action: 'toggle_night_vision',
    category: 'ship',
    bindingIds: ['v_headlights_mode'],
    label: 'Cycle headlight / night vision mode',
    keywords: ['night vision', 'light amplification', 'nvg', 'headlight mode'],
    reply: 'Headlights cycled.',
  ),
  IntentSpec(
    action: 'lock_doors',
    category: 'ship',
    bindingIds: ['v_lock_all_doors'],
    label: 'Lock / unlock doors',
    keywords: ['lock doors', 'unlock doors', 'seal the ship', 'doors'],
    reply: 'Doors locked.',
  ),
  IntentSpec(
    action: 'open_doors',
    category: 'ship',
    bindingIds: ['v_open_all_doors'],
    label: 'Open all doors',
    keywords: ['open doors', 'open the doors', 'open all doors', 'doors open'],
    reply: 'Doors open.',
  ),
  IntentSpec(
    action: 'close_doors',
    category: 'ship',
    bindingIds: ['v_close_all_doors'],
    label: 'Close all doors',
    keywords: ['close doors', 'close the doors', 'shut the doors', 'close all doors'],
    reply: 'Doors sealed.',
  ),
  // ---- HUD / apps ----------------------------------------------------
  IntentSpec(
    action: 'open_mobiglas',
    category: 'hud',
    bindingIds: ['v_hud_toggle_mobiglas'],
    label: 'Open mobiGlas',
    keywords: ['mobiglas', 'mobi glass', 'open mobi'],
    reply: 'mobiGlas.',
  ),
  IntentSpec(
    action: 'open_comms',
    category: 'hud',
    bindingIds: ['v_hud_comms_app'],
    label: 'Open comms',
    keywords: ['comms', 'communication', 'comm link'],
    reply: 'Comms open.',
  ),
  IntentSpec(
    action: 'toggle_chat',
    category: 'hud',
    bindingIds: ['v_hud_chat'],
    label: 'Toggle chat',
    keywords: ['chat', 'global chat', 'open chat'],
    reply: 'Chat toggled.',
  ),
  // ---- seat / bailout ---------------------------------------------
  IntentSpec(
    action: 'exit_seat',
    category: 'seat',
    bindingIds: ['v_toggle_seat'],
    label: 'Exit seat',
    keywords: ['exit seat', 'get up', 'leave the seat', 'stand up'],
    reply: 'Exiting seat.',
  ),
  IntentSpec(
    action: 'self_destruct',
    category: 'seat',
    bindingIds: ['v_self_destruct'],
    label: 'Self-destruct',
    keywords: ['self destruct', 'self-destruct', 'blow the ship', 'detonate'],
    reply: 'Self-destruct armed.',
  ),
  IntentSpec(
    action: 'eject',
    category: 'seat',
    bindingIds: ['v_eject'],
    label: 'Eject',
    keywords: ['eject', 'punch out', 'bail out', 'get me out'],
    reply: 'Ejecting.',
  ),
  IntentSpec(
    action: 'emergency_exit',
    category: 'seat',
    bindingIds: ['v_emergency_exit'],
    label: 'Emergency exit',
    keywords: ['emergency exit', 'force exit', 'climb out'],
    reply: 'Emergency exit.',
  ),
  // ---- on foot --------------------------------------------------
  IntentSpec(
    action: 'toggle_flashlight',
    category: 'onfoot',
    bindingIds: ['flashlight'],
    label: 'Toggle flashlight',
    keywords: ['flashlight', 'torch', 'headlamp'],
    reply: 'Light toggled.',
  ),
  IntentSpec(
    action: 'open_inventory',
    category: 'onfoot',
    bindingIds: ['personal_inventory'],
    label: 'Open personal inventory',
    keywords: ['inventory', 'personal inventory', 'open inventory', 'backpack'],
    reply: 'Inventory.',
  ),
  IntentSpec(
    action: 'interaction_mode',
    category: 'onfoot',
    bindingIds: ['interaction_mode'],
    label: 'Interaction mode',
    keywords: ['interaction mode', 'interact mode', 'pit'],
    reply: 'Interaction mode.',
  ),
  IntentSpec(
    action: 'reload_weapon',
    category: 'onfoot',
    bindingIds: ['reload'],
    label: 'Reload weapon',
    keywords: ['reload', 'mag', 'new magazine'],
    reply: 'Reloading.',
  ),
  IntentSpec(
    action: 'holster_weapon',
    category: 'onfoot',
    bindingIds: ['weapon_holster'],
    label: 'Holster weapon',
    keywords: ['holster', 'put weapon away', 'lower weapon'],
    reply: 'Holstered.',
  ),
  IntentSpec(
    action: 'throw_grenade',
    category: 'onfoot',
    bindingIds: ['throw_grenade'],
    label: 'Throw grenade',
    keywords: ['grenade', 'frag out', 'throw grenade'],
    reply: 'Grenade out.',
  ),
  // ---- linked-command macros -----------------------------------------
  // Shorthand phrases for a fixed sequence of existing actions above.
  IntentSpec(
    action: 'prep_for_takeoff',
    category: 'flight',
    bindingIds: ['v_flight_ready', 'v_atc_request'],
    label: 'Prep for takeoff',
    keywords: ['get ready to take off', 'ready for takeoff', 'prepare for takeoff', 'prep for departure', 'get ready to leave', 'get ready for departure'],
    reply: 'Prepping for departure.',
  ),
];

/// Fast lookups.
final Map<String, IntentSpec> kIntentByAction = <String, IntentSpec>{
  for (final IntentSpec s in kIntentCatalog) s.action: s,
};

/// All semantic action ids, for the LLM system prompt enum constraint.
List<String> get kIntentActionIds =>
    kIntentCatalog.map((IntentSpec s) => s.action).toList(growable: false);
