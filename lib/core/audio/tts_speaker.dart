import '../../domain/entities/tts_voice.dart';

/// A synthesiser that turns a confirmation string into audible speech
/// (spec Layer 5 / ADR-04).
///
/// One implementation per [TtsEngine]. All methods degrade quietly — a missing
/// engine, no network, or a synth failure logs and returns, it never throws
/// into the command path.
abstract interface class TtsSpeaker {
  TtsEngine get engine;

  /// Whether this engine can synthesise right now on this machine.
  Future<bool> isAvailable();

  /// Voices to offer for [languageTag]. [TtsEngine.system] enumerates the OS;
  /// the others return their slice of the static catalogue.
  Future<List<TtsVoice>> voicesFor(String languageTag);

  /// Speak [text] with [voiceId] at [volume] (0..1). [speed] is a multiplier on
  /// the voice's natural pace (1 = as trained) and [pitch] a shift in semitones
  /// (0 = as trained, negative = deeper); engines that cannot change them ignore
  /// them. [onStart] is called once, when the output actually starts (after
  /// synthesis or download), never when nothing is played. Completes when
  /// playback finishes, on [stop], or immediately on failure.
  Future<void> speak(
    String text, {
    required String voiceId,
    required String languageTag,
    required double volume,
    double speed = 1.0,
    double pitch = 0.0,
    void Function()? onStart,
  });

  /// Cut off any in-progress speech: a [speak] still synthesising plays
  /// nothing, one playing ends now.
  Future<void> stop();

  /// Change the volume (0..1) of the line playing now, without stopping it
  /// (lowered while the pilot may be talking over it). Engines that can only
  /// set a volume before speaking ignore it.
  Future<void> setVolume(double volume);

  Future<void> dispose();
}
