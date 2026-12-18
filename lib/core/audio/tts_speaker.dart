import '../../domain/entities/tts_voice.dart';

/// A synthesiser that turns a reply into audible speech (spec Layer 5 /
/// ADR-04). The app's one is Kokoro ([KokoroTtsSpeaker]); tests use a fake.
///
/// All methods degrade quietly — a missing model or a synth failure logs and
/// returns, it never throws into the command path.
abstract interface class TtsSpeaker {
  /// Whether this speaker can synthesise right now on this machine.
  Future<bool> isAvailable();

  /// Voices to offer for [languageTag], from the static catalogue.
  Future<List<TtsVoice>> voicesFor(String languageTag);

  /// Speak [text] with [voiceId] at [volume] (0..1). [speed] is a multiplier on
  /// the voice's natural pace (1 = as trained) and [pitch] a shift in semitones
  /// (0 = as trained, negative = deeper). [onStart] is called once, when the output actually starts (after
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
  /// (lowered while the pilot may be talking over it).
  Future<void> setVolume(double volume);

  Future<void> dispose();
}
