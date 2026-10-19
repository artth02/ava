/// Pips within what the power plant makes, as the game deals them: every
/// draw gets at least its least, and nothing past the plant's output.
/// Pure: the Hangar's stats run [simulateLoadout] with what this returns.
library;

import 'loadout_simulator.dart';

/// [consumers]' segments fitted into [budget] (the plant's output less the
/// draws no pip moves). A draw in [chosen] keeps the pilot's pick (under its
/// least it is off, 0, and stays off); every
/// other starts at its least, and what's left goes round one segment at a
/// time in [consumers] order, each up to its most. If the picks alone
/// overrun (a mode switch, a new part), the last ones give way first, down
/// to their least. A budget below every draw's least leaves each at its
/// least: the ship is short of power, and the stats say so.
Map<String, double> fitToPlant(List<PowerUse> consumers, double budget, Map<String, double> chosen) {
  final out = <String, double>{
    for (final c in consumers)
      c.path: chosen.containsKey(c.path) ? _fit(c, chosen[c.path]!) : c.min,
  };
  double total() => out.values.fold(0.0, (a, b) => a + b);

  for (final c in consumers.reversed) {
    final over = total() - budget;
    if (over <= 1e-9) break;
    if (out[c.path]! <= 1e-9) continue; // off: nothing to give back
    out[c.path] = (out[c.path]! - over).clamp(c.min, c.max).toDouble();
  }

  final open = [for (final c in consumers) if (!chosen.containsKey(c.path)) c];
  var left = budget - total();
  while (left > 1e-9) {
    var gave = false;
    for (final c in open) {
      if (left <= 1e-9) break;
      final room = c.max - out[c.path]!;
      if (room <= 1e-9) continue;
      final step = [room, left, 1.0].reduce((a, b) => a < b ? a : b);
      out[c.path] = out[c.path]! + step;
      left -= step;
      gave = true;
    }
    if (!gave) break;
  }
  return out;
}

/// A pick for [c]: under its least the part is off (0), else within its range.
double _fit(PowerUse c, double v) => v < c.min - 1e-9 ? 0 : v.clamp(c.min, c.max).toDouble();

/// Runs [simulate] with the pilot's [chosen] pips fitted into the plant's
/// output ([fitToPlant]). A loadout with no plant on record (nothing to fit
/// into) runs as chosen.
LoadoutStats simulateWithinPlant(
  LoadoutStats Function(Map<String, double> allocation) simulate,
  Map<String, double> chosen,
) {
  final first = simulate(chosen);
  if (first.powerGenerated <= 0 || first.consumers.isEmpty) return first;
  final drawn = first.consumers.fold(0.0, (a, c) => a + c.allocated);
  final budget = first.powerGenerated - (first.powerUsed - drawn);
  return simulate(fitToPlant(first.consumers, budget, chosen));
}
