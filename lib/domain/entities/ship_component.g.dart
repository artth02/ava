// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ship_component.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ShipComponent _$ShipComponentFromJson(Map<String, dynamic> json) =>
    _ShipComponent(
      slotName: json['slotName'] as String,
      type: $enumDecode(_$ComponentTypeEnumMap, json['type']),
      size: (json['size'] as num).toInt(),
      grade: json['grade'] as String?,
      itemClass: json['itemClass'] as String?,
      itemName: json['itemName'] as String?,
    );

Map<String, dynamic> _$ShipComponentToJson(_ShipComponent instance) =>
    <String, dynamic>{
      'slotName': instance.slotName,
      'type': _$ComponentTypeEnumMap[instance.type]!,
      'size': instance.size,
      'grade': instance.grade,
      'itemClass': instance.itemClass,
      'itemName': instance.itemName,
    };

const _$ComponentTypeEnumMap = {
  ComponentType.powerPlant: 'power_plant',
  ComponentType.cooler: 'cooler',
  ComponentType.shieldGenerator: 'shield_generator',
  ComponentType.quantumDrive: 'quantum_drive',
  ComponentType.quantumFuelTank: 'quantum_fuel_tank',
  ComponentType.hydrogenFuelTank: 'hydrogen_fuel_tank',
  ComponentType.weapon: 'weapon',
  ComponentType.missileRack: 'missile_rack',
  ComponentType.turret: 'turret',
  ComponentType.mainThruster: 'main_thruster',
  ComponentType.maneuveringThruster: 'maneuvering_thruster',
  ComponentType.radar: 'radar',
  ComponentType.other: 'other',
};
