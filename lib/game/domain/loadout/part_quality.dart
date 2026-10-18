/// Crafting quality: what a crafted part's material quality (0-1000) does to
/// its stats, from its blueprint's ingredient groups
/// ([Measure.qualityModifiers]). Each group moves one or more stats
/// piecewise-linearly with quality (most: x0.85 at 0, x1 at 500, x1.15 at
/// 1000); groups on the same stat multiply. A part that isn't crafted (or
/// whose quality the pilot never set) is the stock part: x1 everywhere.
/// Pure.
library;

import '../lore/measure.dart';

/// Quality runs from this to [kQualityMax]; [kQualityStock] is x1 on every
/// curve the game publishes.
const kQualityMin = 1;
const kQualityMax = 1000;
const kQualityStock = 500;

/// The stats a blueprint property moves, as our [Measure]s. A property not
/// here is kept (shown by its key) but moves nothing we simulate.
const kQualityProperties = <String, List<Measure>>{
  'weapon_damage': [Measure.dps, Measure.dpsSustained, Measure.alphaDamage],
  'itemresource_coolantgeneration': [Measure.coolantGeneration, Measure.coolingRate],
  'itemresource_powergeneration': [Measure.powerGeneration, Measure.powerOutput],
  'shield_maxhealth': [Measure.shieldHp],
  'radar_maxaimassistdistance': [Measure.aimAssistMax],
  'radar_minaimassistdistance': [Measure.aimAssistMin],
  'health_maxhealth': [Measure.componentHealth],
  'quantum_speed': [Measure.quantumSpeed],
};

/// One ingredient group's effect on one property: (quality, factor) points,
/// quality ascending, linear between them.
class QualityModifier {
  QualityModifier(this.property, this.points) {
    if (property.isEmpty || points.length < 2) {
      throw FormatException('a quality modifier needs a property and two points: $property $points');
    }
    for (var i = 1; i < points.length; i++) {
      if (points[i].quality < points[i - 1].quality) {
        throw FormatException('quality points out of order for $property: $points');
      }
    }
  }

  final String property;
  final List<({double quality, double factor})> points;

  /// The factor at [quality], held at the ends outside the curve.
  double at(num quality) {
    final q = quality.toDouble();
    if (q <= points.first.quality) return points.first.factor;
    if (q >= points.last.quality) return points.last.factor;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      if (q <= b.quality) {
        final span = b.quality - a.quality;
        return span == 0 ? b.factor : a.factor + (b.factor - a.factor) * (q - a.quality) / span;
      }
    }
    return points.last.factor;
  }

  /// `property=quality:factor,quality:factor,…`, what [encodeQualityModifiers]
  /// joins.
  String encode() => '$property=${[for (final p in points) '${_n(p.quality)}:${_n(p.factor)}'].join(',')}';
}

String _n(double v) => v == v.roundToDouble() ? v.toInt().toString() : '$v';

String encodeQualityModifiers(List<QualityModifier> mods) => [for (final m in mods) m.encode()].join(' ');

/// [encodeQualityModifiers]'s text back; throws on a malformed entry.
List<QualityModifier> parseQualityModifiers(String text) => [
      for (final entry in text.split(' '))
        if (entry.isNotEmpty) _parseOne(entry),
    ];

QualityModifier _parseOne(String entry) {
  final eq = entry.indexOf('=');
  if (eq <= 0) throw FormatException('bad quality modifier "$entry"');
  return QualityModifier(entry.substring(0, eq), [
    for (final p in entry.substring(eq + 1).split(','))
      () {
        final parts = p.split(':');
        if (parts.length != 2) throw FormatException('bad quality point "$p" in "$entry"');
        return (quality: double.parse(parts[0]), factor: double.parse(parts[1]));
      }(),
  ]);
}

/// Every property's factor at [quality]: groups on one property multiply.
Map<String, double> propertyFactors(List<QualityModifier> mods, int quality) {
  final out = <String, double>{};
  for (final m in mods) {
    out[m.property] = (out[m.property] ?? 1) * m.at(quality);
  }
  return out;
}

/// The same as [Measure] factors, for what the simulator reads.
Map<Measure, double> measureFactors(List<QualityModifier> mods, int quality) {
  final out = <Measure, double>{};
  for (final e in propertyFactors(mods, quality).entries) {
    for (final m in kQualityProperties[e.key] ?? const <Measure>[]) {
      out[m] = (out[m] ?? 1) * e.value;
    }
  }
  return out;
}

/// [stats] with each number in [factors] scaled; the rest as they were.
Map<Measure, MeasureValue> scaleStats(Map<Measure, MeasureValue> stats, Map<Measure, double>? factors) {
  if (factors == null || factors.isEmpty) return stats;
  return {
    for (final e in stats.entries)
      e.key: switch ((e.value.number, factors[e.key])) {
        (final n?, final f?) => MeasureValue.number(n * f),
        _ => e.value,
      },
  };
}

/// The ship part types the Hangar simulates: their blueprints' quality is
/// fetched (`tool/lore/fetch_sources.dart`).
const kQualityPartTypes = {
  'WeaponGun', 'Cooler', 'Shield', 'Radar', 'PowerPlant', 'QuantumDrive', 'Missile',
  'WeaponMining', 'MiningModifier', 'TractorBeam', 'SalvageHead', 'SalvageModifier',
};

/// Properties where less is better (the API's `better_when: lower`).
const kLowerIsBetter = {'quantum_fuelrequirement'};
