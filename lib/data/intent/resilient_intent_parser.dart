import '../../domain/entities/voice_intent.dart';
import '../../domain/repositories/intent_parser.dart';

/// Runs [primary]; if it yields a non-actionable result (or throws), retries
/// with [fallback]. This is how the app degrades from Ollama to keyword rules
/// without the call sites knowing which engine answered.
class ResilientIntentParser implements IntentParser {
  const ResilientIntentParser({required this.primary, required this.fallback});

  final IntentParser primary;
  final IntentParser fallback;

  @override
  Future<VoiceIntent> parse(
    String transcript, {
    IntentLanguage language = IntentLanguage.unknown,
  }) async {
    VoiceIntent result;
    try {
      result = await primary.parse(transcript, language: language);
    } catch (_) {
      result = VoiceIntent.none;
    }
    if (result.isActionable) return result;
    return fallback.parse(transcript, language: language);
  }
}
