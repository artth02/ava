// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'voice_intent.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_VoiceIntent _$VoiceIntentFromJson(Map<String, dynamic> json) => _VoiceIntent(
  action: json['action'] as String,
  target: json['target'] as String?,
  params: json['params'] as Map<String, dynamic>? ?? const <String, Object?>{},
  confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
  sourceText: json['sourceText'] as String? ?? '',
  language:
      $enumDecodeNullable(_$IntentLanguageEnumMap, json['language']) ??
      IntentLanguage.unknown,
);

Map<String, dynamic> _$VoiceIntentToJson(_VoiceIntent instance) =>
    <String, dynamic>{
      'action': instance.action,
      'target': instance.target,
      'params': instance.params,
      'confidence': instance.confidence,
      'sourceText': instance.sourceText,
      'language': _$IntentLanguageEnumMap[instance.language]!,
    };

const _$IntentLanguageEnumMap = {
  IntentLanguage.en: 'en',
  IntentLanguage.pt: 'pt',
  IntentLanguage.unknown: 'unknown',
};
