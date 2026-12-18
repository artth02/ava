import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/platform/focus_guard_fake.dart';
import 'package:ava/core/platform/input_injector_fake.dart';
import 'package:ava/core/queue/serial_action_queue.dart';
import 'package:ava/core/scancode/scancode_map.dart';
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/game/data/keybind/default_keymap_repository.dart';
import 'package:ava/game/domain/command_reply.dart';
import 'package:ava/game/domain/entities/keybind.dart';
import 'package:ava/game/domain/intent_catalog.dart';
import 'package:ava/game/domain/repositories/keybind_repository.dart';
import 'package:ava/game/domain/usecases/execute_command_chain.dart';
import 'package:ava/game/domain/usecases/execute_voice_command.dart';
import 'package:flutter_test/flutter_test.dart';

/// Matches [FakeInputInjector]'s own event formatting exactly.
String _fmt(int code) {
  final raw = rawScancode(code).toRadixString(16).padLeft(2, '0');
  return isExtendedScancode(code) ? 'E0:$raw' : raw;
}

List<String> _chordEvents(Keybind k) => [
      ...k.scancodes.map((c) => '+${_fmt(c)}'),
      ...k.scancodes.reversed.map((c) => '-${_fmt(c)}'),
    ];

Future<KeybindRepository> _defaultKeybinds() async {
  final repo = DefaultKeymapRepository(
    assetKey: 'assets/game/defaults/star_citizen_keybinds.json',
    fromAsset: false,
  );
  await repo.load();
  return repo;
}

Future<ExecuteCommandChain> _buildChain({FakeInputInjector? injector}) async {
  final command = ExecuteVoiceCommand(
    parser: const FakeIntentParser(),
    keybinds: await _defaultKeybinds(),
    focusGuard: FakeFocusGuard(),
    queue: SerialActionQueue(minGap: Duration.zero, maxGap: Duration.zero),
    injector: injector ?? FakeInputInjector(),
    executableName: 'StarCitizen.exe',
    confidenceThreshold: 0.55,
    log: ConsoleLog(),
    minMacroGap: Duration.zero,
    maxMacroGap: Duration.zero,
  );
  return ExecuteCommandChain(
    command,
    minGap: Duration.zero,
    maxGap: Duration.zero,
  );
}

void main() {
  test('a single-clause command produces one result', () async {
    final chain = await _buildChain();
    final result = await chain.call('raise the landing gear');
    expect(result.results, hasLength(1));
    expect(result.results.single.outcome, CommandOutcome.executed);
    expect(result.results.single.intent!.action, 'toggle_landing_gear');
  });

  test('an explicit chain executes every clause in order', () async {
    final result = await (await _buildChain())
        .call('request take off, turn on lights and turn on quantum');

    expect(result.results, hasLength(3));
    expect(result.results.map((r) => r.intent!.action), [
      'request_atc',
      'toggle_lights',
      'quantum_mode',
    ]);
    expect(result.results.every((r) => r.didExecute), isTrue);
    // One line per clause, each read back from its own words, in order.
    final lines = result.results.map((r) => r.spokenReply!).toList();
    expect(lines[0],
        isIn(replyLinesFor(kIntentByAction['request_atc']!, 'request take off')));
    expect(lines[0], isNot(isIn(kIntentByAction['request_atc']!.replies)));
    expect(lines[1], 'Lights on.');
    expect(lines[2], isIn(kIntentByAction['quantum_mode']!.replies));
    expect(result.combinedReply, lines.join(' '));
  });

  test('a clause that fails to resolve is skipped, the rest still run', () async {
    final result = await (await _buildChain())
        .call('request take off, absolute unrecognisable gibberish, turn on quantum');

    expect(result.results, hasLength(3));
    expect(result.results[0].outcome, CommandOutcome.executed);
    expect(result.results[1].outcome, CommandOutcome.parseFailed);
    expect(result.results[2].outcome, CommandOutcome.executed);
    expect(result.executed, hasLength(2));
    expect(result.combinedReply,
        result.executed.map((r) => r.spokenReply!).join(' '));
  });

  test('clauses inject in spoken order', () async {
    final injector = FakeInputInjector();
    await (await _buildChain(injector: injector))
        .call('turn on lights and turn on quantum');

    final keybinds = await _defaultKeybinds();
    final lights = keybinds.byAction('v_lights')!;
    final quantum = keybinds.byAction('v_toggle_qdrive_engagement')!;
    expect(injector.events, [..._chordEvents(lights), ..._chordEvents(quantum)]);
  });

  test('no clauses (empty command) produce no results', () async {
    final result = await (await _buildChain()).call('');
    expect(result.results, isEmpty);
    expect(result.combinedReply, isNull);
  });
}
