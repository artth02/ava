import '../../core/logging/console_log.dart';
import '../../domain/entities/voice_intent.dart';
import '../../domain/repositories/intent_parser.dart';

/// Tries the instant keyword parser first and only pays for the slower engine
/// when it has to.
///
///  * [fast] ([FakeIntentParser]) runs synchronously-fast. If it returns an
///    actionable intent at or above [keywordCutoff] confidence, that wins — no
///    slow-path round-trip.
///  * otherwise [slow] (e.g. `EmbeddingIntentParser`) runs; an actionable
///    result wins.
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

  /// Semantic action ids the user has enabled as voice commands (kept in sync by
  /// the provider). When set, a confident keyword hit for an action *outside*
  /// this set is returned as-is — the LLM would only be asked to confirm a
  /// command that is going to be rejected downstream anyway.
  Set<String>? allowedActions;

  @override
  Future<VoiceIntent> parse(String transcript) async {
    final quick = await fast.parse(transcript);
    if (quick.isActionable && quick.confidence >= keywordCutoff) {
      log?.info('Intent: keyword match (${quick.confidence.toStringAsFixed(2)})');
      return quick;
    }
    final allowed = allowedActions;
    if (allowed != null &&
        quick.isActionable &&
        !allowed.contains(quick.action)) {
      return quick; // disabled command — don't pay for the LLM
    }

    VoiceIntent llm;
    try {
      llm = await slow.parse(transcript);
    } catch (_) {
      llm = VoiceIntent.none;
    }
    if (llm.isActionable) return llm;

    return quick.isActionable ? quick : llm;
  }
}
