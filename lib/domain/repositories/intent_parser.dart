import '../entities/voice_intent.dart';

/// Layer 2 contract: raw transcript -> structured [VoiceIntent].
///
/// Implementations:
///  * `OllamaIntentParser` — local LLM, rigid JSON system prompt.
///  * `FakeIntentParser`  — offline keyword rules, always available.
abstract interface class IntentParser {
  /// Parses [transcript] into an intent. Must never throw for ordinary input;
  /// on failure return [VoiceIntent.none]. May throw only on programmer error.
  Future<VoiceIntent> parse(
    String transcript, {
    IntentLanguage language = IntentLanguage.unknown,
  });
}
