import 'entities/tts_voice.dart';

/// A ready-made way to speak: a Kokoro voice together with the pace and pitch it
/// is tried with. Kokoro has no "style" control, so tone is a matter of *which
/// voice*, *how fast* and *how deep* — these are starting points to tune by ear,
/// not promises about how a voice sounds.
class VoicePreset {
  const VoicePreset({
    required this.id,
    required this.voiceId,
    required this.speed,
    required this.pitch,
  });

  /// Stable key; the UI maps it to a label.
  final String id;

  /// A Kokoro voice in `kTtsVoiceCatalog`.
  final String voiceId;

  /// Multiplier on the natural pace ([kTtsSpeedMin]..[kTtsSpeedMax]).
  final double speed;

  /// Pitch shift in semitones ([kTtsPitchMin]..[kTtsPitchMax]); negative = deeper.
  final double pitch;

  /// Whether [voiceId], [speed] and [pitch] are exactly this preset.
  bool matches(String voiceId, double speed, double pitch) =>
      voiceId == this.voiceId &&
      (speed - this.speed).abs() < 1e-6 &&
      (pitch - this.pitch).abs() < 1e-6;
}

/// The presets offered for Kokoro, first = the default.
///
/// The voice choices come from Kokoro's own notes as I remember them, and are
/// unverified until listened to: `af_kore` reads as firm, `af_nicole` as soft and
/// breathy, `af_bella` as warm. Slower pace and a lower pitch push any of them
/// towards "commanding" or "velvet".
const List<VoicePreset> kVoicePresets = <VoicePreset>[
  VoicePreset(id: 'default', voiceId: 'bf_emma', speed: 1.0, pitch: 0.0),
  VoicePreset(id: 'commanding', voiceId: 'af_kore', speed: 0.95, pitch: -1.5),
  VoicePreset(id: 'velvet', voiceId: 'af_nicole', speed: 0.88, pitch: -1.0),
  VoicePreset(id: 'ironVelvet', voiceId: 'af_bella', speed: 0.90, pitch: -2.0),
];

/// The preset that exactly describes the current voice, pace and pitch, or null
/// when the player has tuned them away from every preset ("Custom").
VoicePreset? presetFor(String voiceId, double speed, double pitch) {
  for (final p in kVoicePresets) {
    if (p.matches(voiceId, speed, pitch)) return p;
  }
  return null;
}
