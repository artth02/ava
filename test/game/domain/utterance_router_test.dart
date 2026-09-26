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
}
