import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ProviderContainer c;
  late ChatLog chat;

  setUp(() {
    c = ProviderContainer();
    chat = c.read(chatLogProvider.notifier);
  });
  tearDown(() => c.dispose());

  final t0 = DateTime(2026, 9, 26, 12);

  test('keeps messages in order', () {
    chat.add(PilotMessage('hello', via: ChatInput.typed, at: t0));
    chat.add(NeedsCallWordNote(at: t0));
    expect(c.read(chatLogProvider).map((m) => m.runtimeType),
        [PilotMessage, NeedsCallWordNote]);
  });

  test('keeps only the newest kChatMaxMessages', () {
    for (var i = 0; i < kChatMaxMessages + 5; i++) {
      chat.add(PilotMessage('m$i',
          via: ChatInput.typed, at: t0.add(Duration(seconds: i * 2))));
    }
    final messages = c.read(chatLogProvider);
    expect(messages, hasLength(kChatMaxMessages));
    expect((messages.first as PilotMessage).text, 'm5');
    expect((messages.last as PilotMessage).text, 'm${kChatMaxMessages + 4}');
  });

  test('the same words again, just now, are one utterance heard twice', () {
    chat.add(PilotMessage('ship, gear down', via: ChatInput.voice, at: t0));
    chat.add(PilotMessage('ship, gear down',
        via: ChatInput.voice, at: t0.add(const Duration(milliseconds: 400))));
    expect(c.read(chatLogProvider), hasLength(1));
  });

  test('a repeat after the window, or other words, is a new message', () {
    chat.add(PilotMessage('ship, gear down', via: ChatInput.voice, at: t0));
    chat.add(PilotMessage('ship, gear down',
        via: ChatInput.voice, at: t0.add(kUtteranceRepeatWindow)));
    chat.add(PilotMessage('ship, gear up',
        via: ChatInput.voice, at: t0.add(kUtteranceRepeatWindow)));
    expect(c.read(chatLogProvider), hasLength(3));
  });
}
