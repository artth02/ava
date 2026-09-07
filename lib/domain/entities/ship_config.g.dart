// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ship_config.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ShipConfig _$ShipConfigFromJson(Map<String, dynamic> json) => _ShipConfig(
  id: json['id'] as String,
  name: json['name'] as String,
  manufacturer: json['manufacturer'] as String,
  role: json['role'] as String? ?? '',
  size: $enumDecodeNullable(_$ShipSizeEnumMap, json['size']) ?? ShipSize.small,
  crewMin: (json['crewMin'] as num?)?.toInt() ?? 1,
  crewMax: (json['crewMax'] as num?)?.toInt() ?? 1,
  components:
      (json['components'] as List<dynamic>?)
          ?.map((e) => ShipComponent.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <ShipComponent>[],
);

Map<String, dynamic> _$ShipConfigToJson(_ShipConfig instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'manufacturer': instance.manufacturer,
      'role': instance.role,
      'size': _$ShipSizeEnumMap[instance.size]!,
      'crewMin': instance.crewMin,
      'crewMax': instance.crewMax,
      'components': instance.components.map((e) => e.toJson()).toList(),
    };

const _$ShipSizeEnumMap = {
  ShipSize.vehicle: 'vehicle',
  ShipSize.snub: 'snub',
  ShipSize.small: 'small',
  ShipSize.medium: 'medium',
  ShipSize.large: 'large',
  ShipSize.capital: 'capital',
};
