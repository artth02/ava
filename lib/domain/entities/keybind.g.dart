// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'keybind.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Keybind _$KeybindFromJson(Map<String, dynamic> json) => _Keybind(
  action: json['action'] as String,
  actionMap: json['actionMap'] as String? ?? '',
  device:
      $enumDecodeNullable(_$InputDeviceEnumMap, json['device']) ??
      InputDevice.keyboard,
  rawInput: json['rawInput'] as String? ?? '',
  keyTokens:
      (json['keyTokens'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  scancodes:
      (json['scancodes'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList() ??
      const <int>[],
  holdMs: (json['holdMs'] as num?)?.toInt(),
);

Map<String, dynamic> _$KeybindToJson(_Keybind instance) => <String, dynamic>{
  'action': instance.action,
  'actionMap': instance.actionMap,
  'device': _$InputDeviceEnumMap[instance.device]!,
  'rawInput': instance.rawInput,
  'keyTokens': instance.keyTokens,
  'scancodes': instance.scancodes,
  'holdMs': instance.holdMs,
};

const _$InputDeviceEnumMap = {
  InputDevice.keyboard: 'keyboard',
  InputDevice.mouse: 'mouse',
  InputDevice.gamepad: 'gamepad',
  InputDevice.joystick: 'joystick',
  InputDevice.unknown: 'unknown',
};
