enum VoiceGender { female, male, neutral }

/// Runtime usability of a voice on this machine right now.
enum VoiceAvailability {
  /// Ready to use.
  ready,

  /// The voice's model (and engine) is not installed yet: download it from
  /// Voice settings.
  needsModel,
}

/// Which synthesiser speaks a voice.
enum TtsEngine {
  /// Kokoro through sherpa-onnx, in-process: every voice but Thursday's.
  kokoro,

  /// Qwen3-TTS through `tts-server` (qwentts.cpp): a cloned voice, heavier
  /// (a 2 GB model, a resident process) and richer in delivery.
  qwen,
}

/// Range of the reply-speed multiplier (1 = the voice's natural pace).
const double kTtsSpeedMin = 0.5;
const double kTtsSpeedMax = 2.0;

/// Range of the reply pitch shift, in semitones (0 = the voice as trained). A few
/// semitones make a voice deeper or lighter; further, it stops being the same
/// speaker.
const double kTtsPitchMin = -3.0;
const double kTtsPitchMax = 3.0;

/// Whether two BCP-47 tags name the same language, ignoring the region: `en-GB`
/// and `en-US` are both English, so a British voice is offered where American
/// English was asked for.
bool sameLanguage(String a, String b) =>
    _primary(a) == _primary(b);

String _primary(String tag) =>
    tag.toLowerCase().replaceAll('_', '-').split('-').first;

/// One selectable A.V.A voice: a Kokoro speaker or a Qwen3-TTS cloned voice.
/// Both are offline and need their model on disk ([engine] says which).
class TtsVoice {
  const TtsVoice({
    required this.id,
    required this.label,
    required this.languageTag,
    required this.gender,
    this.isDefault = false,
    this.engine = TtsEngine.kokoro,
  });

  /// The Kokoro speaker name, e.g. `bf_emma`; a Qwen voice's own id.
  final String id;

  /// What speaks it.
  final TtsEngine engine;

  /// Short human label, e.g. `Emma`.
  final String label;

  /// BCP-47 tag this voice speaks, e.g. `en-GB`.
  final String languageTag;

  final VoiceGender gender;

  /// The voice A.V.A uses until the pilot picks one.
  final bool isDefault;

  @override
  bool operator ==(Object other) => other is TtsVoice && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'TtsVoice($id)';
}
