/// Static catalogue of semantic intents A.V.A understands for Star Citizen.
///
/// Single source of truth shared by:
///  * the Ollama system prompt generator (enumerates allowed `action` values),
///  * [FakeIntentParser] (keyword matching, offline fallback),
///  * the Tactical Core, which resolves [IntentSpec.bindingId] against the
///    active [KeybindRepository] (default keymap: `star_citizen_keybinds.json`).
library;

/// One recognised command.
class IntentSpec {
  const IntentSpec({
    required this.action,
    required this.bindingId,
    required this.label,
    required this.keywordsEn,
    required this.keywordsPt,
  });

  /// Semantic id emitted in [VoiceIntent.action].
  final String action;

  /// Flat keymap action id this resolves to (see `star_citizen_keybinds.json`).
  final String bindingId;

  final String label;

  /// Lowercase substrings that imply this intent (offline parser).
  final List<String> keywordsEn;
  final List<String> keywordsPt;
}

const List<IntentSpec> kIntentCatalog = <IntentSpec>[
  IntentSpec(
    action: 'toggle_landing_gear',
    bindingId: 'landing_gear_toggle',
    label: 'Toggle landing gear',
    keywordsEn: ['landing gear', 'gear up', 'gear down', 'raise gear', 'lower gear'],
    keywordsPt: ['trem de pouso', 'trem', 'recolher trem', 'baixar trem'],
  ),
  IntentSpec(
    action: 'request_atc',
    bindingId: 'request_landing_takeoff_atc',
    label: 'Request landing / takeoff (ATC)',
    keywordsEn: ['atc', 'request landing', 'request takeoff', 'permission to land', 'hangar'],
    keywordsPt: ['atc', 'pedir pouso', 'pedir decolagem', 'permissão para pousar', 'torre'],
  ),
  IntentSpec(
    action: 'toggle_vtol',
    bindingId: 'vtol_mode_toggle',
    label: 'Toggle VTOL',
    keywordsEn: ['vtol', 'hover mode'],
    keywordsPt: ['vtol', 'modo hover', 'modo pairar'],
  ),
  IntentSpec(
    action: 'toggle_lights',
    bindingId: 'ship_lights_toggle',
    label: 'Toggle ship lights',
    keywordsEn: ['lights', 'headlights', 'ship lights'],
    keywordsPt: ['luzes', 'faróis', 'luz da nave'],
  ),
  IntentSpec(
    action: 'toggle_night_vision',
    bindingId: 'night_vision_light_amp',
    label: 'Toggle night vision',
    keywordsEn: ['night vision', 'light amplification', 'nvg'],
    keywordsPt: ['visão noturna', 'amplificação de luz'],
  ),
  IntentSpec(
    action: 'toggle_power',
    bindingId: 'toggle_power_all',
    label: 'Toggle ship power',
    keywordsEn: ['ship power', 'power on', 'power off', 'toggle power'],
    keywordsPt: ['energia da nave', 'ligar nave', 'desligar nave', 'energia'],
  ),
  IntentSpec(
    action: 'flight_ready',
    bindingId: 'flight_systems_ready',
    label: 'Flight-ready sequence',
    keywordsEn: ['flight ready', 'spool up', 'ready for flight', 'startup', 'start the ship'],
    keywordsPt: ['pronto para voar', 'pronta para voo', 'ligar tudo', 'inicializar', 'liga a nave'],
  ),
  IntentSpec(
    action: 'toggle_engines',
    bindingId: 'toggle_engines',
    label: 'Toggle engines',
    keywordsEn: ['engines', 'toggle engines', 'engines on', 'engines off'],
    keywordsPt: ['motores', 'ligar motores', 'desligar motores'],
  ),
  IntentSpec(
    action: 'quantum_mode',
    bindingId: 'nav_quantum_mode_toggle',
    label: 'Toggle quantum / nav mode',
    keywordsEn: ['quantum', 'quantum mode', 'nav mode', 'quantum drive'],
    keywordsPt: ['quantum', 'modo quantum', 'modo de navegação', 'salto quântico'],
  ),
  IntentSpec(
    action: 'space_brake',
    bindingId: 'space_brake',
    label: 'Space brake',
    keywordsEn: ['brake', 'space brake', 'stop the ship', 'full stop'],
    keywordsPt: ['freio', 'freia', 'parar a nave', 'parada total'],
  ),
  IntentSpec(
    action: 'toggle_cruise_control',
    bindingId: 'cruise_control_toggle',
    label: 'Toggle cruise control',
    keywordsEn: ['cruise control', 'cruise'],
    keywordsPt: ['piloto automático', 'cruzeiro', 'controle de cruzeiro'],
  ),
  IntentSpec(
    action: 'power_to_weapons',
    bindingId: 'power_to_weapons',
    label: 'Divert power to weapons',
    keywordsEn: ['power to weapons', 'weapons power', 'divert to weapons'],
    keywordsPt: ['energia para armas', 'potência nas armas'],
  ),
  IntentSpec(
    action: 'power_to_engines',
    bindingId: 'power_to_engines',
    label: 'Divert power to engines',
    keywordsEn: ['power to engines', 'engine power', 'divert to engines'],
    keywordsPt: ['energia para motores', 'potência nos motores'],
  ),
  IntentSpec(
    action: 'power_to_shields',
    bindingId: 'power_to_shields',
    label: 'Divert power to shields',
    keywordsEn: ['power to shields', 'shield power', 'divert to shields'],
    keywordsPt: ['energia para escudos', 'potência nos escudos'],
  ),
  IntentSpec(
    action: 'reset_power',
    bindingId: 'reset_power_priority',
    label: 'Reset power priority',
    keywordsEn: ['reset power', 'balance power', 'even power', 'default power'],
    keywordsPt: ['resetar energia', 'equilibrar energia', 'energia padrão'],
  ),
  IntentSpec(
    action: 'toggle_shields',
    bindingId: 'shield_power_toggle',
    label: 'Toggle shields',
    keywordsEn: ['shields', 'shield', 'raise shields', 'drop shields', 'shields up', 'shields down'],
    keywordsPt: ['escudos', 'escudo', 'ativar escudos', 'baixar escudos', 'sobe escudo'],
  ),
  IntentSpec(
    action: 'launch_decoy',
    bindingId: 'launch_decoy_countermeasure',
    label: 'Launch decoy',
    keywordsEn: ['decoy', 'flare', 'launch decoy', 'countermeasure', 'flares'],
    keywordsPt: ['chamariz', 'flare', 'lançar chamariz', 'contramedida'],
  ),
  IntentSpec(
    action: 'launch_noise',
    bindingId: 'launch_noise_countermeasure',
    label: 'Launch noise',
    keywordsEn: ['noise', 'chaff', 'launch noise', 'jam'],
    keywordsPt: ['ruído', 'chaff', 'lançar ruído', 'interferência'],
  ),
  IntentSpec(
    action: 'scanning_mode',
    bindingId: 'scanning_mode_toggle',
    label: 'Toggle scanning mode',
    keywordsEn: ['scan mode', 'scanning mode', 'scanner'],
    keywordsPt: ['modo de escaneamento', 'modo scanner', 'escaneamento'],
  ),
  IntentSpec(
    action: 'scan_ping',
    bindingId: 'scanning_ping_hold',
    label: 'Radar ping',
    keywordsEn: ['ping', 'scan ping', 'radar ping', 'pulse', 'ping the area'],
    keywordsPt: ['ping', 'pulso de radar', 'varredura', 'dar um ping'],
  ),
  IntentSpec(
    action: 'mining_mode',
    bindingId: 'mining_mode_toggle',
    label: 'Toggle mining mode',
    keywordsEn: ['mining mode', 'mining', 'mine'],
    keywordsPt: ['modo mineração', 'mineração', 'minerar'],
  ),
  IntentSpec(
    action: 'toggle_flashlight',
    bindingId: 'toggle_flashlight',
    label: 'Toggle flashlight',
    keywordsEn: ['flashlight', 'torch', 'light'],
    keywordsPt: ['lanterna', 'luz'],
  ),
  IntentSpec(
    action: 'lock_doors',
    bindingId: 'lock_unlock_doors',
    label: 'Lock / unlock doors',
    keywordsEn: ['lock doors', 'unlock doors', 'seal the ship', 'doors'],
    keywordsPt: ['trancar portas', 'destrancar portas', 'trancar a nave', 'portas'],
  ),
  IntentSpec(
    action: 'self_destruct',
    bindingId: 'vehicle_self_destruct_hold',
    label: 'Self-destruct',
    keywordsEn: ['self destruct', 'self-destruct', 'blow the ship', 'detonate'],
    keywordsPt: ['autodestruição', 'auto destruir', 'explodir a nave', 'detonar'],
  ),
  IntentSpec(
    action: 'eject',
    bindingId: 'emergency_eject',
    label: 'Eject',
    keywordsEn: ['eject', 'punch out', 'bail out', 'get me out'],
    keywordsPt: ['ejetar', 'ejeção', 'saltar da nave', 'me tira daqui'],
  ),
];

/// Fast lookups.
final Map<String, IntentSpec> kIntentByAction = <String, IntentSpec>{
  for (final IntentSpec s in kIntentCatalog) s.action: s,
};

/// All semantic action ids, for the LLM system prompt enum constraint.
List<String> get kIntentActionIds =>
    kIntentCatalog.map((IntentSpec s) => s.action).toList(growable: false);
