/// What the Live screen puts up front: which situation the pilot is in, and
/// which readings are in trouble. Every limit is ours, not the game's.
library;

import '../loadout/gear_stats.dart';
import 'game_telemetry.dart';

/// What the pilot is doing. Combat is not one of them: it changes how
/// countermeasures are shown, and the scene still names what the ship is doing.
enum LiveScene {
  quantum,
  flying,
  landed,

  /// In a ship that doesn't say whether it has landed.
  inShip,
  onFoot,

  /// Floating, or with nothing to breathe.
  outside,
}

enum LiveLevel { normal, warn, danger }

/// Problems the game has no lamp for.
enum LiveAlert { noAir, tooCold, tooHot, oxygenLow, healthLow, refuel }

typedef LiveFocus = ({LiveScene scene, bool combat, List<LiveAlert> alerts});

LiveLevel _below(int? percent, {required int warn, required int danger}) => switch (percent) {
      null => LiveLevel.normal,
      final p when p < danger => LiveLevel.danger,
      final p when p < warn => LiveLevel.warn,
      _ => LiveLevel.normal,
    };

/// Under these a reading turns amber; each bar on the screen marks its own.
const kHullWarn = 60;
const kShieldWarn = 50;

/// What the game reports in vacuum (seen on foot, 2026-12-22): absolute zero,
/// standing for "no temperature", not a cold to rate armor against.
const kVacuumCelsius = -273;
const kOxygenWarn = 50;
const kHealthWarn = 60;
const kFuelWarn = 25;
const kNeedWarn = 30;

LiveLevel hullLevel(int? percent) => _below(percent, warn: kHullWarn, danger: 30);
LiveLevel shieldLevel(int? percent) => _below(percent, warn: kShieldWarn, danger: 25);
LiveLevel oxygenLevel(int? percent) => _below(percent, warn: kOxygenWarn, danger: 25);
LiveLevel healthLevel(int? percent) => _below(percent, warn: kHealthWarn, danger: 30);
LiveLevel fuelLevel(int? percent) => _below(percent, warn: kFuelWarn, danger: 10);

/// Hunger and thirst.
LiveLevel needLevel(int? percent) => _below(percent, warn: kNeedWarn, danger: 10);

/// Flares or noise left of [full]: none, or a quarter and under.
LiveLevel countermeasureLevel(int? left, int full) =>
    left != null && (left == 0 || left * 4 <= full) ? LiveLevel.warn : LiveLevel.normal;

/// [warnings] as the screen holds them; [rated] is what the worn armor takes,
/// null when not known.
LiveFocus liveFocus(LiveState state, Set<LiveWarning> warnings, {GearRange? rated}) {
  final ship = state.ship;
  final pilot = state.pilot;
  final place = state.place;
  final floating = pilot?.posture == Posture.eva;
  // Whether what is outside reaches the pilot, not a cabin.
  final exposed = ship == null || floating;
  final noAir = exposed && place?.breathable == false;

  final scene = exposed
      ? (floating || noAir ? LiveScene.outside : LiveScene.onFoot)
      : ship.quantum == QuantumStatus.travelling
          ? LiveScene.quantum
          : switch (ship.landed) {
              true => LiveScene.landed,
              false => LiveScene.flying,
              null => LiveScene.inShip,
            };

  final temperature = place?.temperature;
  return (
    scene: scene,
    combat: ship != null &&
        !floating &&
        (warnings.contains(LiveWarning.missile) || warnings.contains(LiveWarning.incomingFire)),
    alerts: [
      if (noAir) LiveAlert.noAir,
      if (exposed && rated != null && temperature != null) ...[
        if (temperature > kVacuumCelsius && temperature < rated.min) LiveAlert.tooCold,
        if (temperature > rated.max) LiveAlert.tooHot,
      ],
      if (oxygenLevel(pilot?.oxygen) == LiveLevel.danger) LiveAlert.oxygenLow,
      if (healthLevel(pilot?.health) == LiveLevel.danger) LiveAlert.healthLow,
      if (scene == LiveScene.landed &&
          (fuelLevel(ship?.hydrogen) != LiveLevel.normal || fuelLevel(ship?.quantumFuel) != LiveLevel.normal))
        LiveAlert.refuel,
    ],
  );
}
