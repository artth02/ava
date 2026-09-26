import 'package:ava/game/domain/assistant_help.dart';
import 'package:ava/game/domain/intent_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isHelpQuestion', () {
    for (final text in [
      'what can you help me with?',
      'What can you help with',
      'what can you do?',
      'what do you do',
      'how can you help?',
      'help',
      '  help  ',
      'what commands do you know?',
      'what commands are there',
      'what can i ask?',
      'what can i say',
    ]) {
      test('matches "$text"', () => expect(isHelpQuestion(text), isTrue));
    }

    for (final text in [
      'toggle the landing gear',
      "what's the titanium radar code",
      'where do i buy quantum fuel',
      'help me toggle the landing gear', // a real command, not a capability ask
    ]) {
      test('does not match "$text"', () => expect(isHelpQuestion(text), isFalse));
    }
  });

  group('buildHelpAnswer', () {
    test('says nothing is enabled yet when the list is empty', () {
      final answer = buildHelpAnswer(enabledCommands: const [], loreAvailable: false);
      expect(answer, contains('No commands are turned on yet'));
      expect(answer, isNot(contains('lore')));
    });

    test('lists enabled command labels, natural-joined', () {
      final commands = kIntentCatalog.take(3).toList();
      final answer = buildHelpAnswer(enabledCommands: commands, loreAvailable: false);
      for (final c in commands) {
        expect(answer, contains(c.label));
      }
      expect(answer, contains(' and '));
    });

    test('mentions lore only when it is available', () {
      final commands = kIntentCatalog.take(2).toList();
      final withLore =
          buildHelpAnswer(enabledCommands: commands, loreAvailable: true);
      final withoutLore =
          buildHelpAnswer(enabledCommands: commands, loreAvailable: false);
      expect(withLore, contains('ships, gear and prices'));
      expect(withoutLore, isNot(contains('ships, gear and prices')));
    });

    test('caps the listed commands and says how many more, rather than '
        'dumping the whole catalogue into one sentence', () {
      final commands = kIntentCatalog.take(20).toList();
      final answer = buildHelpAnswer(enabledCommands: commands, loreAvailable: false);
      expect(answer, contains('more'));
    });
  });
}
