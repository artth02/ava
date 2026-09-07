import 'dart:math';

import 'package:ava/core/queue/serial_action_queue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SerialActionQueue', () {
    test('runs jobs strictly FIFO and never concurrently', () async {
      final q = SerialActionQueue(
        random: Random(1),
        minGap: Duration.zero,
        maxGap: Duration.zero,
      );
      final order = <int>[];
      var active = 0;
      var maxActive = 0;

      Future<void> job(int id) async {
        active++;
        maxActive = max(maxActive, active);
        await Future<void>.delayed(const Duration(milliseconds: 5));
        order.add(id);
        active--;
      }

      await Future.wait([
        for (var i = 0; i < 5; i++) q.enqueue('job$i', () => job(i)),
      ]);

      expect(order, [0, 1, 2, 3, 4]);
      expect(maxActive, 1);
      expect(q.pending, 0);
    });

    test('a failing job does not stall the queue', () async {
      final q = SerialActionQueue(minGap: Duration.zero, maxGap: Duration.zero);
      final done = <String>[];

      final bad = q.enqueue('bad', () async => throw StateError('boom'));
      final good = q.enqueue('good', () async => done.add('good'));

      await expectLater(bad, throwsA(isA<StateError>()));
      await good;
      expect(done, ['good']);
    });

    test('close rejects queued and future work', () async {
      final q = SerialActionQueue(minGap: Duration.zero, maxGap: Duration.zero);
      q.close();
      await expectLater(
        q.enqueue('late', () async {}),
        throwsA(isA<StateError>()),
      );
    });
  });
}
