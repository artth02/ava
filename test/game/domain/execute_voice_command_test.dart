import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/platform/focus_guard_fake.dart';
import 'package:ava/core/platform/input_injector_fake.dart';
import 'package:ava/core/queue/serial_action_queue.dart';
import 'package:ava/core/scancode/scancode_map.dart';
import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/game/data/keybind/default_keymap_repository.dart';
import 'package:ava/game/domain/command_reply.dart';
import 'package:ava/game/domain/entities/keybind.dart';
import 'package:ava/game/domain/intent_catalog.dart';
import 'package:ava/domain/entities/voice_intent.dart';
import 'package:ava/domain/repositories/intent_parser.dart';
import 'package:ava/game/domain/repositories/keybind_repository.dart';
import 'package:ava/game/domain/usecases/execute_voice_command.dart';
import 'package:flutter_test/flutter_test.dart';

class _FixedParser implements IntentParser {
  _FixedParser(this.intent);
  final VoiceIntent intent;
  @override
  Future<VoiceIntent> parse(String t) async => intent.copyWith(sourceText: t);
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

/// Wraps a real repository but pretends [missing] isn't bound — for testing
/// a multi-bindingId macro where only one step fails to resolve.
class _PartialKeybinds implements KeybindRepository {
  _PartialKeybinds(this._real, this.missing);
  final KeybindRepository _real;
  final String missing;
  @override
  List<Keybind> all() => _real.all();
  @override
  Keybind? byAction(String scBinding) =>
      scBinding == missing ? null : _real.byAction(scBinding);
  @override
  Future<void> load() async {}
  @override
  List<Keybind> search(String query) => _real.search(query);
}

Future<KeybindRepository> _defaultKeybinds() async {
  final repo = DefaultKeymapRepository(
    assetKey: 'assets/game/defaults/star_citizen_keybinds.json',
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
    minMacroGap: Duration.zero,
    maxMacroGap: Duration.zero,
  );
}

/// Matches [FakeInputInjector]'s own event formatting exactly (raw byte,
/// zero-padded, `E0:` prefix for an extended/[kExtendedBit] scancode).
String _fmt(int code) {
  final raw = rawScancode(code).toRadixString(16).padLeft(2, '0');
  return isExtendedScancode(code) ? 'E0:$raw' : raw;
}

/// Down-in-order, up-in-reverse-order — matches [InputInjector.tapChord].
List<String> _chordEvents(Keybind k) => [
      ...k.scancodes.map((c) => '+${_fmt(c)}'),
      ...k.scancodes.reversed.map((c) => '-${_fmt(c)}'),
    ];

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
    // "raise": the gear-up read-back, not a neutral line.
    expect(r.spokenReply,
        isIn(['Gear up.', 'Raising the gear.', 'Bringing the gear up.']));
  });

  test('spoken reply comes from the catalogue, read back from what was said',
      () async {
    final usecase = _build(
      parser: _FixedParser(
        const VoiceIntent(action: 'request_atc', confidence: 0.9),
      ),
      keybinds: await _defaultKeybinds(),
    );
    final r = await usecase.call('request landing');
    expect(r.spokenReply,
        isIn(replyLinesFor(kIntentByAction['request_atc']!, 'request landing')));
    expect(r.spokenReply, contains('land'));
  });

  test('the same command twice never says the same line twice running',
      () async {
    final usecase = _build(
      parser: _FixedParser(
        const VoiceIntent(action: 'space_brake', confidence: 0.9),
      ),
      keybinds: await _defaultKeybinds(),
    );
    final said = [
      for (var i = 0; i < 12; i++) (await usecase.call('brake')).spokenReply,
    ];
    for (var i = 1; i < said.length; i++) {
      expect(said[i], isNot(said[i - 1]));
    }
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

  test('trace: successful run records ok steps with timing', () async {
    final usecase = _build(
      parser: const FakeIntentParser(),
      keybinds: await _defaultKeybinds(),
    );
    final trace = TraceRecorder();

    final r = await usecase.call('raise the landing gear', trace: trace);
    expect(r.outcome, CommandOutcome.executed);

    final finished = trace.finish(r.message);
    final byLabel = {for (final s in finished.steps) s.label: s};
    expect(byLabel['Intent Engine']!.status, TraceStepStatus.ok);
    expect(byLabel['Keybind Resolver']!.status, TraceStepStatus.ok);
    expect(byLabel['Keybind Resolver']!.detail, contains('N'));
    expect(byLabel['Win32 Injection']!.status, TraceStepStatus.ok);
    expect(finished.totalMs, greaterThanOrEqualTo(0));
  });

  test('trace: a disabled command records the resolver step as disabled '
      'and injection as skipped', () async {
    final disabled = ExecuteVoiceCommand(
      parser: _FixedParser(
        const VoiceIntent(action: 'toggle_lights', confidence: 0.9),
      ),
      keybinds: await _defaultKeybinds(),
      focusGuard: FakeFocusGuard(),
      queue: SerialActionQueue(minGap: Duration.zero, maxGap: Duration.zero),
      injector: FakeInputInjector(),
      executableName: 'StarCitizen.exe',
      confidenceThreshold: 0.55,
      allowedActions: const {'toggle_landing_gear'}, // not toggle_lights
    );
    final trace = TraceRecorder();

    final r = await disabled.call('lights', trace: trace);
    expect(r.outcome, CommandOutcome.commandDisabled);

    final finished = trace.finish(r.message);
    final byLabel = {for (final s in finished.steps) s.label: s};
    expect(byLabel['Keybind Resolver']!.status, TraceStepStatus.disabled);
    expect(byLabel['Win32 Injection']!.status, TraceStepStatus.skipped);
  });

  group('wouldPress (recognised but not run)', () {
    Future<ExecuteVoiceCommand> build(
      String action,
      double confidence, {
      Set<String>? allowed,
      KeybindRepository? keybinds,
    }) async =>
        ExecuteVoiceCommand(
          parser: _FixedParser(VoiceIntent(action: action, confidence: confidence)),
          keybinds: keybinds ?? await _defaultKeybinds(),
          focusGuard: FakeFocusGuard(),
          queue: SerialActionQueue(minGap: Duration.zero, maxGap: Duration.zero),
          injector: FakeInputInjector(),
          executableName: 'StarCitizen.exe',
          confidenceThreshold: 0.55,
          allowedActions: allowed,
        );

    test('a disabled macro carries both chords in press order', () async {
      final keybinds = await _defaultKeybinds();
      final usecase = await build('prep_for_takeoff', 0.61,
          allowed: const {'toggle_landing_gear'}, keybinds: keybinds);

      final r = await usecase.call('get ready to take off');

      expect(r.outcome, CommandOutcome.commandDisabled);
      expect(r.wouldPress, [
        keybinds.byAction('v_flight_ready'),
        keybinds.byAction('v_atc_request'),
      ]);
    });

    test('low confidence and duplicate results carry the keys too', () async {
      final keybinds = await _defaultKeybinds();
      final lights = keybinds.byAction('v_lights')!;

      final low = await (await build('toggle_lights', 0.2, keybinds: keybinds))
          .call('lights');
      expect(low.outcome, CommandOutcome.lowConfidence);
      expect(low.wouldPress, [lights]);

      final dup = await (await build('toggle_lights', 0.9, keybinds: keybinds))
          .call('lights', isDuplicate: (_) => true);
      expect(dup.outcome, CommandOutcome.duplicate);
      expect(dup.wouldPress, [lights]);
    });

    test('an executed command has none', () async {
      final r = await (await build('toggle_lights', 0.9)).call('lights');
      expect(r.outcome, CommandOutcome.executed);
      expect(r.wouldPress, isEmpty);
    });

    test('an intent outside the catalogue has none', () async {
      final r = await (await build('no_such_action', 0.9)).call('nothing');
      expect(r.outcome, CommandOutcome.unknownIntent);
      expect(r.wouldPress, isEmpty);
    });

    test('unbound chords are left out', () async {
      final usecase = await build('prep_for_takeoff', 0.61,
          allowed: const {'toggle_landing_gear'}, keybinds: _EmptyKeybinds());
      final r = await usecase.call('get ready to take off');
      expect(r.outcome, CommandOutcome.commandDisabled);
      expect(r.wouldPress, isEmpty);
    });
  });

  group('chords (what was pressed)', () {
    test('an executed command reports its chord', () async {
      final keybinds = await _defaultKeybinds();
      final usecase = _build(
        parser: const FakeIntentParser(),
        keybinds: keybinds,
      );

      final r = await usecase.call('raise the landing gear');

      expect(r.outcome, CommandOutcome.executed);
      expect(r.chords, [keybinds.byAction('v_toggle_landing_system')]);
      expect(r.wouldPress, isEmpty); // that is for commands that did not run
    });

    test('a macro reports every chord in press order', () async {
      final keybinds = await _defaultKeybinds();
      final usecase = _build(
        parser: _FixedParser(
          const VoiceIntent(action: 'prep_for_takeoff', confidence: 0.9),
        ),
        keybinds: keybinds,
      );

      final r = await usecase.call('get ready to take off');

      expect(r.chords, [
        keybinds.byAction('v_flight_ready'),
        keybinds.byAction('v_atc_request'),
      ]);
    });

    test('a command withheld for focus still reports its chord', () async {
      final keybinds = await _defaultKeybinds();
      final usecase = _build(
        parser: const FakeIntentParser(),
        keybinds: keybinds,
        guard: FakeFocusGuard(allow: false),
      );

      final r = await usecase.call('landing gear');

      expect(r.outcome, CommandOutcome.gameNotFocused);
      expect(r.chords, [keybinds.byAction('v_toggle_landing_system')]);
    });

    test('a rejected command has no chords (see wouldPress)', () async {
      final r = await _build(
        parser: _FixedParser(
          const VoiceIntent(action: 'toggle_lights', confidence: 0.2),
        ),
        keybinds: await _defaultKeybinds(),
      ).call('lights');

      expect(r.outcome, CommandOutcome.lowConfidence);
      expect(r.chords, isEmpty);
    });
  });

  group('linked-command macro (multi-bindingId spec)', () {
    test('injects every bindingId in order', () async {
      final injector = FakeInputInjector();
      final keybinds = await _defaultKeybinds();
      final usecase = _build(
        parser: _FixedParser(
          const VoiceIntent(action: 'prep_for_takeoff', confidence: 0.9),
        ),
        keybinds: keybinds,
        injector: injector,
      );

      final r = await usecase.call('get ready to take off');
      expect(r.outcome, CommandOutcome.executed);
      expect(r.spokenReply, isIn(kIntentByAction['prep_for_takeoff']!.replies));

      final flightReady = keybinds.byAction('v_flight_ready')!;
      final atc = keybinds.byAction('v_atc_request')!;
      expect(injector.events,
          [..._chordEvents(flightReady), ..._chordEvents(atc)]);
    });

    test('a keyword phrase resolves the macro via FakeIntentParser', () async {
      final usecase = _build(
        parser: const FakeIntentParser(),
        keybinds: await _defaultKeybinds(),
      );
      final r = await usecase.call('get ready to take off');
      expect(r.outcome, CommandOutcome.executed);
      expect(r.intent!.action, 'prep_for_takeoff');
    });

    test('all-or-nothing: one unbound bindingId injects nothing', () async {
      final injector = FakeInputInjector();
      final keybinds = await _defaultKeybinds();
      final usecase = _build(
        parser: _FixedParser(
          const VoiceIntent(action: 'prep_for_takeoff', confidence: 0.9),
        ),
        keybinds: _PartialKeybinds(keybinds, 'v_atc_request'),
        injector: injector,
      );

      final r = await usecase.call('get ready to take off');
      expect(r.outcome, CommandOutcome.unboundAction);
      expect(r.message, contains('v_atc_request'));
      expect(injector.events, isEmpty);
    });
  });
}
