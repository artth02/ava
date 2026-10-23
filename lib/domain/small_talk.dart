/// The few things said to an assistant that are neither a command nor a
/// question about anything: thanks, a greeting, "that's all". Answered with a
/// short fixed line so the conversation doesn't hit "I don't have anything
/// on that" or a failed command. English only, no game concepts. Narrow on
/// purpose: the whole utterance has to be one of these, so "thanks, where
/// can I mine iron?" is still a question.
library;

import '../core/text/normalize.dart';

enum SmallTalk {
  thanks,
  greeting,
  howAreYou,

  /// "Nice", "got it", "cool".
  acknowledgement,

  /// "That's all", "bye": closes the conversation.
  goodbye;

  /// The pilot is done: speech without the call word stops being taken as
  /// part of the conversation.
  bool get endsConversation => this == goodbye;
}

const Map<SmallTalk, List<String>> _phrases = {
  SmallTalk.thanks: [
    'thanks', 'thank you', 'thanks a lot', 'thank you very much', 'thanks a bunch', 'cheers', 'ty',
    'appreciate it', 'much appreciated', 'thanks ava', 'thank you ava',
  ],
  SmallTalk.greeting: [
    'hi', 'hello', 'hey there', 'hi there', 'hello there', 'good morning', 'good evening',
    'good afternoon', 'greetings', 'yo',
  ],
  SmallTalk.howAreYou: [
    'how are you', 'how are you doing', 'how s it going', 'how is it going', 'how are things',
    'you there', 'are you there', 'are you listening', 'can you hear me',
  ],
  SmallTalk.acknowledgement: [
    'nice', 'cool', 'great', 'awesome', 'perfect', 'good', 'got it', 'gotcha', 'understood',
    'makes sense', 'good to know', 'interesting', 'roger', 'roger that', 'copy', 'copy that',
  ],
  SmallTalk.goodbye: [
    'that s all', 'thats all', 'that s it', 'thats it', 'that will be all', 'that ll be all',
    'that s all for now', 'nothing else', 'bye', 'goodbye', 'see you', 'later', 'over and out',
    'thanks that s all', 'thanks that s it', 'thank you that s all', 'that s all thanks',
    'i m done', 'we re done', 'done',
  ],
};

const _replies = {
  SmallTalk.thanks: ["You're welcome.", 'Anytime.', 'Happy to help.'],
  SmallTalk.greeting: ['Hi. What do you need?', "Hello. I'm listening.", 'Hey. Go ahead.'],
  SmallTalk.howAreYou: ['All systems nominal. What do you need?', "I'm here. Go ahead."],
  SmallTalk.acknowledgement: ['Glad that helps.', 'Anything else?', 'Sure.'],
  SmallTalk.goodbye: ["Okay. I'm here if you need me.", 'Standing by.', 'Copy. Standing by.'],
};

/// Openers that don't change the meaning ("oh, thanks", "ok great").
const _lead = {'oh', 'ok', 'okay', 'well', 'so', 'alright', 'all', 'right'};

/// What [text] is, when all of it is small talk; null otherwise.
SmallTalk? smallTalkOf(String text) {
  var t = normalizeName(text);
  for (var words = t.split(' '); words.length > 1 && _lead.contains(words.first); words = words.skip(1).toList()) {
    t = words.skip(1).join(' ');
  }
  if (t.isEmpty) return null;
  for (final e in _phrases.entries) {
    if (e.value.contains(t)) return e.key;
  }
  return null;
}

/// The line to answer [kind] with; [seed] picks among a few so it doesn't
/// repeat word for word.
String smallTalkReply(SmallTalk kind, int seed) {
  final options = _replies[kind]!;
  return options[seed.abs() % options.length];
}
