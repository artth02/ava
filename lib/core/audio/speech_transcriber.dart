import 'dart:typed_data';

/// Layer 1 → Layer 2 bridge: an utterance of PCM16LE audio becomes text.
abstract interface class SpeechTranscriber {
  /// Whether the engine can run (binary + model located).
  Future<bool> isReady();

  /// Human-readable engine + model, for the console log.
  Future<String> describe();

  /// Transcribes a mono 16 kHz PCM16LE buffer. [language] is an ISO-639-1 code
  /// (`en`, `pt`). Returns `''` for silence / no result / failure — never
  /// throws for ordinary input.
  Future<String> transcribe(Uint8List pcm16, {required String language});
}
