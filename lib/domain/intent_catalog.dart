/// Static catalogue of semantic intents A.V.A understands for Star Citizen.
///
/// This is the single source of truth shared by three consumers:
///  * the Ollama system prompt generator (enumerates allowed `action` values),
///  * [FakeIntentParser] (keyword matching, offline fallback),
///  * the Tactical Core (maps `action` -> Star Citizen binding string).
///
/// Keep entries minimal and verifiable. Expand per game via GameProfile later.
library;

/// One recognised command.
class IntentSpec {
  const IntentSpec({
    required this.action,
    required this.scBinding,
    required this.label,
    required this.keywordsEn,
    required this.keywordsPt,
  });

  /// Semantic id emitted in [VoiceIntent.action].
  final String action;

  /// Star Citizen `actionmaps.xml` binding name this resolves to.
  final String scBinding;

  final String label;

  /// Lowercase substrings that imply this intent (offline parser).
  final List<String> keywordsEn;
  final List<String> keywordsPt;
}

const List<IntentSpec> kIntentCatalog = <IntentSpec>[
  IntentSpec(
    action: 'toggle_landing_gear',
    scBinding: 'v_toggle_landing_gear',
    label: 'Toggle landing gear',
    keywordsEn: ['landing gear', 'gear up', 'gear down', 'raise gear', 'lower gear'],
    keywordsPt: ['trem de pouso', 'trem', 'recolher trem', 'baixar trem'],
  ),
  IntentSpec(
    action: 'toggle_vtol',
    scBinding: 'v_toggle_vtol',
    label: 'Toggle VTOL',
    keywordsEn: ['vtol', 'hover mode'],
    keywordsPt: ['vtol', 'modo hover', 'modo pairar'],
  ),
  IntentSpec(
    action: 'toggle_lights',
    scBinding: 'v_lights',
    label: 'Toggle ship lights',
    keywordsEn: ['lights', 'headlights', 'ship lights'],
    keywordsPt: ['luzes', 'faróis', 'luz da nave'],
  ),
  IntentSpec(
    action: 'toggle_power',
    scBinding: 'v_toggle_power',
    label: 'Toggle ship power',
    keywordsEn: ['ship power', 'power on', 'power off', 'toggle power'],
    keywordsPt: ['energia da nave', 'ligar nave', 'desligar nave', 'energia'],
  ),
  IntentSpec(
    action: 'toggle_engines',
    scBinding: 'v_toggle_qdrive_engagement',
    label: 'Engage / disengage quantum drive',
    keywordsEn: ['quantum', 'quantum drive', 'engage quantum', 'jump'],
    keywordsPt: ['quantum', 'salto quântico', 'engatar quantum', 'saltar'],
  ),
  IntentSpec(
    action: 'flight_ready',
    scBinding: 'v_flight_ready',
    label: 'Flight-ready sequence',
    keywordsEn: ['flight ready', 'spool up', 'ready for flight', 'startup'],
    keywordsPt: ['pronto para voar', 'pronta para voo', 'ligar tudo', 'inicializar'],
  ),
  IntentSpec(
    action: 'toggle_shields',
    scBinding: 'v_toggle_all_shields',
    label: 'Toggle all shields',
    keywordsEn: ['shields', 'shield', 'raise shields', 'drop shields'],
    keywordsPt: ['escudos', 'escudo', 'ativar escudos', 'baixar escudos'],
  ),
  IntentSpec(
    action: 'self_destruct',
    scBinding: 'v_self_destruct',
    label: 'Self-destruct',
    keywordsEn: ['self destruct', 'self-destruct', 'blow the ship'],
    keywordsPt: ['autodestruição', 'auto destruir', 'explodir a nave'],
  ),
  IntentSpec(
    action: 'eject',
    scBinding: 'v_eject',
    label: 'Eject',
    keywordsEn: ['eject', 'punch out', 'bail out'],
    keywordsPt: ['ejetar', 'ejeção', 'saltar da nave'],
  ),
  IntentSpec(
    action: 'scan_ping',
    scBinding: 'scanning_active_pulse',
    label: 'Radar ping',
    keywordsEn: ['ping', 'scan ping', 'radar ping', 'pulse'],
    keywordsPt: ['ping', 'pulso de radar', 'escanear', 'varredura'],
  ),
];

/// Fast lookups.
final Map<String, IntentSpec> kIntentByAction = <String, IntentSpec>{
  for (final IntentSpec s in kIntentCatalog) s.action: s,
};

/// All semantic action ids, for the LLM system prompt enum constraint.
List<String> get kIntentActionIds =>
    kIntentCatalog.map((IntentSpec s) => s.action).toList(growable: false);
