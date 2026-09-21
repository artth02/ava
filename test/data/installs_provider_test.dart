import 'package:ava/core/audio/fake_tts_capability_service.dart';
import 'package:ava/core/audio/tts_capability_service.dart' show TtsCapabilities;
import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/setup/artifact_manifest.dart' show TargetOs;
import 'package:ava/core/setup/dependency.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/dependency_install_provider.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_dependencies.dart';

/// Counts how often the voice facts were probed.
class _CountingCaps extends FakeTtsCapabilityService {
  _CountingCaps() : super(network: true);
  int probes = 0;

  @override
  Future<TtsCapabilities> probe() {
    probes++;
    return super.probe();
  }
}

/// Stands in for `HttpException` with the same `toString()` shape.
class _HttpExceptionLike implements Exception {
  const _HttpExceptionLike(this.message);
  final String message;
  @override
  String toString() => 'HttpException: $message';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  late FakeDependencyProbe probe;
  late FakeDependencyInstaller installer;
  late _CountingCaps caps;
  late ConsoleLog log;

  Future<ProviderContainer> make({Set<DependencyId> installed = const {}}) async {
    probe = FakeDependencyProbe(installed);
    installer = FakeDependencyInstaller(probe: probe);
    caps = _CountingCaps();
    log = ConsoleLog();
    final c = ProviderContainer(overrides: [
      settingsStoreProvider.overrideWithValue(await SettingsStore.open()),
      consoleLogProvider.overrideWithValue(log),
      ttsCapabilityServiceProvider.overrideWithValue(caps),
      dependencyProbeProvider.overrideWithValue(probe),
      dependencyInstallerProvider.overrideWithValue(installer),
      // The whisper.cpp program only has a download on Windows; plan for it
      // whatever machine runs the test.
      dependencyTargetOsProvider.overrideWithValue(TargetOs.windows),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  InstallState state(ProviderContainer c, DependencyId id) =>
      c.read(installsProvider.notifier).of(id);
  Installs notifier(ProviderContainer c) => c.read(installsProvider.notifier);
  Future<void> pump() => Future<void>.delayed(Duration.zero);

  const kokoro = DependencyId.kokoroVoices;

  test('starts idle', () async {
    final c = await make();
    expect(state(c, kokoro).status, InstallStatus.idle);
  });

  test('reports progress and returns to idle when done', () async {
    final c = await make();
    final done = notifier(c).start(kokoro);
    await pump();

    expect(installer.installs, [kokoro]);
    expect(state(c, kokoro).isRunning, isTrue);
    expect(state(c, kokoro).stepTitle, contains('Kokoro'));

    installer.tick(DownloadPhase.downloading, received: 50, total: 200);
    await pump();
    expect(state(c, kokoro).progress!.fraction, 0.25);
    expect(state(c, kokoro).canCancel, isTrue);

    installer.tick(DownloadPhase.extracting);
    await pump();
    expect(state(c, kokoro).canCancel, isFalse, reason: 'unpacking cannot be stopped');

    await installer.finish();
    await done;
    expect(state(c, kokoro).status, InstallStatus.idle);
  });

  test('something already installed is left alone', () async {
    final c = await make(installed: {kokoro});
    await notifier(c).start(kokoro);
    expect(installer.installs, isEmpty);
    expect(state(c, kokoro).status, InstallStatus.idle);
  });

  group('prerequisites', () {
    test('a whisper model brings the whisper.cpp program first, in order',
        () async {
      final c = await make();
      final done = notifier(c).start(DependencyId.whisperModelStandard);
      await pump();

      expect(installer.installs, [DependencyId.whisperBinary]);
      expect(state(c, DependencyId.whisperModelStandard).step,
          DependencyId.whisperBinary);

      await installer.finish();
      await pump();
      expect(installer.installs,
          [DependencyId.whisperBinary, DependencyId.whisperModelStandard]);
      expect(state(c, DependencyId.whisperModelStandard).step,
          DependencyId.whisperModelStandard);

      await installer.finish();
      await done;
      expect(state(c, DependencyId.whisperModelStandard).status,
          InstallStatus.idle);
    });

    test('an installed program is not fetched again', () async {
      final c = await make(installed: {DependencyId.whisperBinary});
      final done = notifier(c).start(DependencyId.whisperModelFast);
      await pump();
      expect(installer.installs, [DependencyId.whisperModelFast]);
      await installer.finish();
      await done;
    });

    test('if the first step fails the model is not attempted', () async {
      final c = await make();
      final done = notifier(c).start(DependencyId.whisperModelFast);
      await pump();
      await installer.fail(StateError('the download was cut short'));
      await done;

      expect(installer.installs, [DependencyId.whisperBinary]);
      expect(state(c, DependencyId.whisperModelFast).status, InstallStatus.failed);
    });
  });

  test('the missing-list follows the probe, and is refreshed when a download ends',
      () async {
    final c = await make();
    expect(await c.read(missingDependenciesProvider(kokoro).future), [kokoro]);

    final done = notifier(c).start(kokoro);
    await pump();
    await installer.finish(); // marks it installed in the probe
    await done;

    expect(await c.read(missingDependenciesProvider(kokoro).future), isEmpty);
  });

  test('when Kokoro finishes the voices are re-checked, so they turn ready',
      () async {
    final c = await make();
    await c.read(ttsCapabilitiesProvider.future);
    expect(caps.probes, 1);

    final done = notifier(c).start(kokoro);
    await pump();
    caps.kokoroModel = true; // the model is on disk now
    await installer.finish();
    await done;

    expect((await c.read(ttsCapabilitiesProvider.future)).kokoroModel, isTrue);
    expect(caps.probes, 2);
  });

  test('a speech-model download restarts the speech engine; Kokoro does not',
      () async {
    final c = await make(installed: {DependencyId.whisperBinary});
    final engine = c.read(whisperServerManagerProvider);

    var done = notifier(c).start(kokoro);
    await pump();
    await installer.finish();
    await done;
    expect(identical(c.read(whisperServerManagerProvider), engine), isTrue,
        reason: 'voices are not the speech engine');

    done = notifier(c).start(DependencyId.whisperModelFast);
    await pump();
    await installer.finish();
    await done;
    expect(identical(c.read(whisperServerManagerProvider), engine), isFalse,
        reason: 'a new model means a new server, so it picks the file up');
  });

  group('failure', () {
    test('is kept, readable, and can be retried', () async {
      final c = await make();
      final first = notifier(c).start(kokoro);
      await pump();
      await installer.fail(StateError('the download was cut short'));
      await first;

      expect(state(c, kokoro).status, InstallStatus.failed);
      expect(state(c, kokoro).error, 'the download was cut short');
      expect(log.history.any((e) => e.message.contains('cut short')), isTrue);

      final second = notifier(c).start(kokoro); // Retry
      await pump();
      expect(state(c, kokoro).isRunning, isTrue);
      expect(installer.installs, hasLength(2));
      await installer.finish();
      await second;
      expect(state(c, kokoro).status, InstallStatus.idle);
    });

    test('an HTTP error reads without the exception type', () async {
      final c = await make();
      final done = notifier(c).start(kokoro);
      await pump();
      await installer.fail(const _HttpExceptionLike('GET x → 404'));
      await done;
      expect(state(c, kokoro).error, 'GET x → 404');
    });

    test('dismissing it returns to idle', () async {
      final c = await make();
      final done = notifier(c).start(kokoro);
      await pump();
      await installer.fail(StateError('nope'));
      await done;

      notifier(c).clearError(kokoro);
      expect(state(c, kokoro).status, InstallStatus.idle);
    });
  });

  group('cancel', () {
    test('stops the download and goes back to idle', () async {
      final c = await make();
      final done = notifier(c).start(kokoro);
      await pump();
      installer.tick(DownloadPhase.downloading, received: 10, total: 100);
      await pump();

      notifier(c).cancel(kokoro);
      await done; // start() must not hang after a cancel

      expect(installer.cancelled, isTrue);
      expect(state(c, kokoro).status, InstallStatus.idle);
    });

    test('a cancelled chain does not go on to the next step', () async {
      final c = await make();
      final done = notifier(c).start(DependencyId.whisperModelFast);
      await pump();
      installer.tick(DownloadPhase.downloading, received: 1, total: 10);
      await pump();

      notifier(c).cancel(DependencyId.whisperModelFast);
      await done;
      expect(installer.installs, [DependencyId.whisperBinary],
          reason: 'the model download never began');
    });

    test('does nothing once unpacking has begun', () async {
      final c = await make();
      final done = notifier(c).start(kokoro);
      await pump();
      installer.tick(DownloadPhase.extracting);
      await pump();

      notifier(c).cancel(kokoro);
      expect(installer.cancelled, isFalse);
      expect(state(c, kokoro).isRunning, isTrue);

      await installer.finish();
      await done;
    });
  });

  test('a second start while one is running does not start another', () async {
    final c = await make();
    final first = notifier(c).start(kokoro);
    await pump();
    await notifier(c).start(kokoro); // returns at once
    expect(installer.installs, hasLength(1));

    await installer.finish();
    await first;
  });

  test('two different downloads have their own progress', () async {
    final c = await make(installed: {DependencyId.whisperBinary});
    final a = notifier(c).start(kokoro);
    await pump();
    expect(state(c, kokoro).isRunning, isTrue);
    expect(state(c, DependencyId.whisperModelFast).status, InstallStatus.idle);
    await installer.finish();
    await a;
  });
}
