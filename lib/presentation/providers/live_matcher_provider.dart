import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../game/data/intent/live_topic_matcher.dart';
import 'app_providers.dart';

/// Null without the embedding model: the patterns are then all there is.
final liveTopicMatcherProvider = FutureProvider<LiveTopicMatcher?>((ref) async {
  final embedder = await ref.watch(textEmbedderProvider.future);
  return embedder == null ? null : LiveTopicMatcher.create(embedder);
});
