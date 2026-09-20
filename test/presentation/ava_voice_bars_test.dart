import 'package:ava/presentation/providers/ava_state_provider.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/widgets/ava_voice_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_voice_listener.dart';

List<double> _heights(int n, List<double> trail,
        {double maxHalf = 100, double minHalf = 3}) =>
    barHalfHeights(n: n, trail: trail, maxHalf: maxHalf, minHalf: minHalf);

/// A trail with one pulse [k] steps back and silence elsewhere.
List<double> _pulseAt(int k, {int len = 48, double v = 1}) =>
    List<double>.generate(len, (i) => i == k ? v : 0);

void main() {
  group('barHalfHeights', () {
    test('is mirror-symmetric about the centre (odd and even counts)', () {
      final trail = [for (var i = 0; i < 48; i++) (i * 0.037) % 1];
      for (final n in [6, 31, 32, 33, 95]) {
        final h = _heights(n, trail);
        for (var i = 0; i < n; i++) {
          expect(h[i], h[n - 1 - i], reason: 'n=$n bar $i');
        }
      }
    });

    test('silence leaves every bar a dot', () {
      expect(_heights(33, List.filled(48, 0), minHalf: 4).every((v) => v == 4),
          isTrue);
    });

    test('the newest level drives the middle bar, older ones sit further out',
        () {
      // Voice now: only the centre is up.
      final now = _heights(33, _pulseAt(0));
      expect(now[16], greaterThan(3));
      expect(now.where((v) => v > 3 + 1e-9).length, 1);

      // The same pulse, 5 steps later: it has left the centre, on both sides.
      final later = _heights(33, _pulseAt(5));
      expect(later[16], 3);
      expect(later[16 - 5], greaterThan(3));
      expect(later[16 + 5], greaterThan(3));
      expect(later[16 - 5], later[16 + 5]);
    });

    test('the wave dims as it travels outward', () {
      final near = _heights(33, _pulseAt(1))[16 + 1] - 3;
      final far = _heights(33, _pulseAt(15))[16 + 15] - 3;
      expect(far, lessThan(near));
      expect(far, greaterThan(0));
    });

    test('a louder voice makes taller bars', () {
      expect(_heights(33, _pulseAt(0, v: 0.9))[16],
          greaterThan(_heights(33, _pulseAt(0, v: 0.3))[16]));
    });

    test('leaves headroom even at full scale', () {
      final h = _heights(33, List.filled(48, 1), maxHalf: 100);
      expect(h.reduce((a, b) => a > b ? a : b), lessThan(100));
    });

    test('is a pure function of the trail — no time or phase', () {
      final t = _pulseAt(3, v: 0.6);
      expect(_heights(33, t), _heights(33, t));
    });

    test('a short trail is held at its last value rather than overrunning', () {
      final h = _heights(95, [0.5, 0.5]);
      expect(h.length, 95);
      expect(h.every((v) => v >= 3 && v <= 100), isTrue);
    });

    test('stays within minHalf..maxHalf', () {
      for (final v in [0.0, 0.5, 1.0, 2.0, -1.0]) {
        final h = _heights(95, List.filled(48, v), maxHalf: 40, minHalf: 5);
        expect(h.every((x) => x >= 5 && x <= 40), isTrue, reason: '$v');
      }
    });
  });

  group('AvaVoiceBars', () {
    late TestVoiceListener listener;
    setUp(() => listener = TestVoiceListener());
    tearDown(() => listener.controller.close());

    Future<void> pump(WidgetTester tester, AvaVisualState state) async {
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [
          avaVisualStateProvider.overrideWithValue(state),
          voiceListenerProvider.overrideWithValue(listener),
        ],
        child: const MaterialApp(
          home: Scaffold(body: Center(child: AvaVoiceBars.compact(size: 88))),
        ),
      ));
      await tester.pump();
    }

    List<double> trail(WidgetTester tester) => ((tester
            .widgetList<CustomPaint>(find.descendant(
                of: find.byType(AvaVoiceBars),
                matching: find.byType(CustomPaint)))
            .map((p) => p.painter)
            .whereType<CustomPainter>()
            .single as dynamic)
        .trail as List<double>);

    /// Index of the tallest entry of the trail (the wave's crest).
    int crest(WidgetTester tester) {
      final t = trail(tester);
      var best = 0;
      for (var i = 1; i < t.length; i++) {
        if (t[i] > t[best]) best = i;
      }
      return best;
    }

    /// Deliver one mic level, then let [steps] wave steps (28 ms each) run.
    Future<void> feed(WidgetTester tester, double rms, {int steps = 1}) async {
      listener.controller.add(rms);
      await tester.pump(); // deliver the event
      for (var i = 0; i < steps; i++) {
        await tester.pump(const Duration(milliseconds: 28));
      }
    }

    Future<void> rest(WidgetTester tester, {int steps = 1}) async {
      for (var i = 0; i < steps; i++) {
        await tester.pump(const Duration(milliseconds: 28));
      }
    }

    testWidgets('at rest the trail is flat and no timer runs', (tester) async {
      await pump(tester, AvaVisualState.idle);
      expect(trail(tester).every((v) => v == 0), isTrue);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('a voice enters at the middle', (tester) async {
      await pump(tester, AvaVisualState.listening);
      await feed(tester, 0.05);
      expect(trail(tester)[0], greaterThan(0.2));
    });

    testWidgets('the wave travels outward once the voice stops',
        (tester) async {
      await pump(tester, AvaVisualState.listening);
      await feed(tester, 0.08, steps: 3);
      await feed(tester, 0.08, steps: 3);
      final early = crest(tester);
      await rest(tester, steps: 6);
      final later = crest(tester);
      expect(later, greaterThan(early)); // moved away from the middle
      await rest(tester, steps: 6);
      expect(crest(tester), greaterThan(later));
    });

    testWidgets('reacts from the first syllable, before the VAD says "hearing"',
        (tester) async {
      await pump(tester, AvaVisualState.idle); // armed, not yet hearing
      await feed(tester, 0.05);
      expect(trail(tester)[0], greaterThan(0.2));
    });

    testWidgets('quiet speech is still visible', (tester) async {
      await pump(tester, AvaVisualState.idle);
      await feed(tester, 0.02, steps: 2);
      expect(trail(tester).reduce((a, b) => a > b ? a : b), greaterThan(0.1));
    });

    testWidgets('ordinary speech stays mid-scale — only a shout tops out',
        (tester) async {
      await pump(tester, AvaVisualState.idle);
      for (var i = 0; i < 8; i++) {
        await feed(tester, 0.04);
      }
      final peak = trail(tester).reduce((a, b) => a > b ? a : b);
      expect(peak, inInclusiveRange(0.3, 0.75));
    });

    testWidgets('room noise below the floor does not move the bars',
        (tester) async {
      await pump(tester, AvaVisualState.idle);
      await feed(tester, 0.003, steps: 3);
      expect(trail(tester).every((v) => v == 0), isTrue);
    });

    testWidgets('falls back to rest, and stops its timer, after the wave leaves',
        (tester) async {
      await pump(tester, AvaVisualState.listening);
      await feed(tester, 0.05, steps: 2);
      expect(trail(tester)[0], greaterThan(0.2));

      await rest(tester, steps: 120); // decay + a full trip to the outer bars
      expect(trail(tester).every((v) => v == 0), isTrue);
      // Idle again: nothing left to run.
      await tester.pumpAndSettle();
    });

    testWidgets('follows a replacement listener', (tester) async {
      final replacement = TestVoiceListener();
      addTearDown(replacement.controller.close);
      Widget app(TestVoiceListener l) => ProviderScope(
            overrides: [
              avaVisualStateProvider.overrideWithValue(AvaVisualState.idle),
              voiceListenerProvider.overrideWith((ref) => ref.watch(_current)),
              _current.overrideWithValue(l),
            ],
            child: const MaterialApp(
              home:
                  Scaffold(body: Center(child: AvaVoiceBars.compact(size: 88))),
            ),
          );

      await tester.pumpWidget(app(listener));
      await tester.pump();
      await tester.pumpWidget(app(replacement));
      await tester.pump();

      replacement.controller.add(0.05);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 28));
      expect(trail(tester)[0], greaterThan(0.2));
    });

    testWidgets('processing and speaking are still — no synthetic wiggle',
        (tester) async {
      for (final state in [AvaVisualState.processing, AvaVisualState.speaking]) {
        await pump(tester, state);
        await tester.pump(const Duration(milliseconds: 700));
        expect(trail(tester).every((v) => v == 0), isTrue);
      }
    });
  });
}

/// Lets a test swap the listener behind `voiceListenerProvider`.
final _current = Provider<TestVoiceListener>((ref) => throw UnimplementedError());
