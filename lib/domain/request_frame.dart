/// Reads what an utterance asks for: something done (an action) or something
/// known (information), and the words left once the polite wrapper is off.
///
/// "Can you turn on the lights, please?" is an action, "turn on the lights";
/// "can you tell me where I can find a multitool?" is information. The
/// sentence's form (a "?", "can you …") doesn't decide it: what follows the
/// wrapper does. English only, no game concepts: list requests ("list the
/// blueprints") need the game's nouns and are added by the caller
/// (`isQuestionShaped`, `lib/game/domain/lore/question_parser.dart`).
library;

import '../core/text/normalize.dart';

enum RequestKind { action, info, empty }

/// Why [RequestKind.info] was read; [none] for an action.
enum RequestCue {
  none,

  /// Opens on a question word: "what", "where", "is", "does", "can I", …
  question,

  /// Asks to be told something: "tell me", "do you know", "explain", …
  infoWrapper,

  /// "Show me …": information, unless what follows is a command's own words
  /// (the caller decides that, it knows the commands).
  showMe,

  /// No wrapper and no question word, but it ends with "?" ("panther
  /// repeater?").
  questionMark,
}

class RequestFrame {
  const RequestFrame(this.kind, this.core, this.cue);

  final RequestKind kind;

  /// The normalized words once fillers, the polite wrapper and the closing
  /// courtesy ("please", "for me") are gone: what a command parser should
  /// read. For information, the question after its wrapper.
  final String core;

  final RequestCue cue;

  bool get isInfo => kind == RequestKind.info;

  @override
  String toString() => 'RequestFrame($kind, "$core", $cue)';
}

/// Words that open an utterance without meaning anything.
const _fillers = {'hey', 'ok', 'okay', 'so', 'well', 'um', 'uh', 'please', 'kindly', 'now', 'just'};

/// A polite frame around an action: "can you …", "I need you to …".
const _actionFrames = [
  'would you mind', 'would you please', 'could you please', 'can you please',
  'can you', 'could you', 'would you', 'will you', 'can we', 'could we',
  'i need you to', 'i want you to', 'i d like you to', 'id like you to', 'i would like you to',
  'go ahead and', 'let s', 'lets', 'let us', 'you can', 'you could', 'try to', 'try and',
];

/// Asking to be told something. The question after it is the core.
const _infoWrappers = [
  'tell me', 'do you know', 'did you know', 'let me know', 'explain', 'describe',
  'i want to know', 'i d like to know', 'id like to know', 'i would like to know',
  'i wonder', 'any idea', 'you know', 'find out', 'remind me', 'info on',
  'information on', 'give me info on', 'what about',
];

/// Question words and openings. "do" only with a subject after it ("do I
/// have…", not "do a barrel roll"), handled in [_opensQuestion].
const _questionOpeners = [
  "what s", 'whats', 'what', 'which', 'where', 'when', 'why', 'how', 'who', 'whose',
  'is', 'are', 'was', 'were', 'am', 'does', 'did', 'has', 'have',
  'can i', 'could i', 'should i', 'would i', 'may i', 'shall i', 'will i',
];

final _askingWhatICan = RegExp(r'\b(?:can|could|should|do) (?:i|we)\b');

const _doSubjects ={'i', 'you', 'we', 'they', 'my', 'our', 'it', 'the', 'any'};

/// Courtesy at the end: "…, please", "… for me", "… now", "… thanks".
const _closings = [
  'right now', 'for me please', 'for me', 'please', 'now', 'thanks', 'thank you', 'quickly', 'asap',
];

bool _startsWith(String text, String phrase) => text == phrase || text.startsWith('$phrase ');

String _after(String text, String phrase) =>
    text == phrase ? '' : text.substring(phrase.length + 1);

bool _opensQuestion(String text) {
  for (final o in _questionOpeners) {
    if (_startsWith(text, o)) return true;
  }
  final words = text.split(' ');
  return words.length > 1 && words.first == 'do' && _doSubjects.contains(words[1]);
}

String _withoutClosings(String text) {
  var t = text;
  var changed = true;
  while (changed && t.isNotEmpty) {
    changed = false;
    for (final c in _closings) {
      if (t == c) return '';
      if (t.endsWith(' $c')) {
        t = t.substring(0, t.length - c.length - 1);
        changed = true;
        break;
      }
    }
  }
  return t;
}

final _andFrame = RegExp(r'^\s*(?:(?:please|kindly|ok|okay|so)[\s,]+)*(?:go ahead|try)\s+and\b\s*',
    caseSensitive: false);

/// [text] without an opening frame that holds "and" ("go ahead and …", "try
/// and …"), kept as typed otherwise. Clause splitting cuts on "and", so
/// this comes off before the split, not per clause.
String withoutAndFrame(String text) => text.replaceFirst(_andFrame, '');

/// "opening the doors" → "open the doors", "dropping chaff" → "drop chaff".
/// A rough cut ("closing" → "clos"): the intent parser's near-spelling match
/// takes it from there.
String _baseVerb(String text) {
  final words = text.split(' ');
  final w = words.first;
  if (w.length < 6 || !w.endsWith('ing')) return text;
  var base = w.substring(0, w.length - 3);
  final n = base.length;
  if (n > 2 && base[n - 1] == base[n - 2] && !'aeiouls'.contains(base[n - 1])) {
    base = base.substring(0, n - 1);
  }
  return [base, ...words.skip(1)].join(' ');
}

/// Reads [text]: see [RequestFrame].
RequestFrame analyzeRequest(String text) {
  final trimmed = text.trim();
  var t = normalizeName(trimmed);
  if (t.isEmpty) return const RequestFrame(RequestKind.empty, '', RequestCue.none);

  // Peel fillers and polite frames, as many as there are ("ok so could you
  // please …").
  var framed = false;
  var changed = true;
  while (changed && t.isNotEmpty) {
    changed = false;
    final words = t.split(' ');
    if (_fillers.contains(words.first) && words.length > 1) {
      t = words.skip(1).join(' ');
      changed = true;
      continue;
    }
    for (final f in _actionFrames) {
      if (_startsWith(t, f) && t != f) {
        t = _after(t, f);
        // "Would you mind opening the doors": the verb comes as "-ing".
        if (f == 'would you mind') t = _baseVerb(t);
        framed = true;
        changed = true;
        break;
      }
    }
  }
  t = _withoutClosings(t);

  for (final w in _infoWrappers) {
    if (_startsWith(t, w)) {
      return RequestFrame(RequestKind.info, _withoutClosings(_after(t, w)), RequestCue.infoWrapper);
    }
  }
  if (_startsWith(t, 'show me')) {
    return RequestFrame(RequestKind.info, _after(t, 'show me'), RequestCue.showMe);
  }
  if (_opensQuestion(t)) return RequestFrame(RequestKind.info, t, RequestCue.question);
  // The question word can be misheard ("where can I find Arrow" heard as
  // "or can I find Arrow", "there can I …"), but "can I" stays: a command
  // never asks what the pilot can do.
  if (_askingWhatICan.hasMatch(t)) return RequestFrame(RequestKind.info, t, RequestCue.question);
  // A "?" only makes a question of words with no wrapper around them: "can
  // you turn on the lights?" is still an action.
  if (!framed && trimmed.endsWith('?')) {
    return RequestFrame(RequestKind.info, t, RequestCue.questionMark);
  }
  return RequestFrame(t.isEmpty ? RequestKind.empty : RequestKind.action, t, RequestCue.none);
}
