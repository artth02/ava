import 'package:ava/data/intent/fast_path_intent_parser.dart';
import 'package:ava/domain/entities/voice_intent.dart';
import 'package:ava/domain/repositories/intent_parser.dart';
import 'package:flutter_test/flutter_test.dart';

class _Stub implements IntentParser {
  _Stub(this.result);
  final VoiceIntent result;
  int calls = 0;
  @override
  Future<VoiceIntent> parse(String t) async {
    calls++;
    return result.copyWith(sourceText: t);
  }
}

VoiceIntent _hit(double c) =>
    VoiceIntent(action: 'toggle_lights', confidence: c);

void main() {
  test('confident keyword hit skips the LLM entirely', () async {
    final fast = _Stub(_hit(0.9));
    final slow = _Stub(_hit(0.99));
    final p = FastPathIntentParser(fast: fast, slow: slow, keywordCutoff: 0.8);

    final r = await p.parse('lights');
    expect(r.action, 'toggle_lights');
    expect(slow.calls, 0);
  });

  test('weak keyword hit escalates to the LLM', () async {
    final fast = _Stub(_hit(0.55));
    final slow = _Stub(_hit(0.95));
    final p = FastPathIntentParser(fast: fast, slow: slow, keywordCutoff: 0.8);

    await p.parse('do the light thing');
    expect(slow.calls, 1);
  });

  test('weak hit on a disabled action does not pay for the LLM', () async {
    final fast = _Stub(_hit(0.55)); // below cutoff → would normally escalate
    final slow = _Stub(_hit(0.95));
    final p = FastPathIntentParser(fast: fast, slow: slow, keywordCutoff: 0.8)
      ..allowedActions = {'flight_ready'}; // 'toggle_lights' not enabled

    final r = await p.parse('do the light thing');
    expect(r.action, 'toggle_lights');
    expect(slow.calls, 0);
  });

  test('weak hit on an enabled action still escalates', () async {
    final fast = _Stub(_hit(0.55));
    final slow = _Stub(_hit(0.95));
    final p = FastPathIntentParser(fast: fast, slow: slow, keywordCutoff: 0.8)
      ..allowedActions = {'toggle_lights'};

    await p.parse('do the light thing');
    expect(slow.calls, 1);
  });

  test('LLM miss falls back to the weak keyword result', () async {
    final fast = _Stub(_hit(0.6));
    final slow = _Stub(VoiceIntent.none);
    final p = FastPathIntentParser(fast: fast, slow: slow, keywordCutoff: 0.8);

    final r = await p.parse('lights maybe');
    expect(r.action, 'toggle_lights');
  });

  test('LLM throwing does not propagate', () async {
    final fast = _Stub(VoiceIntent.none);
    final throwing = _Throwing();
    final p = FastPathIntentParser(fast: fast, slow: throwing);

    final r = await p.parse('nonsense');
    expect(r.isActionable, isFalse);
  });
}

class _Throwing implements IntentParser {
  @override
  Future<VoiceIntent> parse(String t) async =>
      throw StateError('boom');
}
