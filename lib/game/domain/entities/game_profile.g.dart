// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'game_profile.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_GameProfile _$GameProfileFromJson(Map<String, dynamic> json) => _GameProfile(
  id: json['id'] as String,
  displayName: json['displayName'] as String,
  executableName: json['executableName'] as String,
  llmSystemPrompt: json['llmSystemPrompt'] as String? ?? '',
  keybindSourcePath: json['keybindSourcePath'] as String? ?? '',
  confidenceThreshold:
      (json['confidenceThreshold'] as num?)?.toDouble() ?? 0.55,
  discoveryStatus:
      $enumDecodeNullable(_$DiscoveryStatusEnumMap, json['discoveryStatus']) ??
      DiscoveryStatus.unknown,
  executablePath: json['executablePath'] as String?,
  iconAssetPath: json['iconAssetPath'] as String?,
  initials: json['initials'] as String?,
);

Map<String, dynamic> _$GameProfileToJson(_GameProfile instance) =>
    <String, dynamic>{
      'id': instance.id,
      'displayName': instance.displayName,
      'executableName': instance.executableName,
      'llmSystemPrompt': instance.llmSystemPrompt,
      'keybindSourcePath': instance.keybindSourcePath,
      'confidenceThreshold': instance.confidenceThreshold,
      'discoveryStatus': _$DiscoveryStatusEnumMap[instance.discoveryStatus]!,
      'executablePath': instance.executablePath,
      'iconAssetPath': instance.iconAssetPath,
      'initials': instance.initials,
    };

const _$DiscoveryStatusEnumMap = {
  DiscoveryStatus.discovered: 'discovered',
  DiscoveryStatus.missing: 'missing',
  DiscoveryStatus.unknown: 'unknown',
};
