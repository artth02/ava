import 'package:ava/core/trace/command_trace.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('stepSync records a synchronous step with its detail and returns the result', () {
    final trace = TraceRecorder();

    final result = trace.stepSync('Resolve names', () => 42, detail: (r) => 'got $r');

    expect(result, 42);
    final step = trace.steps.single;
    expect((step.label, step.status, step.detail), ('Resolve names', TraceStepStatus.ok, 'got 42'));
    expect(step.durationMs, isNotNull);
  });

  test('stepSync records a throwing step as an error and rethrows', () {
    final trace = TraceRecorder();

    expect(() => trace.stepSync<int>('Understand', () => throw StateError('bad')),
        throwsStateError);
    expect(trace.steps.single.status, TraceStepStatus.error);
    expect(trace.steps.single.detail, contains('bad'));
  });

  test('steps is a snapshot in recording order', () {
    final trace = TraceRecorder()
      ..add('A', TraceStepStatus.ok, durationMs: 1)
      ..skip('B', 'not needed');
    final snapshot = trace.steps;
    trace.add('C', TraceStepStatus.ok);

    expect([for (final s in snapshot) s.label], ['A', 'B']);
    expect(() => snapshot.add(snapshot.first), throwsUnsupportedError);
  });
}
