import 'package:freezed_annotation/freezed_annotation.dart';

part 'voice_intent.freezed.dart';
part 'voice_intent.g.dart';

/// Query language detected / declared for a [VoiceIntent].
enum IntentLanguage {
  @JsonValue('en')
  en,
  @JsonValue('pt')
  pt,
  @JsonValue('unknown')
  unknown,
}

/// Structured output of Layer 2 (Cognitive Processing).
///
/// The LLM (or [FakeIntentParser]) is constrained to emit exactly this shape.
/// [action] is a semantic identifier from [IntentCatalog] — NOT a raw Star
/// Citizen binding string. Layer 3 (Tactical Core) resolves [action] into a
/// concrete keybind for the active profile.
@freezed
abstract class VoiceIntent with _$VoiceIntent {
  const VoiceIntent._();

  @Assert('confidence >= 0 && confidence <= 1', 'confidence must be 0..1')
  @Assert('action != ""', 'action must not be empty')
  const factory VoiceIntent({
    /// Semantic action id, e.g. `toggle_landing_gear`. See [IntentCatalog].
    required String action,

    /// Optional sub-target, e.g. `shields`, `engines`, a POI name.
    String? target,

    /// Free-form structured parameters (counts, directions, magnitudes).
    @Default(<String, Object?>{}) Map<String, Object?> params,

    /// Model self-reported confidence, 0..1. Values below the profile
    /// threshold are rejected by the Tactical Core.
    @Default(0.0) double confidence,

    /// Original transcript this intent was derived from.
    @Default('') String sourceText,

    @Default(IntentLanguage.unknown) IntentLanguage language,
  }) = _VoiceIntent;

  factory VoiceIntent.fromJson(Map<String, dynamic> json) =>
      _$VoiceIntentFromJson(json);

  /// A non-actionable intent, used when parsing fails or confidence is zero.
  static const VoiceIntent none = VoiceIntent(action: 'noop');

  bool get isActionable => action != 'noop';
}
