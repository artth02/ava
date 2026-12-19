/// What a lore question asks *about* ("mass", "where it's mined") — the
/// attribute the answer should lead with. One table drives both halves of the
/// pipeline: [QuestionParser] maps question phrasing onto attributes, and
/// `DriftLoreRepository` writes candidate facts under [LoreAttribute.key] so
/// the two can't drift apart. [LoreAttribute.measures] ties each attribute to
/// the stored [Measure]s it is printed from ([LoreAttribute.format]).
library;

import 'measure.dart';

export 'measure.dart';

enum LoreAttribute {
  mass('mass', 'mass', ['mass', 'weight', 'weigh', 'weighs', 'heavy'],
      measures: [Measure.mass]),
  range('range', 'range', ['range', 'reach', 'how far'], measures: [Measure.range]),
  rateOfFire('rate of fire', 'rate of fire',
      ['rate of fire', 'fire rate', 'rpm', 'rounds per minute'],
      measures: [Measure.rateOfFire]),
  dps('dps', 'DPS', ['dps', 'damage', 'how hard does', 'hits hard', 'hit hard', 'punch', 'firepower'], measures: [Measure.dps]),
  speed('speed', 'speed', ['speed', 'top speed', 'fast', 'scm', 'how quick', 'top out', 'tops out'],
      measures: [Measure.speedMax, Measure.speedScm]),
  shield('shield', 'shield', ['shield hp', 'shield', 'shields'], measures: [Measure.shieldHp]),
  hull('hull health', 'hull health', ['hull health', 'hull', 'health', 'hp', 'hit points', 'tough', 'beating'],
      measures: [Measure.hullHp]),
  quantumSpeed('quantum speed', 'quantum speed', ['quantum speed', 'quantum'],
      measures: [Measure.quantumSpeed]),
  radarSignature('radar signature', 'radar signature',
      ['radar signature', 'radar', 'signature', 'emission', 'emissions'],
      measures: [Measure.emissionIr, Measure.emissionEmIdle, Measure.emissionEmMax]),
  radarCrossSection('radar cross-section', 'radar cross-section',
      ['cross section', 'radar cross section'],
      measures: [
        Measure.crossSectionLength,
        Measure.crossSectionWidth,
        Measure.crossSectionHeight,
      ]),
  // Shares "radar signature"/"radar"/"signature" with [radarSignature] on
  // purpose — see [kAlternativeAttributes].
  scannerSignal('scanner signal', 'scanner signal', [
    'scanner signal', 'scan signature', 'radar signature', 'scanner', 'scan', 'signal',
    'signature', 'radar', 'code',
  ], measures: [Measure.scannerSignal]),
  instability('mining instability', 'instability', ['instability', 'unstable', 'stability'],
      measures: [Measure.miningInstability]),
  resistance('mining resistance', 'resistance', ['resistance', 'resistant'],
      measures: [Measure.miningResistance]),
  rarity('rarity', 'rarity', ['rarity', 'rare'], measures: [Measure.rarity]),

  // Component stats: shields, power plants, coolers, quantum drives,
  // missiles, gun ammo.
  shieldRegen('shield regen', 'shield regen',
      ['shield regen', 'shield regeneration', 'regen', 'regeneration', 'recharge', 'recharge rate'],
      measures: [Measure.shieldRegen]),
  powerOutput('power output', 'power output', ['power output', 'power generation', 'output'],
      measures: [Measure.powerOutput]),
  coolingRate('cooling rate', 'cooling rate', ['cooling rate', 'cooling', 'coolant'],
      measures: [Measure.coolingRate]),
  spoolTime('spool time', 'spool time', ['spool time', 'spool up', 'spool'],
      measures: [Measure.quantumSpool]),
  alphaDamage('alpha damage', 'alpha damage',
      ['alpha damage', 'alpha', 'damage per shot', 'per shot'],
      measures: [Measure.alphaDamage]),
  ammo('ammo', 'ammo', ['ammo', 'ammunition', 'magazine', 'rounds'],
      measures: [Measure.ammoCapacity]),
  // Shares "damage" with [dps] and "speed"/"fast" with [speed] on purpose —
  // see [kAlternativeAttributes]. No "missile damage" phrase: "missile" is
  // the missile type family's own name, and a phrase must never resolve as
  // an entity (lore_question_corpus_test sweeps every phrase).
  missileDamage('missile damage', 'damage', ['damage'],
      measures: [Measure.missileDamage]),
  lockTime('lock time', 'lock time', ['lock time', 'lock on', 'lock'],
      measures: [Measure.lockTime]),
  lockRange('lock range', 'lock range', ['lock range', 'lock distance'],
      measures: [Measure.lockRange]),
  missileSpeed('missile speed', 'speed', ['speed', 'fast'],
      measures: [Measure.missileSpeed]),
  tracking('tracking', 'tracking', ['tracking', 'signal type', 'guidance', 'seeker'],
      measures: [Measure.missileTracking]),

  // Ship flight and ops.
  boostSpeed('boost speed', 'boost speed', ['boost speed', 'boost', 'afterburner'],
      measures: [Measure.speedBoost]),
  agility('agility', 'agility', [
    'agility', 'maneuverability', 'manoeuvrability', 'maneuverable', 'agile', 'turn rate',
    'turning', 'pitch', 'yaw', 'roll',
  ], measures: [Measure.agilityPitch, Measure.agilityYaw, Measure.agilityRoll]),
  hydrogenFuel('hydrogen fuel', 'hydrogen fuel capacity',
      ['hydrogen fuel', 'hydrogen', 'fuel capacity', 'fuel tank', 'fuel'],
      measures: [Measure.hydrogenFuel]),
  quantumFuel('quantum fuel', 'quantum fuel capacity', ['quantum fuel', 'quantum fuel capacity'],
      measures: [Measure.quantumFuel]),
  quantumRange('quantum range', 'quantum range', ['quantum range'],
      measures: [Measure.quantumRange]),
  armor('armor', 'armor', ['armor', 'armour'], measures: [Measure.armorHp]),
  insurance('claim time', 'claim time', ['claim time', 'insurance', 'claim'],
      measures: [Measure.insuranceClaim]),

  // Personal armor.
  temperature('temperature', 'temperature range',
      ['temperature', 'temperatures', 'temperature range', 'how cold', 'how hot'],
      measures: [Measure.temperatureMin, Measure.temperatureMax]),
  damageReduction('damage reduction', 'damage reduction',
      ['damage reduction', 'damage resistance', 'protection', 'protect', 'protects'],
      measures: [Measure.damageReduction, Measure.stunReduction]),
  gforce('g-force resistance', 'g-force resistance',
      ['g force', 'g forces', 'gforce', 'g force resistance', 'g tolerance', 'g resistance'],
      measures: [Measure.gforceResistance]),
  radiation('radiation protection', 'radiation protection',
      ['radiation', 'radiation protection', 'radiation resistance'],
      measures: [Measure.radiationCapacity, Measure.radiationScrub]),
  // Shares "storage" with a ship's [cargo] on purpose: see
  // [kAlternativeAttributes].
  carryCapacity('carrying capacity', 'carrying capacity',
      ['carrying capacity', 'carry capacity', 'storage', 'pockets', 'inventory space'],
      measures: [Measure.carryCapacity]),

  // Personal weapons and their attachments.
  precision('precision', 'spread',
      ['spread', 'precision', 'accuracy', 'accurate', 'precise'],
      measures: [Measure.spreadMin, Measure.spreadMax]),
  projectileSpeed('projectile speed', 'projectile speed',
      ['projectile speed', 'bullet speed', 'muzzle velocity', 'velocity'],
      measures: [Measure.projectileSpeed]),
  weaponModifiers('weapon modifiers', 'effect', ['recoil', 'modifier', 'modifiers', 'bonus'],
      measures: [
        Measure.recoilMultiplier,
        Measure.spreadMinMultiplier,
        Measure.spreadMaxMultiplier,
        Measure.damageMultiplier,
        Measure.fireRateMultiplier,
        Measure.projectileSpeedMultiplier,
      ]),
  zoom('zoom', 'zoom', ['zoom', 'magnification', 'magnify'],
      measures: [Measure.zoom, Measure.zoomMax]),

  // Identity columns (Items.size/grade/manufacturerId), not measures.
  size('size', 'size', ['size', 'how big', 'how large', 'how wide', 'how tall', 'dimensions']),

  /// A ship's length. Its "size" says all three dimensions.
  length('length', 'length', ['length'], measures: [Measure.length]),
  grade('grade', 'grade', ['grade']),
  manufacturer('manufacturer', 'manufacturer',
      ['manufacturer', 'made by', 'who makes', 'who built', 'maker', 'brand', 'who builds', 'which company', 'what company']),

  /// What it's for: a ship's role ("light fighter"), else an item's class.
  role('role', 'role', ['role', 'good for', 'used for', 'use it for', 'meant for', 'purpose', 'what is it for', 'made for', 'job']),
  crew('crew', 'crew', ['crew', 'seats', 'how many people'], measures: [Measure.crewMin, Measure.crewMax]),
  cargo('cargo', 'cargo', ['cargo', 'scu', 'haul', 'carry'], measures: [Measure.cargoScu]),
  loadout('loadout', 'loadout', [
    'loadout', 'components', 'component', 'parts', 'equipped', 'equipment',
    'weapons', 'hardpoints', 'hardpoint', 'fitted',
  ]),

  /// Not a candidate fact — answered from [LoreContext.blueprints]. Never a
  /// bare "craft": "which craft is fastest" means a ship.
  blueprint(null, 'blueprint', [
    'blueprint', 'blueprints', 'crafting', 'crafted', 'to craft', 'i craft', 'craft it',
    'recipe', 'recipes',
  ]),

  /// Not a candidate fact — answered from [LoreContext.mineSites]/listings.
  location(null, 'location', [
    'where', 'located', 'location', 'found', 'find', 'mine', 'mined', 'mining', 'spawn',
  ]),

  /// Not a candidate fact — answered from [LoreContext.listings].
  price(null, 'price', [
    'price', 'prices', 'cost', 'costs', 'buy', 'sell', 'sold', 'purchase', 'auec',
    'rent', 'rental', 'renting', 'rented', 'how much is', 'how much for', 'goes for',
  ]);

  const LoreAttribute(this.key, this.label, this.phrases, {this.measures = const []});

  /// The `LoreCandidate.facts` key this attribute reads, or null for the
  /// place attributes ([location], [price]) answered from context lists.
  final String? key;

  /// How the answer names it ("I don't have *mass* data for ...").
  final String label;

  /// Normalized question phrasings (lowercase, `normalizeName` shape).
  final List<String> phrases;

  /// The stored measurements this attribute is printed from — empty for
  /// identity/place attributes, which come from table columns or context
  /// lists instead.
  final List<Measure> measures;

  /// The one value to sort by for a ranking question ("fastest" sorts on
  /// [Measure.speedMax]), or null when there's no single honest sort key
  /// (a three-part signature, a text value, a non-measure attribute).
  Measure? get rankMeasure => switch (this) {
        speed => Measure.speedMax,
        crew => Measure.crewMax,
        damageReduction => Measure.damageReduction,
        _ when measures.length == 1 && !measures.single.isText => measures.single,
        _ => null,
      };

  bool get isFact => key != null;

  /// [key] for a fact attribute — throws for [location]/[price], which are
  /// never written as a candidate fact.
  String get factKey => key ?? (throw StateError('$name is not a candidate fact'));

  /// Fact keys to try, in order — [loadout] falls back to the static
  /// hardpoint summary when the per-port loadout wasn't fetched.
  List<String> get factKeys => switch (this) {
        loadout => const ['loadout', 'hardpoints'],
        role => const ['role', 'class'],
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

  /// The fact text [values] backs for this attribute ("200 kg", "1193 m/s
  /// max, 226 cruise"), or null when a measure it needs is missing — a
  /// composite is never half-printed.
  String? format(Map<Measure, MeasureValue> values) {
    switch (this) {
      case speed:
        final max = values[Measure.speedMax];
        final scm = values[Measure.speedScm];
        return max == null || scm == null ? null : '$max m/s max, $scm cruise';
      case radarSignature:
        final ir = values[Measure.emissionIr];
        final idle = values[Measure.emissionEmIdle];
        final max = values[Measure.emissionEmMax];
        return ir == null || idle == null || max == null ? null : 'IR $ir, EM $idle-$max';
      case radarCrossSection:
        final l = values[Measure.crossSectionLength];
        final w = values[Measure.crossSectionWidth];
        final h = values[Measure.crossSectionHeight];
        return l == null || w == null || h == null ? null : '${l}x${w}x$h';
      case crew:
        final min = values[Measure.crewMin];
        final max = values[Measure.crewMax];
        if (min == null) return null;
        return max != null && max != min ? '$min-$max' : '$min';
      case cargo:
        final scu = values[Measure.cargoScu]?.number;
        return scu == null || scu <= 0 ? null : '${formatMeasureNumber(scu.roundToDouble())} SCU';
      case scannerSignal:
        final signal = values[Measure.scannerSignal]?.number;
        return signal == null ? null : formatMeasureNumber(signal.roundToDouble());
      case agility:
        final pitch = values[Measure.agilityPitch];
        final yaw = values[Measure.agilityYaw];
        final roll = values[Measure.agilityRoll];
        return pitch == null || yaw == null || roll == null
            ? null
            : 'pitch $pitch, yaw $yaw, roll $roll °/s';
      case quantumRange:
        final meters = values[Measure.quantumRange]?.number;
        return meters == null ? null : '${_gigameters(meters)} Gm';
      case dps:
        // A ship's stock total, with what it keeps up once the guns heat.
        final burst = values[Measure.dps];
        final sustained = values[Measure.dpsSustained];
        if (burst == null) return null;
        return sustained == null ? '$burst' : '$burst DPS ($sustained sustained)';
      case temperature:
        final min = values[Measure.temperatureMin];
        final max = values[Measure.temperatureMax];
        return min == null || max == null ? null : '$min to $max °C';
      case damageReduction:
        final damage = values[Measure.damageReduction];
        final stun = values[Measure.stunReduction];
        if (damage == null) return null;
        return stun == null || stun == damage ? '$damage%' : '$damage% ($stun% against stun)';
      case gforce:
        final g = values[Measure.gforceResistance]?.number;
        return g == null ? null : '${g > 0 ? '+' : ''}${formatMeasureNumber(g)}%';
      case radiation:
        final capacity = values[Measure.radiationCapacity];
        final scrub = values[Measure.radiationScrub];
        if (capacity == null) return null;
        return scrub == null ? '$capacity REM' : '$capacity REM, clearing $scrub REM/s';
      case precision:
        final min = values[Measure.spreadMin];
        final max = values[Measure.spreadMax];
        if (min == null || max == null) return null;
        return min == max ? '$min°' : '$min-$max°';
      case weaponModifiers:
        final parts = [
          for (final (m, what) in const [
            (Measure.damageMultiplier, 'damage'),
            (Measure.fireRateMultiplier, 'fire rate'),
            (Measure.recoilMultiplier, 'recoil'),
            (Measure.spreadMinMultiplier, 'spread'),
            (Measure.projectileSpeedMultiplier, 'projectile speed'),
          ])
            if (values[m]?.number case final x?) '$what ${signedPercentChange(x)}',
        ];
        return parts.isEmpty ? null : parts.join(', ');
      case zoom:
        final z = values[Measure.zoom];
        final most = values[Measure.zoomMax];
        if (z == null) return null;
        return most == null ? '${z}x' : '${z}x or ${most}x';
      default:
        if (measures.length != 1) return null;
        final measure = measures.single;
        final v = values[measure];
        if (v == null) return null;
        return measure.unit == null ? '$v' : '$v ${measure.unit}';
    }
  }

  /// [format] for a spread across a group ("1,125-1,150 m/s max, 200-230
  /// cruise" over the Hornets): [lo]/[hi] hold each measure's smallest and
  /// largest value in the group, and equal ends print once. Null when a
  /// measure is missing or there's no honest single range — a text value, a
  /// three-part cross-section, a non-measure attribute.
  String? formatRange(Map<Measure, MeasureValue> lo, Map<Measure, MeasureValue> hi) {
    String? span(Measure m, {bool round = false}) {
      var a = lo[m];
      var b = hi[m];
      if (a == null || b == null || a.isText || b.isText) return null;
      if (round) {
        a = MeasureValue.number(a.number!.roundToDouble());
        b = MeasureValue.number(b.number!.roundToDouble());
      }
      return a == b ? '$a' : '$a-$b';
    }

    switch (this) {
      case speed:
        final max = span(Measure.speedMax);
        final scm = span(Measure.speedScm);
        return max == null || scm == null ? null : '$max m/s max, $scm cruise';
      case radarSignature:
        final ir = span(Measure.emissionIr);
        final idle = lo[Measure.emissionEmIdle];
        final max = hi[Measure.emissionEmMax];
        return ir == null || idle == null || max == null ? null : 'IR $ir, EM $idle-$max';
      case crew:
        final min = lo[Measure.crewMin];
        final max = hi[Measure.crewMax] ?? hi[Measure.crewMin];
        if (min == null || max == null) return null;
        return min == max ? '$min' : '$min-$max';
      case cargo:
        final scu = span(Measure.cargoScu, round: true);
        return scu == null ? null : '$scu SCU';
      case scannerSignal:
        return span(Measure.scannerSignal, round: true);
      case agility:
        final pitch = span(Measure.agilityPitch);
        final yaw = span(Measure.agilityYaw);
        final roll = span(Measure.agilityRoll);
        return pitch == null || yaw == null || roll == null
            ? null
            : 'pitch $pitch, yaw $yaw, roll $roll °/s';
      case quantumRange:
        final a = lo[Measure.quantumRange]?.number;
        final b = hi[Measure.quantumRange]?.number;
        if (a == null || b == null) return null;
        final (from, to) = (_gigameters(a), _gigameters(b));
        return from == to ? '$from Gm' : '$from-$to Gm';
      case radarCrossSection:
        return null;
      default:
        if (measures.length != 1 || measures.single.isText) return null;
        final measure = measures.single;
        final v = span(measure);
        if (v == null) return null;
        return measure.unit == null ? v : '$v ${measure.unit}';
    }
  }
}

/// Each measure's smallest ([highest] false) or largest value across
/// [groups] — the two ends [LoreAttribute.formatRange] prints. Text values
/// are left out.
Map<Measure, MeasureValue> measureExtremes(Iterable<Map<Measure, MeasureValue>> groups,
    {required bool highest}) {
  final out = <Measure, MeasureValue>{};
  for (final values in groups) {
    for (final MapEntry(key: m, value: v) in values.entries) {
      if (v.isText) continue;
      final kept = out[m];
      if (kept == null || (highest ? v.number! > kept.number! : v.number! < kept.number!)) {
        out[m] = v;
      }
    }
  }
  return out;
}

/// `LoreCandidate.facts` entries for [attributes], in that order, that
/// [values] backs ([LoreAttribute.format]); attributes without data are
/// left out.
Map<String, String> measureFacts(
    Map<Measure, MeasureValue> values, List<LoreAttribute> attributes) {
  final out = <String, String>{};
  for (final a in attributes) {
    final text = a.format(values);
    if (text != null) out[a.factKey] = text;
  }
  return out;
}

/// Attributes one phrase can mean depending on the entity: "radar" /
/// "signature" is a ship's EM/IR signature but a rock's scanner signal. The
/// answer uses whichever member the candidate actually has, and only calls
/// the group missing when none is present.
const List<Set<LoreAttribute>> kAlternativeAttributes = [
  {LoreAttribute.radarSignature, LoreAttribute.scannerSignal},
  // "damage" is a gun's DPS but a missile's total damage; "speed" is a
  // ship's flight speed but a missile's.
  {LoreAttribute.dps, LoreAttribute.missileDamage},
  {LoreAttribute.speed, LoreAttribute.missileSpeed},
  // "storage" is a ship's cargo hold but a suit's pockets.
  {LoreAttribute.cargo, LoreAttribute.carryCapacity},
];

/// Every word any [LoreAttribute] phrase is made of ("range", "top",
/// "speed", "rate", "fire", …) — question vocabulary, never on its own a
/// name: `EntityIndex` won't fuzzy-match a window made only of these (found
/// live: "range" matched the Ranger quantum drive, one edit away, and the
/// parser then blanked "range" as that entity's name).
final Set<String> kAttributeWords = {
  for (final a in LoreAttribute.values)
    for (final p in a.phrases) ...p.split(' '),
};

final _phraseIndex = [
  for (final a in LoreAttribute.values)
    for (final p in a.phrases) (phrase: p, attribute: a),
]..sort((x, y) => y.phrase.split(' ').length.compareTo(x.phrase.split(' ').length));

/// Attributes named in [normalized] (already `normalizeName`d, with entity
/// names and slot text blanked out by the caller). Longest phrase first, and
/// a matched span is consumed so "quantum speed" doesn't also count as
/// "speed". Every attribute a matched phrase maps to is returned — a phrase
/// shared by several ("radar") yields all of them.
Set<LoreAttribute> matchAttributes(String normalized) =>
    matchAttributesWithRest(normalized).attributes;

/// [matchAttributes], plus the words no attribute phrase claimed (single
/// spaced) — what's left to name a ranking's scope ("light fighter").
({Set<LoreAttribute> attributes, String rest}) matchAttributesWithRest(String normalized) {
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
  return (attributes: out, rest: text.trim().replaceAll(RegExp(r'\s+'), ' '));
}

/// A multiplier as the change it makes: 0.7 is "-30%", 1.075 is "+7.5%".
String signedPercentChange(double multiplier) {
  final pct = ((multiplier - 1) * 1000).round() / 10;
  return '${pct > 0 ? '+' : ''}${formatMeasureNumber(pct)}%';
}

/// Meters as gigameters to one decimal, grouped: 98,749,177,090 -> "98.7",
/// the way the wiki prints a quantum range.
String _gigameters(double meters) => formatMeasureNumber((meters / 1e8).round() / 10);
