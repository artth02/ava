import '../../../core/text/edit_distance.dart';
import '../../../core/text/phonetic.dart';
import '../../../domain/entities/voice_intent.dart';
import '../../domain/intent_catalog.dart';
import '../../../domain/repositories/intent_parser.dart';

/// Offline fallback for Layer 2 (ADR-02 degradation path).
///
/// Matches the transcript against [kIntentCatalog] keywords with three
/// stacked strategies so a mis-transcription still resolves:
///  1. exact substring / token match,
///  2. edit-distance similarity over a sliding token window,
///  3. phonetic-key match over the same window ("landing queer" → "gear").
///
/// Deterministic, zero-dependency — always available regardless of which
/// slower engine is configured.
class FakeIntentParser implements IntentParser {
  const FakeIntentParser({this.matchFloor = 0.8});

  /// Minimum blended score for a fuzzy/phonetic hit to count.
  final double matchFloor;

  /// Keywords shorter than this are matched exactly only — a 1-edit slip on a
  /// 4-letter word ("what" vs "chat") is not a real hit.
  static const int _minFuzzyLen = 5;

  @override
  Future<VoiceIntent> parse(String transcript) async {
    final text = _norm(transcript);
    if (text.isEmpty) return VoiceIntent.none.copyWith(sourceText: transcript);
    final words = text.split(' ');

    IntentSpec? best;
    var bestScore = 0.0;
    var bestLen = 0;

    for (final spec in kIntentCatalog) {
      for (final kw in spec.keywords) {
        final score = _scoreKeyword(text, words, _norm(kw));
        // Prefer a higher score; break ties toward the longer, more specific
        // keyword.
        if (score > bestScore ||
            (score == bestScore && score > 0 && kw.length > bestLen)) {
          best = spec;
          bestScore = score;
          bestLen = kw.length;
        }
      }
    }

    if (best == null || bestScore < matchFloor) {
      return VoiceIntent.none.copyWith(sourceText: transcript);
    }

    // exact ~0.95, floor hit ~0.6.
    final confidence = (0.35 + bestScore * 0.6).clamp(0.5, 0.95).toDouble();
    return VoiceIntent(
      action: best.action,
      confidence: confidence,
      sourceText: transcript,
    );
  }

  /// Best score in `0..1` for [keyword] appearing in [text] / its [words].
  double _scoreKeyword(String text, List<String> words, String keyword) {
    if (keyword.isEmpty) return 0;
    if (text.contains(keyword)) return 1;
    if (keyword.replaceAll(' ', '').length < _minFuzzyLen) return 0;

    final span = keyword.split(' ').length;
    if (span > words.length) return _blend(text, keyword);

    var best = 0.0;
    for (var i = 0; i + span <= words.length; i++) {
      final window = words.sublist(i, i + span).join(' ');
      final s = _blend(window, keyword);
      if (s > best) best = s;
      if (best == 1) break;
    }
    return best;
  }

  double _blend(String a, String b) {
    final ca = a.replaceAll(' ', '');
    final cb = b.replaceAll(' ', '');
    // Fuzzy: bounded absolute slip, then normalised.
    final dist = levenshtein(ca, cb, max: 2);
    final edit = dist <= 2
        ? 1 - dist / (ca.length >= cb.length ? ca.length : cb.length)
        : 0.0;
    // Phonetic: whole-phrase key equality.
    final ka = phoneticKey(ca);
    final phon = ka.length >= 4 && ka == phoneticKey(cb) ? 0.9 : 0.0;
    return edit > phon ? edit : phon;
  }

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r"[^a-z0-9 ]"), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
