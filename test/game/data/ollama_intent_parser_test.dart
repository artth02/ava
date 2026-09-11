import 'package:ava/game/data/intent/ollama_intent_parser.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('a call that outruns the timeout falls back to VoiceIntent.none', () async {
    final client = MockClient((_) async {
      await Future<void>.delayed(const Duration(seconds: 2));
      return http.Response('{"message":{"content":"{}"}}', 200);
    });
    final p = OllamaIntentParser(
      systemPrompt: 'x',
      timeout: const Duration(milliseconds: 40),
      client: client,
    );

    final r = await p.parse('lower the landing gear');
    expect(r.isActionable, isFalse);
  });

  test('a prompt JSON reply within the timeout is decoded', () async {
    final client = MockClient((_) async => http.Response(
          '{"message":{"content":'
          '"{\\"action\\":\\"toggle_landing_gear\\",\\"confidence\\":0.9}"}}',
          200,
        ));
    final p = OllamaIntentParser(systemPrompt: 'x', client: client);

    final r = await p.parse('gear');
    expect(r.action, 'toggle_landing_gear');
    expect(r.confidence, closeTo(0.9, 0.001));
  });
}
