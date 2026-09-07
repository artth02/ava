import '../../core/logging/console_log.dart';
import '../../domain/entities/voice_intent.dart';
import '../../domain/repositories/intent_parser.dart';

/// Tries the instant keyword parser first and only pays for the LLM when it
/// has to.
///
///  * [fast] ([FakeIntentParser]) runs synchronously-fast. If it returns an
///    actionable intent at or above [keywordCutoff] confidence, that wins — no
///    LLM round-trip.
///  * otherwise [slow] ([OllamaIntentParser]) runs; an actionable result wins.
///  * otherwise the [fast] result is returned — a weak keyword hit still beats
///    nothing.
class FastPathIntentParser implements IntentParser {
  FastPathIntentParser({
    required this.fast,
    required this.slow,
    this.log,
    this.keywordCutoff = 0.8,
  });

  final IntentParser fast;
  final IntentParser slow;
  final ConsoleLog? log;
  final double keywordCutoff;

  @override
  Future<VoiceIntent> parse(
    String transcript, {
    IntentLanguage language = IntentLanguage.unknown,
  }) async {
    final quick = await fast.parse(transcript, language: language);
    if (quick.isActionable && quick.confidence >= keywordCutoff) {
      log?.info('Intent: keyword match (${quick.confidence.toStringAsFixed(2)})');
      return quick;
    }

    VoiceIntent llm;
    try {
      llm = await slow.parse(transcript, language: language);
    } catch (_) {
      llm = VoiceIntent.none;
    }
    if (llm.isActionable) return llm;

    return quick.isActionable ? quick : llm;
  }
}
