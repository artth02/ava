import 'package:freezed_annotation/freezed_annotation.dart';

import 'ship_component.dart';

part 'ship_config.freezed.dart';
part 'ship_config.g.dart';

/// Broad size bracket used for hangar / landing-pad gating.
enum ShipSize {
  @JsonValue('vehicle')
  vehicle,
  @JsonValue('snub')
  snub,
  @JsonValue('small')
  small,
  @JsonValue('medium')
  medium,
  @JsonValue('large')
  large,
  @JsonValue('capital')
  capital,
}

/// Primary specification entity for a ship (spec §"Ship Entity Layer").
///
/// Maps a manufacturer ship + its fitted loadout into A.V.A. Component rollups
/// are computed, not stored, so a loadout can never drift out of sync with
/// [components].
@freezed
abstract class ShipConfig with _$ShipConfig {
  const ShipConfig._();

  @Assert('id != ""', 'id must not be empty')
  @Assert('name != ""', 'name must not be empty')
  @Assert('crewMin >= 0', 'crewMin must be >= 0')
  @Assert('crewMax >= crewMin', 'crewMax must be >= crewMin')
  const factory ShipConfig({
    required String id,
    required String name,
    required String manufacturer,

    /// e.g. `Light Fighter`, `Medium Freight`, `Exploration`.
    @Default('') String role,
    @Default(ShipSize.small) ShipSize size,
    @Default(1) int crewMin,
    @Default(1) int crewMax,
    @Default(<ShipComponent>[]) List<ShipComponent> components,
  }) = _ShipConfig;

  factory ShipConfig.fromJson(Map<String, dynamic> json) =>
      _$ShipConfigFromJson(json);

  // ---- computed rollups -----------------------------------------------------

  Iterable<ShipComponent> componentsOfType(ComponentType type) =>
      components.where((ShipComponent c) => c.type == type);

  int get weaponCount => componentsOfType(ComponentType.weapon).length;

  int get shieldCount => componentsOfType(ComponentType.shieldGenerator).length;

  /// Highest component [ShipComponent.size] fitted, or 0 when empty.
  int get maxComponentSize => components.isEmpty
      ? 0
      : components
          .map((ShipComponent c) => c.size)
          .reduce((int a, int b) => a > b ? a : b);

  bool get isMultiCrew => crewMax > 1;
}
