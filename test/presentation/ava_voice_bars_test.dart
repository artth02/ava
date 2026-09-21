import 'package:ava/presentation/providers/ava_state_provider.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/widgets/ava_voice_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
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

  group('the bars\' look', () {
    test('rests as thin, airy, almost-round dots', () {
      final m = barMetrics(canvasWidth: 200, canvasHeight: 200, n: 23);

      expect(m.width, lessThan(5));
      expect(m.gap, greaterThan(m.width)); // airy: a gap wider than the bar
      // A resting bar is its round caps plus a sliver: barely taller than wide.
      final restHeight = m.width + 2 * m.restHalf;
      expect(restHeight, lessThan(m.width * 1.3));
    });

    test('a short canvas keeps the resting dots small', () {
      final m = barMetrics(canvasWidth: 176, canvasHeight: 10, n: 19);
      expect(m.restHalf, lessThanOrEqualTo(1)); // 10% of the canvas height
    });
  });

  group('AvaVoiceBars.compact', () {
    late TestVoiceListener listener;
    setUp(() => listener = TestVoiceListener());
    tearDown(() => listener.controller.close());

    testWidgets('has the big one\'s look: same bar pitch, fading edges',
        (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          avaVisualStateProvider.overrideWithValue(AvaVisualState.listening),
          voiceListenerProvider.overrideWithValue(listener),
        ],
        child: const MaterialApp(
          home: Scaffold(body: Center(child: AvaVoiceBars.compact(size: 88))),
        ),
      ));
      await tester.pump();

      final art = tester.getRect(find.descendant(
          of: find.byType(AvaVoiceBars), matching: find.byType(CustomPaint)));
      final painter = tester
          .widget<CustomPaint>(find.descendant(
              of: find.byType(AvaVoiceBars), matching: find.byType(CustomPaint)))
          .painter as dynamic;
      final n = painter.barCount as int;

      expect(n.isOdd, isTrue); // a bar dead centre
      expect(art.width / n, closeTo(9, 0.5)); // one bar per 9 px, like the big one
      expect(art.width, lessThanOrEqualTo(176));
      final m = barMetrics(
          canvasWidth: art.width, canvasHeight: art.height, n: n);
      expect(m.width, lessThan(5)); // thin
      expect(m.gap, greaterThan(m.width)); // airy
    });
  });

  group('AvaVoiceBars.fill', () {
    late TestVoiceListener listener;
    setUp(() => listener = TestVoiceListener());
    tearDown(() => listener.controller.close());

    Future<void> pumpFill(WidgetTester tester, double width) async {
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [
          avaVisualStateProvider.overrideWithValue(AvaVisualState.listening),
          voiceListenerProvider.overrideWithValue(listener),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                  width: width, height: 120, child: const AvaVoiceBars.fill()),
            ),
          ),
        ),
      ));
      await tester.pump();
    }

    Finder painted() => find.descendant(
        of: find.byType(AvaVoiceBars), matching: find.byType(CustomPaint));

    testWidgets('draws in the middle half of its width, centred', (tester) async {
      await pumpFill(tester, 400);
      final host = tester.getRect(find.byType(AvaVoiceBars));
      final art = tester.getRect(painted());
      expect(art.width, closeTo(host.width / 2, 1));
      expect(art.center.dx, closeTo(host.center.dx, 0.5));
    });

    testWidgets('fades out towards both sides, solid in the middle',
        (tester) async {
      tester.view.physicalSize = const Size(600, 200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const key = Key('bars');
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [
          avaVisualStateProvider.overrideWithValue(AvaVisualState.listening),
          voiceListenerProvider.overrideWithValue(listener),
        ],
        child: const MaterialApp(
          home: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: Colors.black,
              child: SizedBox(
                  width: 600, height: 200, child: AvaVoiceBars.fill()),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400)); // colour settles

      final boundary = tester.getRect(find.byKey(key));
      final art = tester.getRect(painted());
      final n = (tester.widget<CustomPaint>(painted()).painter as dynamic)
          .barCount as int;
      final m = barMetrics(
          canvasWidth: art.width, canvasHeight: art.height, n: n);
      final total = n * m.width + (n - 1) * m.gap;

      final (image, data) = (await tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(find.byKey(key))
            .toImage();
        return (image, (await image.toByteData())!);
      }))!;

      // Brightness of the dot of bar [i] (they rest on the row's middle line).
      double glow(int i) {
        final x = (art.left - boundary.left + (art.width - total) / 2 +
                i * (m.width + m.gap) + m.width / 2)
            .round();
        final y = (art.center.dy - boundary.top).round();
        final at = (y * image.width + x) * 4;
        return [data.getUint8(at), data.getUint8(at + 1), data.getUint8(at + 2)]
            .reduce((a, b) => a > b ? a : b)
            .toDouble();
      }

      final middle = glow(n ~/ 2);
      expect(middle, greaterThan(150)); // the state colour, unfaded
      final edge = n ~/ 12; // deep inside the fade zone, near the end
      expect(glow(0), lessThan(middle * 0.2)); // all but gone at the very end
      expect(glow(edge), lessThan(middle * 0.5));
      expect(glow(edge), greaterThan(glow(0))); // and brighter as it comes in
      expect(glow((n * 0.46).round()), greaterThan(middle * 0.9)); // solid past the fade
      // Both sides alike.
      expect(glow(n - 1 - edge), closeTo(glow(edge), 3));
    });

    testWidgets('a very wide window gets a bounded, centred strip',
        (tester) async {
      tester.view.physicalSize = const Size(4000, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpFill(tester, 3000);
      final art = tester.getRect(painted());
      final painter = tester.widget<CustomPaint>(painted()).painter as dynamic;
      expect(painter.barCount, 61); // capped by the wave history
      expect(art.width, lessThan(600));
      expect(art.center.dx, closeTo(2000, 0.5));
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

    testWidgets('a burst spreads outward from the middle, then fades',
        (tester) async {
      await pump(tester, AvaVisualState.listening);
      await feed(tester, 0.08); // one loud reading
      var t = trail(tester);
      expect(t[0], greaterThan(0.2));
      expect(t[3], 0); // not out there yet

      await rest(tester, steps: 3);
      t = trail(tester);
      expect(t[3], greaterThan(0)); // it has travelled out
      expect(t[8], 0); // ...but no further than it has had time to reach

      await rest(tester, steps: 40);
      expect(trail(tester).every((v) => v == 0), isTrue); // and it is gone
    });

    testWidgets('the wave loses its effect quickly and never reaches the ends',
        (tester) async {
      await pump(tester, AvaVisualState.listening);
      for (var i = 0; i < 40; i++) {
        await feed(tester, 0.08); // a sustained loud voice
      }
      final t = trail(tester);
      expect(t[0], greaterThan(0.5));
      expect(t[5], lessThan(t[0] * 0.5));
      expect(t[10], lessThan(t[0] * 0.25));
      expect(t[20], 0); // gone well before the outer bars of any layout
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

    testWidgets('a silent room presents no frames: quiet levels change nothing',
        (tester) async {
      await pump(tester, AvaVisualState.listening);
      final before = trail(tester);

      // The mic reports ~50x/s even in a silent room; two seconds of it.
      for (var i = 0; i < 100; i++) {
        listener.controller.add(0.002);
        await tester.pump(const Duration(milliseconds: 20));
      }

      expect(identical(trail(tester), before), isTrue,
          reason: 'the widget was rebuilt with a new trail');
      expect(tester.binding.hasScheduledFrame, isFalse,
          reason: 'quiet levels must not schedule frames');
    });

    testWidgets('after a voice fades the bars stop asking for frames',
        (tester) async {
      await pump(tester, AvaVisualState.listening);
      await feed(tester, 0.08, steps: 3);
      await rest(tester, steps: 80); // the wave dies out
      expect(trail(tester).every((v) => v == 0), isTrue);

      // Back to a silent room: no more frames requested.
      for (var i = 0; i < 20; i++) {
        listener.controller.add(0.002);
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(tester.binding.hasScheduledFrame, isFalse);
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
