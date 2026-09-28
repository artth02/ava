/// What a personal loadout adds up to: protection per body area, g-force
/// tolerance, the temperatures and radiation it keeps its wearer alive in,
/// pockets, weight, and each weapon as its attachments change it. The rules
/// (which are the game's, which are a model) are in
/// `docs/personal-loadout.md`; a stat no worn part reports is null, never 0.
library;

import '../lore/measure.dart';
import 'loadout.dart';
import 'personal_loadout.dart';

/// One body area's share taken off a hit, in percent.
class AreaProtection {
  const AreaProtection({required this.damage, this.stun});

  final double damage;
  final double? stun;
}

/// A range the worn armor keeps its wearer in, and the pieces that set its
/// ends (empty when every piece agrees).
class GearRange {
  const GearRange({required this.min, required this.max, this.limitedBy = const []});

  final double min;
  final double max;

  /// Item ids.
  final List<String> limitedBy;
}

class GearRadiation {
  const GearRadiation({required this.capacity, this.scrub, this.limitedBy = const []});

  final double capacity;
  final double? scrub;
  final List<String> limitedBy;
}

/// A weapon with its attachments applied.
class WeaponStats {
  const WeaponStats({
    required this.slotPath,
    required this.itemId,
    this.dps,
    this.alpha,
    this.rateOfFire,
    this.magazine,
    this.range,
    this.falloffStart,
    this.spreadMin,
    this.spreadMax,
    this.recoil,
    this.zoom,
    this.zoomMax,
    this.projectileSpeed,
  });

  final String slotPath;
  final String itemId;
  final double? dps;
  final double? alpha;
  final double? rateOfFire;

  /// Rounds in the magazine it holds.
  final double? magazine;
  final double? range;
  final double? falloffStart;

  /// Hip-fire cone, degrees.
  final double? spreadMin;
  final double? spreadMax;

  /// The attachments' recoil multiplier (0.7: 30% less); null when none
  /// changes it.
  final double? recoil;
  final double? zoom;
  final double? zoomMax;
  final double? projectileSpeed;
}

class GearStats {
  const GearStats({
    this.protection = const {},
    this.gforce,
    this.temperature,
    this.radiation,
    this.carry,
    this.mass,
    this.spareMagazines = 0,
    this.weapons = const [],
  });

  /// Only the areas something worn protects.
  final Map<BodyArea, AreaProtection> protection;

  /// Percent, the worn pieces added up.
  final double? gforce;
  final GearRange? temperature;
  final GearRadiation? radiation;

  /// µSCU.
  final double? carry;

  /// kg, everything worn and carried.
  final double? mass;
  final int spareMagazines;
  final List<WeaponStats> weapons;
}

double _round2(double v) => (v * 100).roundToDouble() / 100;

/// [slots] (from `resolveGear`) with [stats] (each part's measures by id).
GearStats simulateGear({
  required List<LoadoutSlot> slots,
  required Map<String, Map<Measure, MeasureValue>> stats,
}) {
  double? of(String? id, Measure m) => id == null ? null : stats[id]?[m]?.number;
  final worn = <BodySlot, String>{
    for (final s in slots)
      if (BodySlot.ofPath(s.port.path) case final b? when s.itemId != null) b: s.itemId!,
  };

  // Protection: an area takes what's left after the undersuit and the piece
  // over it, one multiplier after the other.
  double? reduction(BodySlot piece, Measure m) {
    final multipliers = [
      for (final id in [worn[BodySlot.undersuit], worn[piece]])
        if (of(id, m) case final r?) 1 - r / 100,
    ];
    if (multipliers.isEmpty) return null;
    return _round2((1 - multipliers.fold(1.0, (a, x) => a * x)) * 100);
  }

  final protection = <BodyArea, AreaProtection>{
    for (final area in BodyArea.values)
      if (reduction(area.piece, Measure.damageReduction) case final damage?)
        area: AreaProtection(damage: damage, stun: reduction(area.piece, Measure.stunReduction)),
  };

  // G-force: the pieces are built to add up (light, medium and heavy sets
  // come to -25, -50 and -100; a flight suit gives +90).
  final g = [for (final id in worn.values) ?of(id, Measure.gforceResistance)];

  // Temperature and radiation: what every worn armor piece covers, the
  // undersuit's alone when no armor is worn (the game doesn't publish how it
  // combines them; this is the conservative reading).
  final armor = [
    for (final b in const [BodySlot.helmet, BodySlot.core, BodySlot.arms, BodySlot.legs])
      ?worn[b],
  ];
  List<String> rated(Measure m) {
    final with_ = [for (final id in armor) if (of(id, m) != null) id];
    if (with_.isNotEmpty) return with_;
    final suit = worn[BodySlot.undersuit];
    return suit != null && of(suit, m) != null ? [suit] : const [];
  }

  GearRange? temperature;
  final hot = rated(Measure.temperatureMax);
  final cold = rated(Measure.temperatureMin);
  if (hot.isNotEmpty && cold.isNotEmpty) {
    final min = cold.map((id) => of(id, Measure.temperatureMin)!).reduce((a, b) => a > b ? a : b);
    final max = hot.map((id) => of(id, Measure.temperatureMax)!).reduce((a, b) => a < b ? a : b);
    final pieces = {...cold, ...hot};
    final agree = {
          for (final id in pieces) (of(id, Measure.temperatureMin), of(id, Measure.temperatureMax)),
        }.length ==
        1;
    temperature = GearRange(
      min: min,
      max: max,
      limitedBy: agree
          ? const []
          : [
              for (final id in pieces)
                if (of(id, Measure.temperatureMin) == min || of(id, Measure.temperatureMax) == max) id,
            ],
    );
  }

  GearRadiation? radiation;
  final shielded = rated(Measure.radiationCapacity);
  if (shielded.isNotEmpty) {
    final capacity = shielded.map((id) => of(id, Measure.radiationCapacity)!).reduce((a, b) => a < b ? a : b);
    final scrubs = [for (final id in shielded) ?of(id, Measure.radiationScrub)];
    final distinct = {for (final id in shielded) of(id, Measure.radiationCapacity)};
    radiation = GearRadiation(
      capacity: capacity,
      scrub: scrubs.isEmpty ? null : scrubs.reduce((a, b) => a < b ? a : b),
      limitedBy: distinct.length < 2
          ? const []
          : [for (final id in shielded) if (of(id, Measure.radiationCapacity) == capacity) id],
    );
  }

  final pockets = [for (final id in worn.values) ?of(id, Measure.carryCapacity)];
  final masses = [for (final s in slots) ?of(s.itemId, Measure.mass)];

  return GearStats(
    protection: protection,
    gforce: g.isEmpty ? null : _round2(g.fold(0.0, (a, x) => a + x)),
    temperature: temperature,
    radiation: radiation,
    carry: pockets.isEmpty ? null : pockets.fold<double>(0, (a, x) => a + x),
    mass: masses.isEmpty ? null : _round2(masses.fold(0.0, (a, x) => a + x)),
    spareMagazines: slots
        .where((s) => s.category == GearGroup.magazines.name && s.itemId != null && s.depth == 0)
        .length,
    weapons: [
      for (final s in slots)
        if (s.category == GearGroup.weapons.name && s.depth == 0 && s.itemId != null)
          _weapon(s, [
            for (final c in slots)
              if (c.port.path.startsWith('${s.port.path}/') && c.itemId != null) c.itemId!,
          ], of),
    ],
  );
}

/// [slot]'s weapon with [attachments] (item ids) applied: their multipliers
/// multiply, the magazine is the one fitted, the zoom the optic's.
WeaponStats _weapon(
  LoadoutSlot slot,
  List<String> attachments,
  double? Function(String?, Measure) of,
) {
  final id = slot.itemId!;
  double? product(Measure m) {
    final xs = [for (final a in attachments) ?of(a, m)];
    return xs.isEmpty ? null : xs.fold<double>(1, (a, x) => a * x);
  }

  double? times(double? v, List<double?> ms) {
    if (v == null) return null;
    return _round2(ms.fold(v, (a, m) => a * (m ?? 1)));
  }

  final damage = product(Measure.damageMultiplier);
  final rate = product(Measure.fireRateMultiplier);
  final magazine = [for (final a in attachments) ?of(a, Measure.ammoCapacity)];
  final optic = attachments.where((a) => of(a, Measure.zoom) != null).firstOrNull;
  return WeaponStats(
    slotPath: slot.port.path,
    itemId: id,
    dps: times(of(id, Measure.dps), [damage, rate]),
    alpha: times(of(id, Measure.alphaDamage), [damage]),
    rateOfFire: times(of(id, Measure.rateOfFire), [rate]),
    magazine: magazine.firstOrNull ?? of(id, Measure.ammoCapacity),
    range: of(id, Measure.range),
    falloffStart: of(id, Measure.falloffStart),
    spreadMin: times(of(id, Measure.spreadMin), [product(Measure.spreadMinMultiplier)]),
    spreadMax: times(of(id, Measure.spreadMax), [product(Measure.spreadMaxMultiplier)]),
    recoil: product(Measure.recoilMultiplier),
    zoom: of(optic, Measure.zoom),
    zoomMax: of(optic, Measure.zoomMax),
    projectileSpeed: times(of(id, Measure.projectileSpeed), [product(Measure.projectileSpeedMultiplier)]),
  );
}
