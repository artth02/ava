/// What a lore question asks *about* ("mass", "where it's mined") — the
/// attribute the answer should lead with. One table drives both halves of the
/// pipeline: [QuestionParser] maps question phrasing onto attributes, and
/// `DriftLoreRepository` writes candidate facts under [LoreAttribute.key] so
/// the two can't drift apart.
library;

enum LoreAttribute {
  mass('mass', 'mass', ['mass', 'weight', 'weigh', 'weighs', 'heavy']),
  range('range', 'range', ['range', 'reach', 'how far']),
  rateOfFire('rate of fire', 'rate of fire',
      ['rate of fire', 'fire rate', 'rpm', 'rounds per minute']),
  dps('dps', 'DPS', ['dps', 'damage']),
  speed('speed', 'speed', ['speed', 'top speed', 'fast', 'scm']),
  shield('shield', 'shield', ['shield hp', 'shield', 'shields']),
  hull('hull health', 'hull health', ['hull health', 'hull', 'health', 'hp', 'hit points']),
  quantumSpeed('quantum speed', 'quantum speed', ['quantum speed', 'quantum']),
  radarSignature('radar signature', 'radar signature',
      ['radar signature', 'radar', 'signature', 'emission', 'emissions']),
  radarCrossSection('radar cross-section', 'radar cross-section',
      ['cross section', 'radar cross section']),
  // Shares "radar signature"/"radar"/"signature" with [radarSignature] on
  // purpose — see [kAlternativeAttributes].
  scannerSignal('scanner signal', 'scanner signal', [
    'scanner signal', 'scan signature', 'radar signature', 'scanner', 'scan', 'signal',
    'signature', 'radar', 'code',
  ]),
  instability('mining instability', 'instability', ['instability', 'unstable', 'stability']),
  resistance('mining resistance', 'resistance', ['resistance', 'resistant']),
  rarity('rarity', 'rarity', ['rarity', 'rare']),
  size('size', 'size', ['size', 'how big']),
  grade('grade', 'grade', ['grade']),
  manufacturer('manufacturer', 'manufacturer',
      ['manufacturer', 'made by', 'who makes', 'who built', 'maker', 'brand']),
  crew('crew', 'crew', ['crew', 'seats']),
  cargo('cargo', 'cargo', ['cargo', 'scu']),
  loadout('loadout', 'loadout', [
    'loadout', 'components', 'component', 'parts', 'equipped', 'equipment',
    'weapons', 'hardpoints', 'hardpoint', 'fitted',
  ]),

  /// Not a candidate fact — answered from [LoreContext.mineSites]/listings.
  location(null, 'location', [
    'where', 'located', 'location', 'found', 'find', 'mine', 'mined', 'mining', 'spawn',
  ]),

  /// Not a candidate fact — answered from [LoreContext.listings].
  price(null, 'price', [
    'price', 'prices', 'cost', 'costs', 'buy', 'sell', 'sold', 'purchase', 'auec',
  ]);

  const LoreAttribute(this.key, this.label, this.phrases);

  /// The `LoreCandidate.facts` key this attribute reads, or null for the
  /// place attributes ([location], [price]) answered from context lists.
  final String? key;

  /// How the answer names it ("I don't have *mass* data for ...").
  final String label;

  /// Normalized question phrasings (lowercase, `normalizeName` shape).
  final List<String> phrases;

  bool get isFact => key != null;

  /// [key] for a fact attribute — throws for [location]/[price], which are
  /// never written as a candidate fact.
  String get factKey => key ?? (throw StateError('$name is not a candidate fact'));

  /// Fact keys to try, in order — [loadout] falls back to the static
  /// hardpoint summary when the per-port loadout wasn't fetched.
  List<String> get factKeys => switch (this) {
        loadout => const ['loadout', 'hardpoints'],
        _ => key == null ? const [] : [key!],
      };

  /// First present value among [factKeys] in [facts], or null.
  String? valueIn(Map<String, String> facts) {
    for (final k in factKeys) {
      final v = facts[k];
      if (v != null && v.isNotEmpty) return v;
    }
    return null;
  }
}

/// Attributes one phrase can mean depending on the entity: "radar" /
/// "signature" is a ship's EM/IR signature but a rock's scanner signal. The
/// answer uses whichever member the candidate actually has, and only calls
/// the group missing when none is present.
const List<Set<LoreAttribute>> kAlternativeAttributes = [
  {LoreAttribute.radarSignature, LoreAttribute.scannerSignal},
];

final _phraseIndex = [
  for (final a in LoreAttribute.values)
    for (final p in a.phrases) (phrase: p, attribute: a),
]..sort((x, y) => y.phrase.split(' ').length.compareTo(x.phrase.split(' ').length));

/// Attributes named in [normalized] (already `normalizeName`d, with entity
/// names and slot text blanked out by the caller). Longest phrase first, and
/// a matched span is consumed so "quantum speed" doesn't also count as
/// "speed". Every attribute a matched phrase maps to is returned — a phrase
/// shared by several ("radar") yields all of them.
Set<LoreAttribute> matchAttributes(String normalized) {
  var text = ' $normalized ';
  final out = <LoreAttribute>{};
  final consumed = <String>{};
  for (final entry in _phraseIndex) {
    final needle = ' ${entry.phrase} ';
    if (text.contains(needle)) {
      out.add(entry.attribute);
      consumed.add(entry.phrase);
    } else if (consumed.contains(entry.phrase)) {
      // Same phrase, second attribute ("radar" -> radarSignature, then
      // scannerSignal): the span was already blanked by the first.
      out.add(entry.attribute);
    }
    if (consumed.contains(entry.phrase)) {
      text = text.replaceAll(needle, ' ${' ' * entry.phrase.length} ');
    }
  }
  return out;
}
