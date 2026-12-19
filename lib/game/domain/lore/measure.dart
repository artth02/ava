/// One atomic, typed measurement a corpus entity can carry — the `measure`
/// column of `EntityAttributes` (stored as [Measure.name]). Every ingest
/// source writes these and every answer reads them, so a stat has exactly one
/// name and one unit everywhere. Units the source API doesn't state
/// (emissions, cross-section, mining numbers) stay null and print bare.
library;

enum Measure {
  mass(unit: 'kg'),

  /// A ship's outer dimensions.
  length(unit: 'm'),
  width(unit: 'm'),
  height(unit: 'm'),
  rateOfFire(unit: 'rpm'),
  range(unit: 'm'),
  dps(),
  speedScm(unit: 'm/s'),
  speedMax(unit: 'm/s'),
  shieldHp(unit: 'HP'),
  hullHp(unit: 'HP'),
  quantumSpeed(unit: 'm/s'),
  emissionIr(),
  emissionEmIdle(),
  emissionEmMax(),
  crossSectionLength(),
  crossSectionWidth(),
  crossSectionHeight(),
  cargoScu(unit: 'SCU'),
  crewMin(),
  crewMax(),
  scannerSignal(),
  miningInstability(),
  miningResistance(),
  rarity(isText: true),

  // Component stats. Power and cooling are the game's own segment counts —
  // no unit to add.
  shieldRegen(unit: 'HP/s'),
  powerOutput(),
  coolingRate(),
  quantumSpool(unit: 's'),
  alphaDamage(),
  ammoCapacity(unit: 'rounds'),
  missileDamage(),
  lockTime(unit: 's'),
  lockRange(unit: 'm'),
  missileSpeed(unit: 'm/s'),

  /// What a missile locks on to: "infrared", "electromagnetic",
  /// "cross-section".
  missileTracking(isText: true),

  // Ship flight and ops. The fuel capacities print bare: neither the API
  // nor the wiki's own ship pages state their unit (checked 4.10).
  speedBoost(unit: 'm/s'),
  agilityPitch(unit: '°/s'),
  agilityYaw(unit: '°/s'),
  agilityRoll(unit: '°/s'),
  hydrogenFuel(),
  quantumFuel(),

  /// Meters — the wiki shows the Hornet Mk II's 98,749,177,090 as "98.7 Gm".
  quantumRange(unit: 'm'),
  armorHp(unit: 'HP'),
  insuranceClaim(unit: 'min'),

  // Personal armor: the temperatures it keeps its wearer alive in.
  temperatureMin(unit: '°C'),
  temperatureMax(unit: '°C'),

  /// Personal armor: the share of a hit it takes off the body part it
  /// covers (the API's damage multiplier 0.8 is 20). Physical, energy,
  /// thermal, distortion and biochemical are the same on every armor row;
  /// stun is its own.
  damageReduction(unit: '%'),
  stunReduction(unit: '%'),

  /// Personal armor: how it changes the wearer's g-force tolerance (a flight
  /// suit +90, heavy armor down to −50 for the core); the pieces add up.
  gforceResistance(unit: '%'),
  radiationCapacity(unit: 'REM'),
  radiationScrub(unit: 'REM/s'),

  /// Armor and clothing: what its own pockets hold (`inventory.scu`; the
  /// description's "Carrying Capacity" text is often stale).
  carryCapacity(unit: 'µSCU'),

  /// A personal weapon's hip-fire cone, in degrees: its narrowest, its
  /// widest, how much each shot opens it and how fast it closes again.
  spreadMin(unit: '°'),
  spreadMax(unit: '°'),
  spreadPerShot(unit: '°'),
  spreadRecovery(unit: '°/s'),
  projectileSpeed(unit: 'm/s'),

  /// A personal weapon's shot keeps its full damage out to here.
  falloffStart(unit: 'm'),

  /// A weapon attachment's effect, as the multiplier it applies (0.7: 30%
  /// less recoil). Only stored when it changes something (not 1).
  recoilMultiplier(),
  spreadMinMultiplier(),
  spreadMaxMultiplier(),
  damageMultiplier(),
  fireRateMultiplier(),
  projectileSpeedMultiplier(),

  /// An optic's magnification, and its second setting when that zooms
  /// further.
  zoom(unit: 'x'),
  zoomMax(unit: 'x'),

  // What a component takes from and gives to the ship (the game's own
  // power and coolant segments, no unit), from its `resource_network`.
  powerDraw(),
  powerDrawMin(),
  coolantDraw(),
  coolantDrawMin(),
  powerGeneration(),
  coolantGeneration(),
  distortionMax(),
  componentHealth(unit: 'HP'),

  /// A power plant's EM per power segment the ship uses.
  emPerSegment(),

  /// How well a part works on fewer power segments than its most:
  /// `start:modifier` pairs from its first state's `power_ranges` ("1:0.7
  /// 2:0.85 3:1": a shield on one segment runs at 70%).
  powerRanges(isText: true),

  /// A ship armor's signature multipliers (1.13: 13% louder).
  signalEm(),
  signalIr(),
  signalCrossSection(),

  /// A ship's power pools (`power_pools`): the segments all its guns share,
  /// and how many shield generators can be on at once.
  weaponPool(),
  shieldsMax(),

  /// A ship's turrets the pilot can slave (their top-level port names,
  /// space-separated): their guns count as the pilot's DPS.
  pilotTurrets(isText: true),

  // A ship's stock totals as the API computes them (vehicle `weaponry`,
  // `power`, `cooling`, `signature`): what a pilot flies out of the store
  // with, and the numbers the loadout simulator is checked against. Its
  // pilot DPS and alpha are [dps] and [alphaDamage].
  dpsSustained(),
  powerSegments(),
  coolingSegments(),
  powerUsedShields(),
  powerUsedQuantum(),
  coolingUsedShields(),
  coolingUsedQuantum(),
  emShields(),
  emQuantum(),
  irShields(),
  irQuantum(),

  /// A radar's aim assist (`radar.aim_assist`): it picks a target from the
  /// least distance out to the most.
  aimAssistMin(unit: 'm'),
  aimAssistMax(unit: 'm'),

  /// What crafting quality does to a blueprint's output (the blueprint
  /// detail's ingredient groups): one `property:atLeast:atMost` per group
  /// and stat, space-separated ("weapon_damage:0.9:1.1
  /// weapon_damage:0.95:1.05"). Each is that group's factor at quality 0
  /// and at 1000, linear between; groups on one stat multiply.
  qualityModifiers(isText: true);

  const Measure({this.unit, this.isText = false});

  final String? unit;

  /// Holds [MeasureValue.text] ("Rare"), not a number.
  final bool isText;
}

/// The game's rarities, commonest first: what "rarest" ranks by.
const kRarityOrder = ['common', 'uncommon', 'rare', 'epic', 'legendary'];

/// One stored measurement: exactly one of [number] (finite) / [text]
/// (non-empty) is set — enforced here, so no reader ever has to guess which.
final class MeasureValue {
  MeasureValue.number(double this.number) : text = null {
    if (!number!.isFinite) {
      throw ArgumentError.value(number, 'number', 'must be finite');
    }
  }

  MeasureValue.text(String this.text) : number = null {
    if (text!.isEmpty) throw ArgumentError.value(text, 'text', 'must not be empty');
  }

  /// A stored row's two nullable columns — throws [ArgumentError] unless
  /// exactly one is set.
  factory MeasureValue.stored(double? number, String? text) {
    if ((number == null) == (text == null)) {
      throw ArgumentError('exactly one of number/text must be set '
          '(got number: $number, text: $text)');
    }
    return number != null ? MeasureValue.number(number) : MeasureValue.text(text!);
  }

  final double? number;
  final String? text;

  bool get isText => text != null;

  /// How answers print it: text as-is, whole numbers without a trailing
  /// ".0" (`200`, not `200.0`), fractions as the shortest round-tripping
  /// decimal (`545.6`).
  @override
  String toString() => text ?? formatMeasureNumber(number!);

  @override
  bool operator ==(Object other) =>
      other is MeasureValue && other.number == number && other.text == text;

  @override
  int get hashCode => Object.hash(number, text);
}

/// `200`, `545.6`, `1,193`, `161,410,900` — whole numbers without ".0",
/// fractions as the shortest round-tripping decimal, thousands grouped so a
/// draft reads (and is spoken) cleanly without an LLM.
String formatMeasureNumber(double v) {
  final raw = v == v.truncateToDouble() && v.abs() < 1e15 ? '${v.toInt()}' : '$v';
  final m = RegExp(r'^(-?)(\d+)(.*)$').firstMatch(raw);
  if (m == null) return raw; // exponent notation — out of any real stat's range
  final digits = m.group(2)!;
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(',');
    grouped.write(digits[i]);
  }
  return '${m.group(1)}$grouped${m.group(3)}';
}
