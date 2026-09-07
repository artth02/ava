import 'package:freezed_annotation/freezed_annotation.dart';

part 'ship_component.freezed.dart';
part 'ship_component.g.dart';

/// Functional class of a ship hardpoint / equipment slot.
enum ComponentType {
  @JsonValue('power_plant')
  powerPlant,
  @JsonValue('cooler')
  cooler,
  @JsonValue('shield_generator')
  shieldGenerator,
  @JsonValue('quantum_drive')
  quantumDrive,
  @JsonValue('quantum_fuel_tank')
  quantumFuelTank,
  @JsonValue('hydrogen_fuel_tank')
  hydrogenFuelTank,
  @JsonValue('weapon')
  weapon,
  @JsonValue('missile_rack')
  missileRack,
  @JsonValue('turret')
  turret,
  @JsonValue('main_thruster')
  mainThruster,
  @JsonValue('maneuvering_thruster')
  maneuveringThruster,
  @JsonValue('radar')
  radar,
  @JsonValue('other')
  other,
}

/// A single equipped item on a [ShipConfig].
///
/// [size] is the Star Citizen component size grade (0..12). [grade] is the
/// A/B/C/D efficiency letter; [itemClass] the manufacturer track
/// (Military / Civilian / Industrial / Competition / Stealth). Both are free
/// text because community data sources are not perfectly normalised.
@freezed
abstract class ShipComponent with _$ShipComponent {
  const ShipComponent._();

  @Assert('slotName != ""', 'slotName must not be empty')
  @Assert('size >= 0 && size <= 12', 'size must be 0..12')
  const factory ShipComponent({
    required String slotName,
    required ComponentType type,
    required int size,
    String? grade,
    String? itemClass,
    String? itemName,
  }) = _ShipComponent;

  factory ShipComponent.fromJson(Map<String, dynamic> json) =>
      _$ShipComponentFromJson(json);

  bool get isEquipped => (itemName ?? '').trim().isNotEmpty;
}
