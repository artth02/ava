import 'dart:io';

import 'package:ava/core/platform/game_process_detector_fake.dart';
import 'package:ava/core/platform/game_process_detector_windows.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('gameRunningProvider reflects the detector', () async {
    final detector = FakeGameProcessDetector(running: true);
    final c = ProviderContainer(
      overrides: [gameProcessDetectorProvider.overrideWithValue(detector)],
    );
    addTearDown(c.dispose);

    c.listen(gameRunningProvider, (_, _) {});
    expect(await c.read(gameRunningProvider.future), isTrue);
  });

  test('gameRunningProvider reports not running', () async {
    final c = ProviderContainer(
      overrides: [
        gameProcessDetectorProvider
            .overrideWithValue(FakeGameProcessDetector(running: false)),
      ],
    );
    addTearDown(c.dispose);

    c.listen(gameRunningProvider, (_, _) {});
    expect(await c.read(gameRunningProvider.future), isFalse);
  });

  group('WindowsGameProcessDetector', () {
    final skip = Platform.isWindows ? null : 'Windows only';

    test('finds a process that is running (case-insensitive)', () async {
      final d = WindowsGameProcessDetector();
      expect(await d.isRunning('EXPLORER.EXE'), isTrue);
    }, skip: skip);

    test('does not find a process that is not running', () async {
      final d = WindowsGameProcessDetector();
      expect(await d.isRunning('definitely_not_running_ava.exe'), isFalse);
    }, skip: skip);
  });
}
