/// Which synthesiser produces a voice (ADR-04). Also the user-facing "voice
/// source" choice.
enum TtsEngine {
  /// Microsoft Edge online neural TTS (WebSocket). Needs a network connection.
  edge,

  /// Kokoro-TTS ONNX, fully offline. Needs the model weights on disk.
  kokoro,

  /// The operating system's built-in TTS (`flutter_tts`). Always offline; the
  /// voice list comes from the OS, not the static catalogue.
  system,
}

enum VoiceGender { female, male, neutral }

/// Runtime usability of a voice on this machine right now.
enum VoiceAvailability {
  /// Ready to use.
  ready,

  /// Edge voice, but no network connection detected.
  needsNetwork,

  /// Kokoro voice, but the ONNX weights are not installed.
  needsModel,

  /// The engine is listed but cannot synthesise here (e.g. the OS voice service
  /// is missing).
  unsupported,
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

/// One selectable A.V.A voice for a given [languageTag].
class TtsVoice {
  const TtsVoice({
    required this.id,
    required this.label,
    required this.languageTag,
    required this.engine,
    required this.gender,
    this.isDefault = false,
  });

  /// Engine-native id: edge -> `pt-BR-FranciscaNeural`; kokoro -> `pf_dora`.
  final String id;

  /// Short human label, e.g. `Francisca — warm`.
  final String label;

  /// BCP-47 tag this voice speaks, e.g. `pt-BR`.
  final String languageTag;

  final TtsEngine engine;
  final VoiceGender gender;

  /// The recommended default for [languageTag] (ADR-04 immersive female).
  final bool isDefault;

  bool get requiresNetwork => engine == TtsEngine.edge;
  bool get requiresModel => engine == TtsEngine.kokoro;

  @override
  bool operator ==(Object other) => other is TtsVoice && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'TtsVoice($id)';
}
