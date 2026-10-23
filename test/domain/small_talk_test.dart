import 'package:ava/domain/small_talk.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the whole utterance has to be small talk', () {
    expect(smallTalkOf('thanks'), SmallTalk.thanks);
    expect(smallTalkOf('Thank you!'), SmallTalk.thanks);
    expect(smallTalkOf('oh, thanks'), SmallTalk.thanks);
    expect(smallTalkOf('hello'), SmallTalk.greeting);
    expect(smallTalkOf('how are you?'), SmallTalk.howAreYou);
    expect(smallTalkOf('ok great'), SmallTalk.acknowledgement);
    expect(smallTalkOf("that's all"), SmallTalk.goodbye);
    expect(smallTalkOf('thanks, that’s all'), SmallTalk.goodbye);

    expect(smallTalkOf('thanks, where can I mine iron?'), isNull);
    expect(smallTalkOf('great, lower the gear'), isNull);
    expect(smallTalkOf('ok'), isNull, reason: 'a bare "ok" answers a pending ask');
    expect(smallTalkOf(''), isNull);
  });

  test('only goodbye ends the conversation', () {
    for (final k in SmallTalk.values) {
      expect(k.endsConversation, k == SmallTalk.goodbye, reason: k.name);
    }
  });

  test('replies vary with the seed and never run out', () {
    final said = {for (var i = 0; i < 6; i++) smallTalkReply(SmallTalk.thanks, i)};
    expect(said.length, greaterThan(1));
    expect(smallTalkReply(SmallTalk.goodbye, -7), isNotEmpty);
  });
}
