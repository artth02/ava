/// What a loadout adds up to: power, cooling, signature, damage, shields
/// and quantum, for one power mode and one allocation of power segments
/// (pips). Pure: a resolved port tree ([resolveLoadout]), each part's
/// measures and the ship's own in, [LoadoutStats] out.
///
/// At full power the rules are the ones the published stock totals come
/// from (ScDataDumper, behind api.star-citizen.wiki), so a stock ship
/// simulates to the numbers the wiki shows; `tool/lore/sim_check.dart`
/// checks every ship. The model, the one place it knowingly differs, and
/// where the data stops are in `docs/loadout-simulation.md`.
library;

import '../lore/measure.dart';
import 'loadout.dart';
import 'part_quality.dart';

/// A ship's two power modes: shields up, or quantum travel (shields off,
/// the quantum drive on).
enum PowerMode { shields, quantum }

/// Turrets a crew member flies: their guns aren't the pilot's DPS.
const kCrewTurretCategories = {
  'Manned Turrets', 'Remote Turrets', 'PDC Turrets', 'Autonomous Turrets',
};

/// The pooled draw of every gun, one [PowerUse] ([PowerUse.path]).
const kWeaponPoolPath = '#weapons';

/// One draw on the power plant in the mode simulated, and what it was
/// given: a part, or all the guns together ([kWeaponPoolPath]).
class PowerUse {
  const PowerUse({
    required this.path,
    required this.type,
    required this.min,
    required this.max,
    required this.allocated,
    this.itemId,
  });

  /// Its port from the ship down, or [kWeaponPoolPath].
  final String path;
  final String? itemId;
  final String type;

  /// Segments it can run on.
  final double min;
  final double max;
  final double allocated;

  /// Whether a pip can be moved (a 0.1 draw can't). Under [min] the part
  /// is off, so a part on its least can still be emptied.
  bool get adjustable => max >= 1;

  /// Given less than it runs on: switched off.
  bool get off => allocated < min - 1e-9;
}

class LoadoutStats {
  const LoadoutStats({
    required this.mode,
    required this.powerGenerated,
    required this.powerUsed,
    required this.consumers,
    required this.coolingGenerated,
    this.coolingCapacity = 0,
    required this.coolingUsed,
    required this.em,
    required this.emPowerPlant,
    required this.ir,
    required this.dps,
    required this.dpsSustained,
    required this.alpha,
    required this.missiles,
    required this.missileDamage,
    this.crewDps = 0,
    this.crewSustained = 0,
    this.crewAlpha = 0,
    this.pilotGuns = const [],
    this.crewGuns = const [],
    this.bombs = 0,
    this.bombDamage,
    required this.shieldHp,
    required this.shieldRegen,
    this.quantumSpeed,
    this.quantumSpool,
    this.aimAssistMin,
    this.aimAssistMax,
    this.crossSection,
    this.unknownParts = const [],
  });

  final PowerMode mode;

  /// Power segments the plants make, and what the parts on in [mode] draw.
  final double powerGenerated;
  final double powerUsed;
  final List<PowerUse> consumers;

  /// Coolant segments the coolers make, and the heat to carry off (the
  /// power plant's included: it heats with the power it delivers).
  final double coolingGenerated;

  /// What the coolers (and plants) make with every pip on and none
  /// switched off: the yardstick when every cooler is off.
  final double coolingCapacity;
  final double coolingUsed;

  /// Signatures after the armor's multipliers; [emPowerPlant] is the power
  /// plant's share of [em].
  final double em;
  final double emPowerPlant;
  final double ir;

  /// The pilot's guns: burst and sustained DPS, and one volley.
  final double dps;
  final double dpsSustained;
  final double alpha;
  final int missiles;
  final double missileDamage;

  /// The crew's turret guns (the ones the pilot can't slave): burst and
  /// sustained DPS, and one volley.
  final double crewDps;
  final double crewSustained;
  final double crewAlpha;

  /// The guns counted in [dps] and in [crewDps], by item id (one per gun).
  final List<String> pilotGuns;
  final List<String> crewGuns;

  /// Bombs fitted, and what they do together; null when the corpus has no
  /// damage for one of them (it has none yet).
  final int bombs;
  final double? bombDamage;

  /// Zero in quantum mode: the shields are off.
  final double shieldHp;
  final double shieldRegen;
  final double? quantumSpeed;
  final double? quantumSpool;

  /// How far the radar's aim assist reaches (the strongest radar's), null
  /// when no radar on record has one.
  final double? aimAssistMin;
  final double? aimAssistMax;

  /// The ship's cross-section signature: the largest of its three
  /// (length, width, height), null when the ship has none on record.
  final double? crossSection;

  /// Parts the corpus doesn't have: their draw and signature are missing
  /// from the totals.
  final List<String> unknownParts;

  double get coolingFraction => coolingGenerated == 0 ? 0 : coolingUsed / coolingGenerated;
  bool get overPower => powerUsed > powerGenerated + 1e-9;
  bool get overCooling => coolingUsed > coolingGenerated + 1e-9;
}

/// Simulates [slots] (a ship's ports as the pilot has them) in [mode].
/// [ship] holds the ship's own measures (its power pools). [allocation]
/// gives a draw (by [PowerUse.path]) fewer segments than its most; any
/// other runs at its most, as the stock totals assume.
LoadoutStats simulateLoadout({
  required List<LoadoutSlot> slots,
  required Map<String, ItemSpec> specs,
  required Map<String, Map<Measure, MeasureValue>> stats,
  Map<Measure, MeasureValue> ship = const {},
  PowerMode mode = PowerMode.shields,
  Map<String, double> allocation = const {},
  Map<String, Map<Measure, double>> partFactors = const {},
}) {
  double? n(Map<Measure, MeasureValue> s, Measure m) => s[m]?.number;
  // Which groups a mode leaves out: the quantum drive with shields up, the
  // shields in quantum travel.
  bool inMode(String type) => switch (mode) {
        PowerMode.shields => type != 'QuantumDrive',
        PowerMode.quantum => type != 'Shield',
      };
  // No shield pool, no shield powered (as the published totals count it).
  final maxShields = n(ship, Measure.shieldsMax)?.round() ?? 0;
  // A crew turret the pilot can slave: its guns are the pilot's too.
  final pilotTurrets = (ship[Measure.pilotTurrets]?.text ?? '').split(' ').toSet();
  // A pool of -1 is no limit.
  final pool = n(ship, Measure.weaponPool);
  final weaponPool = pool == null || pool < 0 ? null : pool;

  final unknown = <String>[];
  final consumers = <PowerUse>[];
  final power = <String, double>{};
  final cooling = <String, double>{};
  final em = <String, double>{};
  final plants = <({double segments, int size})>[];
  var plantGeneration = 0.0;
  var plantEm = 0.0;
  var coolingGenerated = 0.0;
  var coolingCapacity = 0.0;
  var irTotal = 0.0;
  var armorEm = 1.0, armorIr = 1.0;
  var armorPart = false;
  var shields = 0;
  var weaponGunPower = 0.0; // the guns' own draw, before the pool caps it
  var weaponPowerUncapped = 0.0; // every weapon type's, as the EM scaling reads it
  var dps = 0.0, sustained = 0.0, alpha = 0.0;
  var missiles = 0;
  var missileDamage = 0.0;
  var crewDps = 0.0, crewSustained = 0.0, crewAlpha = 0.0;
  final pilotGuns = <String>[], crewGuns = <String>[];
  var bombs = 0;
  double? bombDamage = 0;
  var shieldHp = 0.0, shieldRegen = 0.0;
  double? quantumSpeed, quantumSpool;
  double? aimAssistMin, aimAssistMax;

  void add(Map<String, double> group, String type, double v) => group[type] = (group[type] ?? 0) + v;

  for (final slot in slots) {
    final id = slot.itemId;
    if (id == null) continue;
    final spec = specs[id];
    if (spec == null) {
      unknown.add(id);
      continue;
    }
    final type = spec.type;
    // A docked vehicle is its own ship, not a part of this one.
    if (type.startsWith('NOITEM_Vehicle')) continue;
    // A crafted part's quality scales its own stats (partFactors, by port).
    final s = scaleStats(stats[id] ?? const {}, partFactors[slot.port.path]);

    if (type == 'Armor') {
      armorPart = true;
      armorEm *= n(s, Measure.signalEm) ?? 1;
      armorIr *= n(s, Measure.signalIr) ?? 1;
    }
    // Given fewer segments than it runs on, a part is off: no draw, heat,
    // signature or output (a pip column the pilot emptied, or switched off).
    final powerMax = n(s, Measure.powerDraw) ?? 0;
    final powerMin = (n(s, Measure.powerDrawMin) ?? powerMax).clamp(0, powerMax).toDouble();
    final off = powerMax > 0 && (allocation[slot.port.path] ?? powerMax) < powerMin - 1e-9;
    switch (type) {
      case 'WeaponGun' when !kCrewTurretCategories.contains(slot.category) ||
            pilotTurrets.contains(slot.port.path.split('/').first):
        dps += n(s, Measure.dps) ?? 0;
        sustained += n(s, Measure.dpsSustained) ?? 0;
        alpha += n(s, Measure.alphaDamage) ?? 0;
        pilotGuns.add(id);
      case 'WeaponGun':
        crewDps += n(s, Measure.dps) ?? 0;
        crewSustained += n(s, Measure.dpsSustained) ?? 0;
        crewAlpha += n(s, Measure.alphaDamage) ?? 0;
        crewGuns.add(id);
      case 'Missile':
        missiles++;
        missileDamage += n(s, Measure.missileDamage) ?? 0;
      case 'Bomb':
        bombs++;
        final d = n(s, Measure.missileDamage);
        bombDamage = d == null || bombDamage == null ? null : bombDamage + d;
      case 'QuantumDrive':
        quantumSpeed ??= n(s, Measure.quantumSpeed);
        quantumSpool ??= n(s, Measure.quantumSpool);
      case 'Radar':
        // Aim assist reaches from its least (no power) to its most (every
        // pip), in step with the radar's pips (Erkul: 1,200 + 410 x 5/6 =
        // 1,542 m on 5 of 6).
        final most = n(s, Measure.aimAssistMax);
        final least = n(s, Measure.aimAssistMin) ?? most;
        if (!off && most != null && least != null) {
          final given = (allocation[slot.port.path] ?? powerMax).clamp(0, powerMax).toDouble();
          final reach = powerMax <= 0 ? most : least + (most - least) * given / powerMax;
          if (reach > (aimAssistMax ?? 0)) {
            aimAssistMax = reach;
            aimAssistMin = least;
          }
        }
    }

    final networked = s.containsKey(Measure.powerDraw) ||
        s.containsKey(Measure.coolantDraw) ||
        s.containsKey(Measure.powerGeneration) ||
        s.containsKey(Measure.coolantGeneration);
    if (!networked) continue;

    final coolantMax = n(s, Measure.coolantDraw) ?? 0;
    final coolantMin = n(s, Measure.coolantDrawMin) ?? coolantMax;
    final emMax = n(s, Measure.emissionEmMax) ?? 0;
    final emMin = n(s, Measure.emissionEmIdle) ?? emMax;

    // A part's own pips: what it's given, and how far between its least
    // and most that is.
    double given() => (allocation[slot.port.path] ?? powerMax).clamp(powerMin, powerMax).toDouble();
    double fraction(double g) => powerMax == powerMin ? 1 : (g - powerMin) / (powerMax - powerMin);
    void draws(double g) {
      // Thrusters aren't counted against the plant: no pips for them either.
      if (powerMax <= 0 || !inMode(type) || type.contains('Thruster')) return;
      consumers.add(PowerUse(
          path: slot.port.path, itemId: id, type: type, min: powerMin, max: powerMax, allocated: g));
    }

    // The coolers' full output counts whether they run or not.
    if (type == 'Cooler') {
      coolingCapacity += (n(s, Measure.coolantGeneration) ?? n(s, Measure.coolingRate) ?? 0) *
          rangeModifier(s[Measure.powerRanges]?.text, powerMax);
    }
    if (off && !const {'QuantumDrive', 'PowerPlant', 'Turret', 'TurretBase', 'WeaponGun'}.contains(type)) {
      draws(0);
      continue;
    }
    switch (type) {
      case 'QuantumDrive':
        // Counted as heat, not as a draw on the plant (as the published
        // totals do).
        add(em, type, emMax);
        add(cooling, type, coolantMax + powerMax);
      // Past the ship's shield pool a generator stays off.
      case 'Shield' when shields < maxShields:
        shields++;
        final g = given();
        final f = fraction(g);
        draws(g);
        add(em, type, emMin + (emMax - emMin) * f);
        add(cooling, type, coolantMin + (coolantMax - coolantMin) * f);
        add(power, type, g);
        if (inMode(type)) {
          shieldHp += n(s, Measure.shieldHp) ?? 0;
          shieldRegen += (n(s, Measure.shieldRegen) ?? 0) * rangeModifier(s[Measure.powerRanges]?.text, g);
        }
      case 'Shield':
        break;
      case 'Turret' || 'TurretBase' || 'WeaponGun':
        add(em, type, emMax);
        if (type != 'WeaponGun') add(cooling, type, coolantMax);
        add(power, type, powerMax);
        weaponPowerUncapped += powerMax;
        if (type == 'WeaponGun') weaponGunPower += powerMax;
      case 'FlightController':
        final g = given();
        draws(g);
        add(em, type, emMin + (emMax - emMin) * fraction(g));
        add(power, type, g);
      case 'PowerPlant':
        plantEm += emMax;
        final segments = n(s, Measure.powerGeneration) ?? n(s, Measure.powerOutput) ?? 0;
        plantGeneration += segments;
        if (segments > 0) plants.add((segments: segments, size: spec.size ?? 0));
        coolingGenerated += n(s, Measure.coolantGeneration) ?? 0;
        coolingCapacity += n(s, Measure.coolantGeneration) ?? 0;
      case 'Cooler':
        final g = given();
        draws(g);
        add(em, type, emMin + (emMax - emMin) * fraction(g));
        add(power, type, g);
        coolingGenerated += (n(s, Measure.coolantGeneration) ?? n(s, Measure.coolingRate) ?? 0) *
            rangeModifier(s[Measure.powerRanges]?.text, g);
      default:
        // A radar, life support, a jump drive…: its draw is also its heat.
        final g = given();
        draws(g);
        add(em, type, emMin + (emMax - emMin) * fraction(g));
        add(cooling, type, g);
        add(power, type, g);
    }
    irTotal += n(s, Measure.emissionIr) ?? 0;
  }

  // No armor part in the ports (a ground vehicle's): the ship's own record
  // of its hull armor.
  if (!armorPart) {
    armorEm = n(ship, Measure.signalEm) ?? 1;
    armorIr = n(ship, Measure.signalIr) ?? 1;
  }

  // The guns share the ship's weapon pool: their draw is capped at it, and
  // their EM scaled down with it. Pips on the pool scale both further.
  // Weapon pips past what the guns draw: on the plant's budget, but they
  // heat and emit nothing (erkul.games, 2026-10-18: the Shiv's EM on 5 weapon
  // pips is its EM on the 4.2 its guns draw).
  var idleWeaponPips = 0.0;
  if (weaponGunPower > 0) {
    final pooled = weaponPool == null ? weaponGunPower : weaponGunPower.clamp(0, weaponPool).toDouble();
    // The pool's pips are the ship's weapon pool (the Shiv's 6), whole, as
    // the game's power screen shows them; with none on record, the guns'
    // draw. Unset, the guns draw what the stock totals count.
    final pips = weaponPool ?? pooled;
    final g = (allocation[kWeaponPoolPath] ?? pooled).clamp(0, pips).toDouble();
    power['WeaponGun'] = g;
    if (g > pooled) idleWeaponPips = g - pooled;
    consumers.add(PowerUse(path: kWeaponPoolPath, type: 'WeaponGun', min: 0, max: pips, allocated: g));
    var scale = 1.0;
    if (weaponPool != null && weaponPowerUncapped > weaponPool) scale = weaponPool / weaponPowerUncapped;
    // Pips past what the guns draw charge them faster; they emit no more.
    if (pooled > 0) scale *= (g < pooled ? g : pooled) / pooled;
    em['WeaponGun'] = (em['WeaponGun'] ?? 0) * scale;
  }

  bool counted(String type) => inMode(type) && !type.contains('Thruster');
  final powerUsed = [for (final e in power.entries) if (counted(e.key)) e.value].fold(0.0, (a, b) => a + b);
  final powerDrawn = powerUsed - idleWeaponPips;
  final coolingUsed =
      [for (final e in cooling.entries) if (counted(e.key)) e.value].fold(0.0, (a, b) => a + b) + powerDrawn;

  final generated = _availablePower(plants) ?? (plantGeneration > 0 ? plantGeneration.roundToDouble() : 0.0);
  final emPerSegment = plants.isNotEmpty && generated > 0 ? plantEm / generated : 0.0;
  final emPowerPlant = (emPerSegment * powerDrawn * armorEm).roundToDouble();
  final emParts = [
    for (final e in em.entries)
      if (counted(e.key)) (e.value * armorEm).roundToDouble(),
  ].fold(0.0, (a, b) => a + b);
  final coolingFraction = coolingGenerated > 0 ? coolingUsed / coolingGenerated : 0.0;

  return LoadoutStats(
    mode: mode,
    powerGenerated: generated,
    powerUsed: powerUsed,
    consumers: consumers,
    coolingGenerated: coolingGenerated,
    coolingCapacity: coolingCapacity,
    coolingUsed: coolingUsed,
    em: emParts + emPowerPlant,
    emPowerPlant: emPowerPlant,
    // The coolers' IR, as hot as the share of cooling in use.
    ir: (irTotal * armorIr * coolingFraction).roundToDouble(),
    dps: dps,
    dpsSustained: sustained,
    alpha: alpha,
    missiles: missiles,
    missileDamage: missileDamage,
    crewDps: crewDps,
    crewSustained: crewSustained,
    crewAlpha: crewAlpha,
    pilotGuns: pilotGuns,
    crewGuns: crewGuns,
    bombs: bombs,
    bombDamage: bombs == 0 ? null : bombDamage,
    shieldHp: shieldHp,
    shieldRegen: shieldRegen,
    quantumSpeed: quantumSpeed,
    quantumSpool: quantumSpool,
    aimAssistMin: aimAssistMin,
    aimAssistMax: aimAssistMax,
    crossSection: _largest([
      n(ship, Measure.crossSectionLength),
      n(ship, Measure.crossSectionWidth),
      n(ship, Measure.crossSectionHeight),
    ]),
    unknownParts: unknown,
  );
}

/// What several power plants deliver together: each gives its share
/// (its segments over the plant count, rounded) and every plant past the
/// first adds the plants' summed sizes. One plant is just its segments.
/// Null without a plant.
double? _availablePower(List<({double segments, int size})> plants) {
  if (plants.isEmpty) return null;
  final count = plants.length;
  var base = 0;
  var sizes = 0;
  for (final p in plants) {
    base += (p.segments / count).round();
    sizes += p.size;
  }
  return base <= 0 ? null : (base + (count - 1) * sizes).toDouble();
}

/// The performance a part's `power_ranges` ([Measure.powerRanges]) give it
/// on [segments]: the modifier of the last range starting at or below
/// them; 1 without ranges.
double rangeModifier(String? ranges, double segments) {
  if (ranges == null) return 1;
  var modifier = 1.0;
  var found = false;
  for (final pair in ranges.split(' ')) {
    final parts = pair.split(':');
    if (parts.length != 2) throw FormatException('bad power range "$pair" in "$ranges"');
    final start = double.parse(parts[0]);
    if (start <= segments + 1e-9) {
      modifier = double.parse(parts[1]);
      found = true;
    }
  }
  return found ? modifier : 1;
}

double? _largest(List<double?> values) {
  double? best;
  for (final v in values) {
    if (v != null && (best == null || v > best)) best = v;
  }
  return best;
}
