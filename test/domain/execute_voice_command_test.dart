import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/platform/focus_guard_fake.dart';
import 'package:ava/core/platform/input_injector_fake.dart';
import 'package:ava/core/queue/serial_action_queue.dart';
import 'package:ava/data/intent/fake_intent_parser.dart';
import 'package:ava/data/keybind/default_keymap_repository.dart';
import 'package:ava/domain/entities/keybind.dart';
import 'package:ava/domain/entities/voice_intent.dart';
import 'package:ava/domain/repositories/intent_parser.dart';
import 'package:ava/domain/repositories/keybind_repository.dart';
import 'package:ava/domain/usecases/execute_voice_command.dart';
import 'package:flutter_test/flutter_test.dart';

class _FixedParser implements IntentParser {
  _FixedParser(this.intent);
  final VoiceIntent intent;
  @override
  Future<VoiceIntent> parse(String t,
          {IntentLanguage language = IntentLanguage.unknown}) async =>
      intent.copyWith(sourceText: t);
}

class _EmptyKeybinds implements KeybindRepository {
  @override
  List<Keybind> all() => const [];
  @override
  Keybind? byAction(String scBinding) => null;
  @override
  Future<void> load() async {}
  @override
  List<Keybind> search(String query) => const [];
}

Future<KeybindRepository> _defaultKeybinds() async {
  final repo = DefaultKeymapRepository(
    assetKey: 'assets/defaults/star_citizen_keybinds.json',
    fromAsset: false,
  );
  await repo.load();
  return repo;
}

ExecuteVoiceCommand _build({
  required IntentParser parser,
  required KeybindRepository keybinds,
  FakeFocusGuard? guard,
  FakeInputInjector? injector,
}) {
  return ExecuteVoiceCommand(
    parser: parser,
    keybinds: keybinds,
    focusGuard: guard ?? FakeFocusGuard(),
    queue: SerialActionQueue(minGap: Duration.zero, maxGap: Duration.zero),
    injector: injector ?? FakeInputInjector(),
    executableName: 'StarCitizen.exe',
    confidenceThreshold: 0.55,
    log: ConsoleLog(),
  );
}

void main() {
  test('happy path: transcript -> single keystroke', () async {
    final injector = FakeInputInjector();
    final usecase = _build(
      parser: const FakeIntentParser(),
      keybinds: await _defaultKeybinds(),
      injector: injector,
    );

    final r = await usecase.call('raise the landing gear');
    expect(r.outcome, CommandOutcome.executed);
    expect(r.intent!.action, 'toggle_landing_gear');
    expect(injector.events, ['+31', '-31']); // N
    expect(r.spokenReply, 'Gear cycled.');
  });

  test('spoken reply is in the requested language', () async {
    final usecase = _build(
      parser: _FixedParser(
        const VoiceIntent(action: 'request_atc', confidence: 0.9),
      ),
      keybinds: await _defaultKeybinds(),
    );
    final r = await usecase.call('pedir pouso', language: IntentLanguage.pt);
    expect(r.spokenReply, 'Permissão solicitada.');
  });

  test('modifier chord: Left Alt + N for ATC', () async {
    final injector = FakeInputInjector();
    final usecase = _build(
      parser: _FixedParser(
        const VoiceIntent(action: 'request_atc', confidence: 0.9),
      ),
      keybinds: await _defaultKeybinds(),
      injector: injector,
    );

    final r = await usecase.call('request permission to land');
    expect(r.outcome, CommandOutcome.executed);
    expect(injector.events, ['+38', '+31', '-31', '-38']); // lalt, n
  });

  test('hold binding uses the extended latch', () async {
    final injector = FakeInputInjector();
    final keybinds = await _defaultKeybinds();
    final usecase = _build(
      parser: _FixedParser(
        const VoiceIntent(action: 'self_destruct', confidence: 0.99),
      ),
      keybinds: keybinds,
      injector: injector,
    );

    expect(keybinds.byAction('v_self_destruct')!.holdMs, 1200);
    final r = await usecase.call('self destruct now');
    expect(r.outcome, CommandOutcome.executed);
    expect(injector.events, ['+0e', '-0e']); // backspace
  });

  test('low confidence is rejected before injection', () async {
    final injector = FakeInputInjector();
    final usecase = _build(
      parser: _FixedParser(
        const VoiceIntent(action: 'toggle_lights', confidence: 0.2),
      ),
      keybinds: await _defaultKeybinds(),
      injector: injector,
    );

    final r = await usecase.call('lights');
    expect(r.outcome, CommandOutcome.lowConfidence);
    expect(injector.events, isEmpty);
  });

  test('blocked when game window is not focused', () async {
    final injector = FakeInputInjector();
    final usecase = _build(
      parser: const FakeIntentParser(),
      keybinds: await _defaultKeybinds(),
      guard: FakeFocusGuard(allow: false),
      injector: injector,
    );

    final r = await usecase.call('landing gear');
    expect(r.outcome, CommandOutcome.gameNotFocused);
    expect(injector.events, isEmpty);
  });

  test('a disabled command is rejected before injection', () async {
    final injector = FakeInputInjector();
    final usecase = _build(
      parser: _FixedParser(
        const VoiceIntent(action: 'toggle_lights', confidence: 0.9),
      ),
      keybinds: await _defaultKeybinds(),
      injector: injector,
    );
    final disabled = ExecuteVoiceCommand(
      parser: _FixedParser(
        const VoiceIntent(action: 'toggle_lights', confidence: 0.9),
      ),
      keybinds: await _defaultKeybinds(),
      focusGuard: FakeFocusGuard(),
      queue: SerialActionQueue(minGap: Duration.zero, maxGap: Duration.zero),
      injector: injector,
      executableName: 'StarCitizen.exe',
      confidenceThreshold: 0.55,
      allowedActions: const {'toggle_landing_gear'}, // not toggle_lights
    );

    final r = await disabled.call('lights');
    expect(r.outcome, CommandOutcome.commandDisabled);
    expect(injector.events, isEmpty);

    // sanity: the same command runs when in the allowed set
    final ok = await usecase.call('lights');
    expect(ok.outcome, CommandOutcome.executed);
  });

  test('unbound action reports unboundAction', () async {
    final usecase = _build(
      parser: _FixedParser(
        const VoiceIntent(action: 'toggle_lights', confidence: 0.9),
      ),
      keybinds: _EmptyKeybinds(),
    );

    final r = await usecase.call('lights');
    expect(r.outcome, CommandOutcome.unboundAction);
  });

  test('unrecognised transcript reports parseFailed', () async {
    final usecase = _build(
      parser: const FakeIntentParser(),
      keybinds: await _defaultKeybinds(),
    );

    final r = await usecase.call('tell me a joke');
    expect(r.outcome, CommandOutcome.parseFailed);
  });
}
