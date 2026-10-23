import 'package:ava/game/domain/lore/utterance_router.dart';
import 'package:ava/game/domain/usecases/execute_voice_command.dart';
import 'package:ava/game/domain/utterance_outcome.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('routeUtterance', () {
    test('a pending session always wins', () {
      final r = routeUtterance(
        sessionPending: true,
        loreEnabled: false,
        questionShaped: false,
        commandsEnabled: false,
      );
      expect(r, isA<SessionRoute>());
    });

    test('the pilot saying where they are goes to lore ahead of commands', () {
      final r = routeUtterance(
        sessionPending: false,
        loreEnabled: true,
        questionShaped: false,
        commandsEnabled: true,
        isLocationStatement: true,
      );
      expect(r, isA<LoreRoute>());
      // Lore off: nothing to remember it with — commands as usual.
      expect(
          routeUtterance(
            sessionPending: false,
            loreEnabled: false,
            questionShaped: false,
            commandsEnabled: true,
            isLocationStatement: true,
          ),
          isA<CommandRoute>());
    });

    test('lore on plus a question goes to lore, regardless of commands', () {
      for (final commandsEnabled in [true, false]) {
        final r = routeUtterance(
          sessionPending: false,
          loreEnabled: true,
          questionShaped: true,
          commandsEnabled: commandsEnabled,
        );
        expect(r, isA<LoreRoute>());
      }
    });

    test('a help question wins over lore, commands and everything else, '
        'even with zero entity hit and lore/commands both off', () {
      for (final loreEnabled in [true, false]) {
        for (final commandsEnabled in [true, false]) {
          final r = routeUtterance(
            sessionPending: false,
            loreEnabled: loreEnabled,
            questionShaped: true,
            commandsEnabled: commandsEnabled,
            hasEntityHit: false,
            isHelpQuestion: true,
          );
          expect(r, isA<HelpRoute>());
        }
      }
    });

    test('a pending session still wins over a help question', () {
      final r = routeUtterance(
        sessionPending: true,
        loreEnabled: true,
        questionShaped: true,
        commandsEnabled: false,
        isHelpQuestion: true,
      );
      expect(r, isA<SessionRoute>());
    });

    test('small talk gets its line back, never a command attempt', () {
      for (final lore in [false, true]) {
        final r = routeUtterance(
          sessionPending: false,
          loreEnabled: lore,
          questionShaped: false,
          commandsEnabled: true,
          isSmallTalk: true,
        );
        expect(r, isA<SmallTalkRoute>());
      }
    });

    test('a non-question with commands enabled goes to command', () {
      final r = routeUtterance(
        sessionPending: false,
        loreEnabled: false,
        questionShaped: false,
        commandsEnabled: true,
      );
      expect(r, isA<CommandRoute>());
    });

    test('lore off, question-shaped, commands enabled still goes to command', () {
      final r = routeUtterance(
        sessionPending: false,
        loreEnabled: false,
        questionShaped: true,
        commandsEnabled: true,
      );
      expect(r, isA<CommandRoute>());
    });

    test('lore on, no question, no commands: entity hit means lore', () {
      final r = routeUtterance(
        sessionPending: false,
        loreEnabled: true,
        questionShaped: false,
        commandsEnabled: false,
        hasEntityHit: true,
      );
      expect(r, isA<LoreRoute>());
    });

    test('lore on, no question, no commands, no entity hit: ignored', () {
      final r = routeUtterance(
        sessionPending: false,
        loreEnabled: true,
        questionShaped: false,
        commandsEnabled: false,
        hasEntityHit: false,
      );
      expect(r, isA<IgnoredRoute>());
      expect((r as IgnoredRoute).reason, IgnoreReason.noCommandsEnabled);
    });

    test('lore off, no commands: always ignored', () {
      for (final questionShaped in [true, false]) {
        final r = routeUtterance(
          sessionPending: false,
          loreEnabled: false,
          questionShaped: questionShaped,
          commandsEnabled: false,
        );
        expect(r, isA<IgnoredRoute>());
      }
    });
  });

  group('shouldFallbackToLore', () {
    test('parseFailed with lore on and an entity hit falls back', () {
      expect(
        shouldFallbackToLore(
          outcome: CommandOutcome.parseFailed,
          loreEnabled: true,
          hasEntityHit: true,
        ),
        isTrue,
      );
    });

    test('lowConfidence with lore on and an entity hit falls back', () {
      expect(
        shouldFallbackToLore(
          outcome: CommandOutcome.lowConfidence,
          loreEnabled: true,
          hasEntityHit: true,
        ),
        isTrue,
      );
    });

    test('no entity hit does not fall back', () {
      expect(
        shouldFallbackToLore(
          outcome: CommandOutcome.parseFailed,
          loreEnabled: true,
          hasEntityHit: false,
        ),
        isFalse,
      );
    });

    test('lore off does not fall back', () {
      expect(
        shouldFallbackToLore(
          outcome: CommandOutcome.parseFailed,
          loreEnabled: false,
          hasEntityHit: true,
        ),
        isFalse,
      );
    });

    test('a real execution outcome never falls back', () {
      expect(
        shouldFallbackToLore(
          outcome: CommandOutcome.executed,
          loreEnabled: true,
          hasEntityHit: true,
        ),
        isFalse,
      );
    });
  });

  group('routeUnaddressed (no call word)', () {
    Route? route({
      bool questionShaped = false,
      bool namesGameData = false,
      bool inConversation = false,
      bool sessionTakes = false,
      bool locationStatement = false,
      bool followsUp = false,
    }) =>
        routeUnaddressed(
          questionShaped: questionShaped,
          namesGameData: namesGameData,
          inConversation: inConversation,
          sessionTakes: sessionTakes,
          locationStatement: locationStatement,
          followsUp: followsUp,
        );

    test('a question naming game data is answered', () {
      expect(route(questionShaped: true, namesGameData: true), isA<LoreRoute>());
    });

    test('chatter is ignored: no question, or a question about nothing in the game', () {
      expect(route(), isNull);
      expect(route(namesGameData: true), isNull); // "I love the Gladius"
      expect(route(questionShaped: true), isNull); // "what are you doing tonight?"
      expect(route(questionShaped: true, followsUp: true), isNull); // no conversation
      expect(route(locationStatement: true), isNull);
      expect(route(sessionTakes: true), isNull);
    });

    test('in a conversation: the answer to a pending ask, where the pilot is, a follow-up', () {
      expect(route(inConversation: true, sessionTakes: true), isA<SessionRoute>());
      expect(route(inConversation: true, locationStatement: true), isA<LoreRoute>());
      expect(route(inConversation: true, questionShaped: true, followsUp: true),
          isA<LoreRoute>());
      expect(route(inConversation: true, followsUp: true), isNull); // not a question
      expect(route(inConversation: true), isNull);
    });

    test('in a conversation: words pointing back, small talk, then any question, quietly', () {
      expect(routeUnaddressed(questionShaped: false, namesGameData: true, inConversation: true,
          sessionTakes: false, locationStatement: false, followsUp: false, pointsBack: true),
          isA<LoreRoute>().having((r) => r.quiet, 'quiet', isFalse)); // "and the Arrow"
      expect(routeUnaddressed(questionShaped: false, namesGameData: false, inConversation: true,
          sessionTakes: false, locationStatement: false, followsUp: false, smallTalk: true),
          isA<SmallTalkRoute>()); // "thanks"
      expect(route(inConversation: true, questionShaped: true),
          isA<LoreRoute>().having((r) => r.quiet, 'quiet', isTrue)); // "and why is that?"
    });

    test('outside a conversation, pointing back and small talk are chatter', () {
      expect(routeUnaddressed(questionShaped: false, namesGameData: true, inConversation: false,
          sessionTakes: false, locationStatement: false, followsUp: false, pointsBack: true, smallTalk: true),
          isNull);
    });

    test('never a command or help, whatever it says', () {
      for (final q in [false, true]) {
        for (final g in [false, true]) {
          for (final c in [false, true]) {
            final r = route(questionShaped: q, namesGameData: g, inConversation: c,
                sessionTakes: c, locationStatement: c, followsUp: c);
            expect(r, anyOf(isNull, isA<LoreRoute>(), isA<SessionRoute>()));
          }
        }
      }
    });
  });

  group('interruptsReply: what stops A.V.A mid-reply', () {
    bool cuts(String text, {bool addressed = false, bool answered = false}) =>
        interruptsReply(text, addressed: addressed, answeredUnaddressed: answered);

    test('a request to stop, said on its own', () {
      for (final t in ['stop', 'Stop!', 'ok stop', 'AVA, stop', 'quiet', 'enough', 'hold on',
          'shut up', 'never mind', 'cancel', "that's all", 'be quiet']) {
        expect(cuts(t), isTrue, reason: t);
      }
    });

    test('anything with the call word, or a question A.V.A would answer', () {
      expect(cuts('lower the gear', addressed: true), isTrue);
      expect(cuts('where can I mine iron', answered: true), isTrue);
    });

    test('chatter, a squadmate, noise made words: the reply carries on', () {
      for (final t in ['nice weather today', 'thanks', 'yeah', 'hold my beer, watch this',
          "don't stop me now", 'can you hear me']) {
        expect(cuts(t), isFalse, reason: t);
      }
    });
  });
}
