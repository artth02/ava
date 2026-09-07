/// Static catalogue of semantic intents A.V.A understands for Star Citizen.
///
/// Single source of truth shared by:
///  * the Ollama system prompt generator (enumerates allowed `action` values),
///  * [FakeIntentParser] (keyword matching, offline fallback),
///  * the Tactical Core, which resolves [IntentSpec.bindingId] against the
///    active [KeybindRepository] and speaks [IntentSpec.reply] after the
///    keystroke lands.
///
/// [bindingId] is the **CIG-canonical action name** (as in `defaultProfile.xml`
/// / a player's `actionmaps.xml`), so a player's rebinds merge over the bundled
/// defaults by the same key. Keep it in sync with
/// `assets/defaults/star_citizen_keybinds.json` — `default_keymap_repository_test`
/// asserts every id resolves there.
library;

import 'entities/voice_intent.dart';

/// One recognised command.
class IntentSpec {
  const IntentSpec({
    required this.action,
    required this.bindingId,
    required this.label,
    required this.keywordsEn,
    required this.keywordsPt,
    required this.replyEn,
    required this.replyPt,
  });

  /// Semantic id emitted in [VoiceIntent.action].
  final String action;

  /// CIG-canonical action name this resolves to.
  final String bindingId;

  /// Short English label for the console / bindings UI.
  final String label;

  /// Lowercase substrings that imply this intent (offline parser).
  final List<String> keywordsEn;
  final List<String> keywordsPt;

  /// Spoken confirmation, said *after* the keystroke is injected.
  final String replyEn;
  final String replyPt;

  String reply(IntentLanguage language) =>
      language == IntentLanguage.pt ? replyPt : replyEn;
}

const List<IntentSpec> kIntentCatalog = <IntentSpec>[
  // ---- flight state ------------------------------------------------------
  IntentSpec(
    action: 'flight_ready',
    bindingId: 'v_flight_ready',
    label: 'Flight-ready sequence',
    keywordsEn: ['flight ready', 'spool up', 'ready for flight', 'startup', 'start the ship'],
    keywordsPt: ['pronto para voar', 'pronta para voo', 'ligar tudo', 'inicializar', 'liga a nave'],
    replyEn: 'Flight systems online.',
    replyPt: 'Sistemas de voo online.',
  ),
  IntentSpec(
    action: 'toggle_power',
    bindingId: 'v_toggle_power',
    label: 'Toggle ship power',
    keywordsEn: ['ship power', 'power on', 'power off', 'toggle power', 'all power'],
    keywordsPt: ['energia da nave', 'ligar nave', 'desligar nave', 'energia'],
    replyEn: 'Main power toggled.',
    replyPt: 'Energia principal alternada.',
  ),
  IntentSpec(
    action: 'request_atc',
    bindingId: 'v_atc_request',
    label: 'Request landing / takeoff (ATC)',
    keywordsEn: ['atc', 'request landing', 'request takeoff', 'permission to land', 'hangar'],
    keywordsPt: ['atc', 'pedir pouso', 'pedir decolagem', 'permissão para pousar', 'torre'],
    replyEn: 'Landing request sent to control.',
    replyPt: 'Solicitação de pouso enviada à torre.',
  ),
  IntentSpec(
    action: 'toggle_landing_gear',
    bindingId: 'v_toggle_landing_gear',
    label: 'Toggle landing gear',
    keywordsEn: ['landing gear', 'gear up', 'gear down', 'raise gear', 'lower gear'],
    keywordsPt: ['trem de pouso', 'trem', 'recolher trem', 'baixar trem'],
    replyEn: 'Landing gear cycled.',
    replyPt: 'Trem de pouso acionado.',
  ),
  IntentSpec(
    action: 'autoland',
    bindingId: 'v_autoland',
    label: 'Auto-land',
    keywordsEn: ['auto land', 'autoland', 'land the ship', 'automatic landing'],
    keywordsPt: ['pouso automático', 'pousar sozinho', 'auto pouso'],
    replyEn: 'Auto-landing engaged.',
    replyPt: 'Pouso automático ativado.',
  ),
  IntentSpec(
    action: 'toggle_vtol',
    bindingId: 'v_toggle_vtol',
    label: 'Toggle VTOL',
    keywordsEn: ['vtol', 'hover mode'],
    keywordsPt: ['vtol', 'modo hover', 'modo pairar'],
    replyEn: 'VTOL mode toggled.',
    replyPt: 'Modo VTOL alternado.',
  ),
  // ---- flight movement --------------------------------------------------
  IntentSpec(
    action: 'space_brake',
    bindingId: 'v_space_brake',
    label: 'Space brake',
    keywordsEn: ['brake', 'space brake', 'stop the ship', 'full stop'],
    keywordsPt: ['freio', 'freia', 'parar a nave', 'parada total'],
    replyEn: 'Braking to a stop.',
    replyPt: 'Freando até parar.',
  ),
  IntentSpec(
    action: 'afterburner',
    bindingId: 'v_afterburner',
    label: 'Afterburner / boost',
    keywordsEn: ['afterburner', 'boost', 'burn', 'full throttle'],
    keywordsPt: ['pós-combustor', 'turbo', 'acelerar tudo', 'impulso'],
    replyEn: 'Afterburner lit.',
    replyPt: 'Pós-combustor ligado.',
  ),
  IntentSpec(
    action: 'toggle_cruise_control',
    bindingId: 'v_ifcs_toggle_cruise_control',
    label: 'Toggle cruise control',
    keywordsEn: ['cruise control', 'cruise'],
    keywordsPt: ['piloto automático', 'cruzeiro', 'controle de cruzeiro'],
    replyEn: 'Cruise control toggled.',
    replyPt: 'Controle de cruzeiro alternado.',
  ),
  IntentSpec(
    action: 'toggle_decoupled',
    bindingId: 'v_ifcs_toggle_vector_decoupling',
    label: 'Toggle decoupled mode',
    keywordsEn: ['decoupled', 'decouple', 'coupled mode', 'vector decoupling'],
    keywordsPt: ['desacoplado', 'desacoplar', 'modo acoplado'],
    replyEn: 'Decoupled mode toggled.',
    replyPt: 'Modo desacoplado alternado.',
  ),
  // ---- quantum ---------------------------------------------------------
  IntentSpec(
    action: 'quantum_mode',
    bindingId: 'v_toggle_qdrive_engagement',
    label: 'Toggle quantum / nav mode',
    keywordsEn: ['quantum', 'quantum mode', 'nav mode', 'quantum drive'],
    keywordsPt: ['quantum', 'modo quantum', 'modo de navegação'],
    replyEn: 'Quantum mode toggled.',
    replyPt: 'Modo quantum alternado.',
  ),
  IntentSpec(
    action: 'quantum_jump',
    bindingId: 'v_toggle_qdrive_spooling',
    label: 'Spool / engage quantum drive',
    keywordsEn: ['spool', 'jump', 'engage quantum', 'quantum jump', 'quantum travel'],
    keywordsPt: ['carregar quantum', 'saltar', 'engatar quantum', 'salto quântico', 'viagem quântica'],
    replyEn: 'Quantum drive spooling.',
    replyPt: 'Motor quântico carregando.',
  ),
  // ---- power triangle -------------------------------------------------
  IntentSpec(
    action: 'power_to_weapons',
    bindingId: 'v_power_first_preset',
    label: 'Divert power to weapons',
    keywordsEn: ['power to weapons', 'weapons power', 'divert to weapons'],
    keywordsPt: ['energia para armas', 'potência nas armas'],
    replyEn: 'Power diverted to weapons.',
    replyPt: 'Energia desviada para as armas.',
  ),
  IntentSpec(
    action: 'power_to_engines',
    bindingId: 'v_power_second_preset',
    label: 'Divert power to engines',
    keywordsEn: ['power to engines', 'engine power', 'divert to engines'],
    keywordsPt: ['energia para motores', 'potência nos motores'],
    replyEn: 'Power diverted to engines.',
    replyPt: 'Energia desviada para os motores.',
  ),
  IntentSpec(
    action: 'power_to_shields',
    bindingId: 'v_power_third_preset',
    label: 'Divert power to shields',
    keywordsEn: ['power to shields', 'shield power', 'divert to shields'],
    keywordsPt: ['energia para escudos', 'potência nos escudos'],
    replyEn: 'Power diverted to shields.',
    replyPt: 'Energia desviada para os escudos.',
  ),
  IntentSpec(
    action: 'reset_power',
    bindingId: 'v_power_reset_priority',
    label: 'Reset power priority',
    keywordsEn: ['reset power', 'balance power', 'even power', 'default power'],
    keywordsPt: ['resetar energia', 'equilibrar energia', 'energia padrão'],
    replyEn: 'Power distribution balanced.',
    replyPt: 'Distribuição de energia equilibrada.',
  ),
  IntentSpec(
    action: 'toggle_engines',
    bindingId: 'v_toggle_power_thrusters',
    label: 'Toggle thruster power',
    keywordsEn: ['engines', 'thrusters', 'toggle engines', 'engine power off'],
    keywordsPt: ['motores', 'propulsores', 'desligar motores'],
    replyEn: 'Thruster power toggled.',
    replyPt: 'Energia dos propulsores alternada.',
  ),
  IntentSpec(
    action: 'toggle_weapons_power',
    bindingId: 'v_toggle_power_weapons',
    label: 'Toggle weapon power',
    keywordsEn: ['weapons power', 'toggle weapons', 'guns off', 'guns online'],
    keywordsPt: ['energia das armas', 'ligar armas', 'desligar armas'],
    replyEn: 'Weapon power toggled.',
    replyPt: 'Energia das armas alternada.',
  ),
  IntentSpec(
    action: 'toggle_shields',
    bindingId: 'v_toggle_power_shields',
    label: 'Toggle shield power',
    keywordsEn: ['shields', 'shield', 'raise shields', 'drop shields', 'shields up', 'shields down'],
    keywordsPt: ['escudos', 'escudo', 'ativar escudos', 'baixar escudos', 'sobe escudo'],
    replyEn: 'Shield power toggled.',
    replyPt: 'Energia dos escudos alternada.',
  ),
  IntentSpec(
    action: 'shields_front',
    bindingId: 'v_shield_raise_level_front',
    label: 'Boost front shields',
    keywordsEn: ['front shields', 'shields forward', 'angle shields front'],
    keywordsPt: ['escudo frontal', 'escudos na frente'],
    replyEn: 'Shields angled forward.',
    replyPt: 'Escudos reforçados à frente.',
  ),
  IntentSpec(
    action: 'shields_back',
    bindingId: 'v_shield_raise_level_back',
    label: 'Boost rear shields',
    keywordsEn: ['rear shields', 'back shields', 'shields aft'],
    keywordsPt: ['escudo traseiro', 'escudos atrás'],
    replyEn: 'Shields angled aft.',
    replyPt: 'Escudos reforçados atrás.',
  ),
  IntentSpec(
    action: 'reset_shield_balance',
    bindingId: 'v_shield_reset_balance',
    label: 'Reset shield balance',
    keywordsEn: ['balance shields', 'even shields', 'reset shields'],
    keywordsPt: ['equilibrar escudos', 'balancear escudos'],
    replyEn: 'Shields balanced.',
    replyPt: 'Escudos equilibrados.',
  ),
  // ---- combat ---------------------------------------------------------
  IntentSpec(
    action: 'launch_decoy',
    bindingId: 'v_weapon_countermeasure_decoy_launch',
    label: 'Launch decoy',
    keywordsEn: ['decoy', 'flare', 'launch decoy', 'countermeasure', 'flares'],
    keywordsPt: ['chamariz', 'flare', 'lançar chamariz', 'contramedida'],
    replyEn: 'Decoy away.',
    replyPt: 'Chamariz lançado.',
  ),
  IntentSpec(
    action: 'launch_noise',
    bindingId: 'v_weapon_countermeasure_noise_launch',
    label: 'Launch noise',
    keywordsEn: ['noise', 'chaff', 'launch noise', 'jam'],
    keywordsPt: ['ruído', 'chaff', 'lançar ruído', 'interferência'],
    replyEn: 'Noise deployed.',
    replyPt: 'Ruído lançado.',
  ),
  IntentSpec(
    action: 'gimbal_lock',
    bindingId: 'v_toggle_gimballock',
    label: 'Toggle gimbal lock',
    keywordsEn: ['gimbal lock', 'gimbal', 'fixed weapons', 'lock guns'],
    keywordsPt: ['travar mira', 'gimbal', 'armas fixas'],
    replyEn: 'Gimbal lock toggled.',
    replyPt: 'Trava de mira alternada.',
  ),
  IntentSpec(
    action: 'cycle_weapon_fire_mode',
    bindingId: 'v_weapon_cycle_fire_mode',
    label: 'Cycle weapon fire mode',
    keywordsEn: ['fire mode', 'staggered fire', 'cycle fire'],
    keywordsPt: ['modo de disparo', 'disparo alternado'],
    replyEn: 'Fire mode changed.',
    replyPt: 'Modo de disparo alterado.',
  ),
  IntentSpec(
    action: 'cycle_target',
    bindingId: 'v_target_cycle_all_fwd',
    label: 'Cycle target',
    keywordsEn: ['next target', 'cycle target', 'target next'],
    keywordsPt: ['próximo alvo', 'alternar alvo', 'trocar alvo'],
    replyEn: 'Target cycled.',
    replyPt: 'Alvo alternado.',
  ),
  IntentSpec(
    action: 'cycle_hostile',
    bindingId: 'v_target_cycle_hostile_fwd',
    label: 'Cycle hostile target',
    keywordsEn: ['next hostile', 'cycle enemy', 'target enemy', 'nearest hostile'],
    keywordsPt: ['próximo hostil', 'alternar inimigo', 'mirar inimigo'],
    replyEn: 'Locking the next hostile.',
    replyPt: 'Travando no próximo hostil.',
  ),
  IntentSpec(
    action: 'pin_target',
    bindingId: 'v_target_pin_selected_toggle',
    label: 'Pin target',
    keywordsEn: ['pin target', 'lock target', 'pin selected'],
    keywordsPt: ['fixar alvo', 'travar alvo'],
    replyEn: 'Target pinned.',
    replyPt: 'Alvo fixado.',
  ),
  IntentSpec(
    action: 'unlock_target',
    bindingId: 'v_target_unlock_selected',
    label: 'Unlock target',
    keywordsEn: ['unlock target', 'drop target', 'clear target'],
    keywordsPt: ['soltar alvo', 'liberar alvo', 'limpar alvo'],
    replyEn: 'Target released.',
    replyPt: 'Alvo liberado.',
  ),
  // ---- utility / scanning -------------------------------------------
  IntentSpec(
    action: 'scanning_mode',
    bindingId: 'scanning_toggle',
    label: 'Toggle scanning mode',
    keywordsEn: ['scan mode', 'scanning mode', 'scanner'],
    keywordsPt: ['modo de escaneamento', 'modo scanner', 'escaneamento'],
    replyEn: 'Scanning mode toggled.',
    replyPt: 'Modo de escaneamento alternado.',
  ),
  IntentSpec(
    action: 'scan_ping',
    bindingId: 'scanning_active_pulse',
    label: 'Radar ping',
    keywordsEn: ['ping', 'scan ping', 'radar ping', 'pulse', 'ping the area'],
    keywordsPt: ['ping', 'pulso de radar', 'varredura', 'dar um ping'],
    replyEn: 'Ping sent.',
    replyPt: 'Pulso enviado.',
  ),
  IntentSpec(
    action: 'mining_mode',
    bindingId: 'v_toggle_mining_mode',
    label: 'Toggle mining mode',
    keywordsEn: ['mining mode', 'mining', 'mine'],
    keywordsPt: ['modo mineração', 'mineração', 'minerar'],
    replyEn: 'Mining mode toggled.',
    replyPt: 'Modo de mineração alternado.',
  ),
  IntentSpec(
    action: 'salvage_mode',
    bindingId: 'v_toggle_salvage_mode',
    label: 'Toggle salvage mode',
    keywordsEn: ['salvage mode', 'salvage', 'scraping'],
    keywordsPt: ['modo salvamento', 'salvamento', 'raspagem'],
    replyEn: 'Salvage mode toggled.',
    replyPt: 'Modo de salvamento alternado.',
  ),
  IntentSpec(
    action: 'salvage_gimbal',
    bindingId: 'v_salvage_toggle_gimbal',
    label: 'Toggle salvage gimbal',
    keywordsEn: ['salvage gimbal', 'lock salvage beam'],
    keywordsPt: ['gimbal de salvamento', 'travar feixe'],
    replyEn: 'Salvage gimbal toggled.',
    replyPt: 'Gimbal de salvamento alternado.',
  ),
  IntentSpec(
    action: 'toggle_radar_zoom',
    bindingId: 'v_toggle_radar_zoom',
    label: 'Toggle radar zoom',
    keywordsEn: ['radar zoom', 'zoom radar', 'radar range'],
    keywordsPt: ['zoom do radar', 'alcance do radar'],
    replyEn: 'Radar zoom toggled.',
    replyPt: 'Zoom do radar alternado.',
  ),
  // ---- lights / ship state ----------------------------------------
  IntentSpec(
    action: 'toggle_lights',
    bindingId: 'v_lights',
    label: 'Toggle ship lights',
    keywordsEn: ['lights', 'ship lights', 'exterior lights'],
    keywordsPt: ['luzes', 'luz da nave', 'luzes externas'],
    replyEn: 'Ship lights toggled.',
    replyPt: 'Luzes da nave alternadas.',
  ),
  IntentSpec(
    action: 'toggle_night_vision',
    bindingId: 'v_headlights_mode',
    label: 'Cycle headlight / night vision mode',
    keywordsEn: ['night vision', 'light amplification', 'nvg', 'headlight mode'],
    keywordsPt: ['visão noturna', 'amplificação de luz', 'modo do farol'],
    replyEn: 'Headlight mode cycled.',
    replyPt: 'Modo do farol alternado.',
  ),
  IntentSpec(
    action: 'lock_doors',
    bindingId: 'v_lock_all_doors',
    label: 'Lock / unlock doors',
    keywordsEn: ['lock doors', 'unlock doors', 'seal the ship', 'doors'],
    keywordsPt: ['trancar portas', 'destrancar portas', 'trancar a nave', 'portas'],
    replyEn: 'Doors locked.',
    replyPt: 'Portas trancadas.',
  ),
  // ---- HUD / apps ----------------------------------------------------
  IntentSpec(
    action: 'open_mobiglas',
    bindingId: 'v_hud_toggle_mobiglas',
    label: 'Open mobiGlas',
    keywordsEn: ['mobiglas', 'mobi glass', 'open mobi'],
    keywordsPt: ['mobiglas', 'abrir mobi'],
    replyEn: 'Opening mobiGlas.',
    replyPt: 'Abrindo o mobiGlas.',
  ),
  IntentSpec(
    action: 'open_comms',
    bindingId: 'v_hud_comms_app',
    label: 'Open comms',
    keywordsEn: ['comms', 'communication', 'comm link'],
    keywordsPt: ['comunicação', 'comms', 'rádio'],
    replyEn: 'Comms open.',
    replyPt: 'Comunicação aberta.',
  ),
  IntentSpec(
    action: 'toggle_chat',
    bindingId: 'v_hud_chat',
    label: 'Toggle chat',
    keywordsEn: ['chat', 'global chat', 'open chat'],
    keywordsPt: ['chat', 'bate-papo', 'conversa'],
    replyEn: 'Chat toggled.',
    replyPt: 'Chat alternado.',
  ),
  // ---- seat / bailout ---------------------------------------------
  IntentSpec(
    action: 'exit_seat',
    bindingId: 'v_toggle_seat',
    label: 'Exit seat',
    keywordsEn: ['exit seat', 'get up', 'leave the seat', 'stand up'],
    keywordsPt: ['sair do assento', 'levantar', 'sair da cadeira'],
    replyEn: 'Leaving the seat.',
    replyPt: 'Saindo do assento.',
  ),
  IntentSpec(
    action: 'self_destruct',
    bindingId: 'v_self_destruct',
    label: 'Self-destruct',
    keywordsEn: ['self destruct', 'self-destruct', 'blow the ship', 'detonate'],
    keywordsPt: ['autodestruição', 'auto destruir', 'explodir a nave', 'detonar'],
    replyEn: 'Self-destruct armed.',
    replyPt: 'Autodestruição armada.',
  ),
  IntentSpec(
    action: 'eject',
    bindingId: 'v_eject',
    label: 'Eject',
    keywordsEn: ['eject', 'punch out', 'bail out', 'get me out'],
    keywordsPt: ['ejetar', 'ejeção', 'saltar da nave', 'me tira daqui'],
    replyEn: 'Ejecting.',
    replyPt: 'Ejetando.',
  ),
  IntentSpec(
    action: 'emergency_exit',
    bindingId: 'v_emergency_exit',
    label: 'Emergency exit',
    keywordsEn: ['emergency exit', 'force exit', 'climb out'],
    keywordsPt: ['saída de emergência', 'sair à força'],
    replyEn: 'Emergency exit.',
    replyPt: 'Saída de emergência.',
  ),
  // ---- on foot --------------------------------------------------
  IntentSpec(
    action: 'toggle_flashlight',
    bindingId: 'flashlight',
    label: 'Toggle flashlight',
    keywordsEn: ['flashlight', 'torch', 'headlamp'],
    keywordsPt: ['lanterna', 'luz de cabeça'],
    replyEn: 'Flashlight toggled.',
    replyPt: 'Lanterna alternada.',
  ),
  IntentSpec(
    action: 'open_inventory',
    bindingId: 'personal_inventory',
    label: 'Open personal inventory',
    keywordsEn: ['inventory', 'personal inventory', 'open inventory', 'backpack'],
    keywordsPt: ['inventário', 'mochila', 'abrir inventário'],
    replyEn: 'Opening your inventory.',
    replyPt: 'Abrindo o inventário.',
  ),
  IntentSpec(
    action: 'interaction_mode',
    bindingId: 'interaction_mode',
    label: 'Interaction mode',
    keywordsEn: ['interaction mode', 'interact mode', 'pit'],
    keywordsPt: ['modo de interação', 'modo interagir'],
    replyEn: 'Interaction mode toggled.',
    replyPt: 'Modo de interação alternado.',
  ),
  IntentSpec(
    action: 'reload_weapon',
    bindingId: 'reload',
    label: 'Reload weapon',
    keywordsEn: ['reload', 'mag', 'new magazine'],
    keywordsPt: ['recarregar', 'pente', 'novo carregador'],
    replyEn: 'Reloading.',
    replyPt: 'Recarregando.',
  ),
  IntentSpec(
    action: 'holster_weapon',
    bindingId: 'weapon_holster',
    label: 'Holster weapon',
    keywordsEn: ['holster', 'put weapon away', 'lower weapon'],
    keywordsPt: ['guardar arma', 'coldre', 'abaixar arma'],
    replyEn: 'Weapon holstered.',
    replyPt: 'Arma guardada.',
  ),
  IntentSpec(
    action: 'throw_grenade',
    bindingId: 'throw_grenade',
    label: 'Throw grenade',
    keywordsEn: ['grenade', 'frag out', 'throw grenade'],
    keywordsPt: ['granada', 'lançar granada'],
    replyEn: 'Grenade out.',
    replyPt: 'Granada lançada.',
  ),
];

/// Fast lookups.
final Map<String, IntentSpec> kIntentByAction = <String, IntentSpec>{
  for (final IntentSpec s in kIntentCatalog) s.action: s,
};

/// All semantic action ids, for the LLM system prompt enum constraint.
List<String> get kIntentActionIds =>
    kIntentCatalog.map((IntentSpec s) => s.action).toList(growable: false);
