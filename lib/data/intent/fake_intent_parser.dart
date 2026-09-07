import '../../domain/entities/voice_intent.dart';
import '../../domain/intent_catalog.dart';
import '../../domain/repositories/intent_parser.dart';

/// Offline fallback for Layer 2 (ADR-02 degradation path).
///
/// Pure keyword matching against [kIntentCatalog]. Deterministic, zero-dependency
/// — always available when Ollama is not. Confidence is a coarse function of how
/// specific the matched keyword was.
class FakeIntentParser implements IntentParser {
  const FakeIntentParser();

  @override
  Future<VoiceIntent> parse(
    String transcript, {
    IntentLanguage language = IntentLanguage.unknown,
  }) async {
    final text = transcript.toLowerCase().trim();
    if (text.isEmpty) return VoiceIntent.none;

    IntentSpec? best;
    var bestLen = 0;
    for (final spec in kIntentCatalog) {
      for (final kw in <String>[...spec.keywordsEn, ...spec.keywordsPt]) {
        if (text.contains(kw) && kw.length > bestLen) {
          best = spec;
          bestLen = kw.length;
        }
      }
    }

    if (best == null) return VoiceIntent.none.copyWith(sourceText: transcript);

    // 8-char keyword -> ~0.6, 20-char phrase -> ~0.9.
    final confidence = (0.5 + bestLen * 0.02).clamp(0.5, 0.95).toDouble();
    return VoiceIntent(
      action: best.action,
      confidence: confidence,
      sourceText: transcript,
      language: language,
    );
  }
}
