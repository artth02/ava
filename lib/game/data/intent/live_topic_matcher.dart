import 'dart:typed_data';

import '../../../core/ml/text_embedder.dart';
import '../../domain/lore/question_parser.dart';
import '../../domain/telemetry/live_questions.dart';

/// How a live question's meaning compares: the closest topic with its score,
/// and the closest score among the questions that must not be taken.
typedef LiveScore = ({LiveTopic topic, double score, double other});

/// The live question meant by wording the patterns don't know.
class LiveTopicMatcher {
  LiveTopicMatcher._(this._embedder, this._topics, this._vectors, this._others);

  final TextEmbedder _embedder;
  final List<LiveTopic> _topics;
  final List<Float32List> _vectors;
  final List<Float32List> _others;

  /// Set from tool/bench/live_match_bench.dart.
  static const minScore = 0.52;
  static const margin = 0.12;

  static Future<LiveTopicMatcher> create(TextEmbedder embedder) async {
    final topics = <LiveTopic>[];
    final phrases = <String>[];
    for (final MapEntry(:key, :value) in kLivePhrases.entries) {
      for (final phrase in value) {
        topics.add(key);
        phrases.add(phrase);
      }
    }
    return LiveTopicMatcher._(embedder, topics, await embedder.embedBatch(phrases),
        await embedder.embedBatch(kNotLivePhrases));
  }

  /// Only a question about the pilot, their ship or "here" is ever compared:
  /// an order ("raise my shields") and a question about the game's data never,
  /// nor one about where to get or how to do something.
  static bool mayBeLive(String text) =>
      isQuestionShaped(text) &&
      !RegExp(r'\b(?:where (?:can|do|should)|how (?:do|can|should) (?:i|we)|should (?:i|we)|buy|sell)\b',
              caseSensitive: false)
          .hasMatch(text) &&
      RegExp(r"\b(?:i|i'm|im|me|my|we|our|us|here|outside|the ship)\b", caseSensitive: false)
          .hasMatch(text.replaceAll(_discourseMarker, ' '));

  /// "I mean", "I think": the speaker talking about the sentence, not the
  /// pilot it is about. Found live: "I mean, what does this planet have?" was
  /// taken for a question about the pilot, matched "which planet am I on" and
  /// was answered "Star Citizen isn't running."
  static final _discourseMarker =
      RegExp(r'\bi (?:mean|meant|think|guess|suppose|wonder|bet)\b', caseSensitive: false);

  Future<LiveScore> score(String text) async {
    final query = await _embedder.embed(text.toLowerCase());
    var best = -1.0, other = -1.0;
    var topic = _topics.first;
    for (var i = 0; i < _vectors.length; i++) {
      final cosine = _dot(query, _vectors[i]);
      if (cosine > best) {
        best = cosine;
        topic = _topics[i];
      }
    }
    for (final vector in _others) {
      final cosine = _dot(query, vector);
      if (cosine > other) other = cosine;
    }
    return (topic: topic, score: best, other: other);
  }

  Future<LiveTopic?> match(String text) async {
    if (!mayBeLive(text)) return null;
    final s = await score(text);
    return s.score >= minScore && s.score > s.other + margin ? s.topic : null;
  }

  static double _dot(Float32List a, Float32List b) {
    var sum = 0.0;
    for (var i = 0; i < a.length; i++) {
      sum += a[i] * b[i];
    }
    return sum;
  }
}
