# Loadout simulation

What the Hangar's stats panel shows for a ship as the pilot has it: power,
cooling, EM and IR signature, the pilot's damage, missiles, shields and the
quantum drive, in either power mode, with power segments ("pips") moved
between parts. Code: `simulateLoadout` in
`lib/game/domain/loadout/loadout_simulator.dart` (pure Dart), fed by
`resolveLoadout` (`loadout.dart`: a ship's ports with the pilot's parts in
them) and each part's corpus measures.

## Where the rules come from

The stock totals api.star-citizen.wiki publishes for every ship (vehicle
`power`, `cooling`, `signature`, `weaponry`) are computed by
[ScDataDumper](https://github.com/octfx/ScDataDumper)
(`src/Services/Vehicle/EmissionAggregator.php`, `WeaponDpsAggregator.php`)
from the game files. The simulator follows the same rules at full power, so a
stock ship simulates to the numbers the wiki shows, and adds what the stock
totals don't cover: a different loadout, the other power mode's EM, and pips.
`tool/lore/sim_check.dart` checks every ship against those totals (below).

## The model

Every part in the port tree is visited once. A docked vehicle
(`NOITEM_Vehicle…`) is skipped: it's its own ship. A part counts toward power,
cooling and signature only when it has a resource network (the corpus holds
a draw or a generation for it).

**Power generated.** A single plant gives its segments
(`resource_network.generation.power`). Several plants share: each gives its
segments divided by the plant count, rounded, and every plant past the first
adds the plants' summed sizes. Two SonicLite (13, size 1) make 7 + 7 + 1 x 2 =
16; three Radix (10, size 0) make 3 + 3 + 3 = 9.

**Power used**, per part at its most (`usage.power.max`), grouped by item type:

| Part | Power | Cooling (heat) | EM |
|---|---|---|---|
| Shield generator | its draw | its coolant draw | its EM max |
| Gun (`WeaponGun`) | pooled, see below | none | pooled, see below |
| Turret, turret base | its draw | its coolant draw | its EM max |
| Flight controller | its draw | none | its EM max |
| Cooler | its draw | none (it makes cooling) | its EM max |
| Power plant | none (it makes power) | see below | see below |
| Quantum drive | none | its coolant draw + its power draw | its EM max |
| Anything else (radar, life support, jump drive…) | its draw | its power draw | its EM max |

Thrusters are left out of power, cooling and EM.

**Shields.** Only as many generators as the ship's shield pool allows are on
(`power_pools.Shield`, "shieldsMax"); the rest count for nothing. A ship with
no shield pool (most ground vehicles) powers none.

**Guns** share the ship's weapon pool (`power_pools.WeaponGun`, "weaponPool";
-1 is no limit): their summed draw is capped at it, and their EM scaled by
pool / total weapon draw when the draw is over the pool.

**Modes.** Shields mode leaves the quantum drive out; quantum mode leaves the
shields out. Everything else is on in both.

**Cooling used** = the heat of every part on in the mode (the table's column)
+ the power used: the power plant heats with what it delivers. **Cooling
generated** = the coolers' `generation.coolant`.

**EM** = every part's EM (group by group, times the armor's EM multiplier,
rounded) + the power plant's: its EM max over the power it can make (EM per
segment), times the power used, times the armor multiplier. **IR** = every
part's IR (the coolers') times the armor's IR multiplier times the share of
cooling in use.

**Armor multipliers** come from the ship's armor part (`armor.signal_*`), or,
when no port holds one (ground vehicles), from the ship's own `armor` record.

**The pilot's damage** is every gun not in a crew turret (a port whose
category is Manned, Remote, PDC or Autonomous Turrets), plus the guns of the
turrets the pilot can slave (`turrets[].is_pilot_slaveable`, "pilotTurrets"):
burst DPS (`damage.burst`), sustained DPS over a minute
(`damage.sustained_60s`) and alpha (`damage.alpha_total`). Missiles: how many,
and their damage summed.

## Pips

Stock totals put every part at its most. A part with a power range (a
shield, a cooler, a radar) can be given fewer segments, down to its least
(`usage.power.min`), or switched off below it; the guns get one pooled entry,
from 0 to the ship's weapon pool in whole pips (the Shiv's 6, as the game's
power screen and erkul.games show it, not the 3.3 its guns draw; unset, the
guns draw what the stock totals count). A part on fewer segments:

- draws that many segments;
- emits and needs cooling in proportion, linearly between its least and
  most (`emission.em_min`..`em_max`, `usage.coolant.min`..`max`);
- works at its power range's modifier (`power_ranges`: "1:0.7 2:0.85 3:1",
  a shield on one segment regenerates at 70%): a cooler's cooling, a shield's
  regeneration. A shield's HP pool is unchanged; it refills slower.
- a radar's aim assist reaches from its least (`aim_assist.distance_min`, no
  power) toward its most in step with its pips: the Chernykh on 5 of 6 reaches
  1,200 + 410 x 5/6 = 1,542 m, as erkul.games shows it.

Checked against erkul.games (2026-10-18, the Shiv, its right cooler off, two
pip spreads: weapons/thrusters/shield/radar/life support/cooler 5/1/3/5/1/3 and
1/3/3/6/2/3). The weapon pool, aim assist and EM now agree on both (11,626
vs 11.6k; 12,715 vs 12.7k): weapon pips past what the guns draw (the Shiv's
4.2) are on the plant's budget but heat and emit nothing. Cooling is the
miss: 77.1% vs 76% and 85.3% vs 81% (IR follows it, 4,691 vs 4.5k on the
second). Both would fit if Erkul counted half the flight controller's draw as
heat, but two samples can't tell that from another rule: documented, not
tuned, until more checks agree.

## Crafted quality

A part a blueprint makes can be marked crafted at a quality (1-1000) in the
Hangar. Its blueprint detail gives, per ingredient group, the factor a stat
takes at each quality (`value_segments`, piecewise-linear; most curves are
x0.85 at 0, x1 at 500, x1.15 at 1000); groups on the same stat multiply
(`part_quality.dart`). The simulator scales that port's own measures by them
(`partFactors`) before anything else, so a crafted cooler's better coolant
rating feeds cooling, IR and the rest like a different cooler would. A stat
whose property `kQualityProperties` doesn't map moves nothing (stage 1 logs
them).

## Aim assist and cross-section

The readout's aim assist is the strongest radar's `radar.aim_assist`
(`distance_min_assignment`..`distance_max_assignment`), crafted quality
included. The cross-section is the ship's published `cross_section`, the
largest of its three values; a loadout doesn't change it.

## Where it knowingly differs

**EM in quantum mode.** The published totals price the power plant's EM at
the shields-mode power in both modes (Gladius: 40,520). The simulator prices
it at the power drawn in the mode being shown (37,164), so the quantum-mode
EM falls with the shields off, and moves with pips. `sim_check` prints the
published way too ("EM, quantum (API way)"), which matches.

## Checked against the published totals

`dart run tool/lore/sim_check.dart` (stage 1's `normalized.json`, 2026-09-28,
4.10.1-LIVE), 290 ships with stock totals:

| Stat | Within 1% |
|---|---|
| Power generated | 290 / 290 |
| Power used (either mode) | 284 / 290 |
| Cooling generated | 289 / 290 |
| Cooling used (either mode) | 284 / 290 |
| EM, shields; EM, quantum the published way | 282 / 290 |
| IR (either mode) | 284 / 290 |
| Pilot DPS / sustained / alpha | 228 / 256, 228, 231 |

Gladius, Arrow and Cutlass Black match every stat (`sim_check`'s default
ships; `test/game/domain/loadout_simulator_test.dart` pins the Gladius part
by part).

**Known misses, not tuned away:**

- **Javelin and the Idris (6 ships):** they hold parts the wiki's item list
  doesn't have (the Idris's `RADR_GNRP_S03_Idris_TEMP` radar, the Javelin's
  coolers), so their draw and signature are missing. The editor shows those
  ports empty.
- **Pilot DPS on 28 ships:** the published totals decide which turrets the
  bridge controls from the ship's seat data (ScDataDumper's
  `turretControlMap`), which the API only partly exposes as
  `is_pilot_slaveable`; and a few special weapons (the Tiburon's beam) are
  left out of its sums. Run `sim_check --misses "pilot DPS"` for the list.

## What the data doesn't support (not shown)

- Weapon pips' effect on damage (capacitor regen): pips change only the guns'
  power and EM.
- Heat build-up over time, overheating, and component wear.
- Cross-section changes with a loadout (the ship's own cross-section is
  unchanged).
- Quantum range for a swapped drive (the API's range is the stock drive's).
