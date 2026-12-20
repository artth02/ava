import 'package:ava/game/data/intent/live_topic_matcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only a question about the pilot, the ship or here is compared', () {
    for (final said in ['am I in good health?', 'is it freezing here?', 'what am I dressed in?']) {
      expect(LiveTopicMatcher.mayBeLive(said), isTrue, reason: said);
    }
    for (final said in [
      'raise my shields',
      'open my doors',
      'how do I open my doors?',
      'where can I repair my hull?',
      'what armor should I get?',
      'what is the weather like on Hurston?',
    ]) {
      expect(LiveTopicMatcher.mayBeLive(said), isFalse, reason: said);
    }
  });
}
