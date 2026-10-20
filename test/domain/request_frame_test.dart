import 'package:ava/domain/request_frame.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  RequestFrame read(String t) => analyzeRequest(t);

  group('a polite ask for an action', () {
    for (final (say, core) in [
      ('can you turn on the lights?', 'turn on the lights'),
      ('can you turn on the lights, please?', 'turn on the lights'),
      ('could you please lower the gear', 'lower the gear'),
      ('ok so would you lower the gear for me', 'lower the gear'),
      ('I need you to open the doors', 'open the doors'),
      ("let's request landing", 'request landing'),
      ('please launch noise now', 'launch noise'),
      ('would you mind opening the doors', 'open the doors'),
      ('would you mind dropping chaff', 'drop chaff'),
    ]) {
      test('"$say" is an action: "$core"', () {
        final r = read(say);
        expect(r.kind, RequestKind.action);
        expect(r.core, core);
      });
    }

    test('a trailing "?" only makes a question of words with no wrapper', () {
      expect(read('can you turn on the lights?').kind, RequestKind.action);
      expect(read('panther repeater?').kind, RequestKind.info);
      expect(read('panther repeater?').cue, RequestCue.questionMark);
    });
  });

  group('asking to be told something', () {
    for (final (say, cue) in [
      ('can you tell me where I can find a multitool?', RequestCue.infoWrapper),
      ('do you know the Gladius DPS', RequestCue.infoWrapper),
      ('any idea where to sell iron', RequestCue.infoWrapper),
      ('where can I mine iron', RequestCue.question),
      ('is my landing gear down', RequestCue.question),
      ('do I have any iron', RequestCue.question),
      ('can I land here', RequestCue.question),
      ('can you show me some ships', RequestCue.showMe),
    ]) {
      test('"$say" is information ($cue)', () {
        final r = read(say);
        expect(r.kind, RequestKind.info);
        expect(r.cue, cue);
      });
    }

    test('the question after its wrapper is the core', () {
      expect(read('can you tell me where I can find a multitool?').core,
          'where i can find a multitool');
    });
  });

  test('"can I" makes a question even when its question word was misheard', () {
    expect(read('OR CAN I FIND ARROW').kind, RequestKind.info);
    expect(read('there can I find tungsten').kind, RequestKind.info);
    expect(read('can you turn on lights').kind, RequestKind.action);
  });

  test('"do" is a question only with a subject after it', () {
    expect(read('do a barrel roll').kind, RequestKind.action);
    expect(read('do you have shields').kind, RequestKind.info);
  });

  test('a bare word or short phrase is an action', () {
    for (final t in ['noise', 'countermeasures', 'release noise', 'landing gear']) {
      expect(read(t).kind, RequestKind.action, reason: t);
      expect(read(t).core, t);
    }
  });

  test('nothing said is empty', () {
    expect(read('  ').kind, RequestKind.empty);
    expect(read('please').kind, RequestKind.empty);
  });

  test('an "and" frame comes off before the clauses are split', () {
    expect(withoutAndFrame('go ahead and request landing, then lights'),
        'request landing, then lights');
    expect(withoutAndFrame('Please, try and lower the gear'), 'lower the gear');
    expect(withoutAndFrame('lights and gear'), 'lights and gear');
  });
}
