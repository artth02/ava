import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/setup/artifact_manifest.dart';
import '../../core/setup/dependency.dart';
import '../../core/setup/dependency_installer.dart';
import '../../core/setup/dependency_probe.dart';
import 'app_providers.dart';
import 'listening_providers.dart';
import 'lore_providers.dart';
import 'voice_providers.dart';

final dependencyProbeProvider =
    Provider<DependencyProbe>((ref) => DiskDependencyProbe());

/// The OS the downloads are planned for. Overridable so a test does not depend on
/// the machine it runs on (some pieces only have a download on Windows).
final dependencyTargetOsProvider =
    Provider<TargetOs>((ref) => currentTargetOs());

final dependencyInstallerProvider = Provider<DependencyInstaller>(
  (ref) => HttpDependencyInstaller(probe: ref.watch(dependencyProbeProvider)),
);

/// What still has to be downloaded for [id] to work (empty = it is ready). A
/// whisper.cpp model also lists the whisper.cpp program when that is missing.
/// Invalidated when an install finishes.
final missingDependenciesProvider =
    FutureProvider.family<List<DependencyId>, DependencyId>(
  (ref, id) => missingFor(
    id,
    ref.watch(dependencyProbeProvider),
    os: ref.watch(dependencyTargetOsProvider),
  ),
);

enum InstallStatus { idle, running, failed }

/// Where one download stands. [progress] is set while [running] ([step] is the
/// piece being fetched, which differs from the one asked for when a prerequisite
/// comes first); [error] while [failed].
class InstallState {
  const InstallState.idle()
      : status = InstallStatus.idle,
        progress = null,
        step = null,
        error = null;

  const InstallState.running(DownloadProgress this.progress, DependencyId this.step)
      : status = InstallStatus.running,
        error = null;

  const InstallState.failed(String this.error)
      : status = InstallStatus.failed,
        progress = null,
        step = null;

  final InstallStatus status;
  final DownloadProgress? progress;
  final DependencyId? step;
  final String? error;

  bool get isRunning => status == InstallStatus.running;

  /// Only the download itself can be stopped; unpacking runs to its end.
  bool get canCancel =>
      isRunning &&
      (progress!.phase == DownloadPhase.connecting ||
          progress!.phase == DownloadPhase.downloading);

  /// Human name of the piece being fetched, for the progress line.
  String get stepTitle => kManifest[step]?.spec.title ?? '';
}

/// Runs downloads from the settings screens and keeps their progress for the UI.
/// A download outlives the dialog that started it: it belongs to the app.
final installsProvider =
    NotifierProvider<Installs, Map<DependencyId, InstallState>>(Installs.new);

class _Run {
  StreamSubscription<DownloadProgress>? sub;
  Completer<void>? stepDone;
  bool cancelled = false;
}

class Installs extends Notifier<Map<DependencyId, InstallState>> {
  final _runs = <DependencyId, _Run>{};

  @override
  Map<DependencyId, InstallState> build() {
    ref.onDispose(() {
      for (final r in _runs.values) {
        r.cancelled = true;
        r.sub?.cancel();
      }
    });
    return const {};
  }

  InstallState of(DependencyId id) => state[id] ?? const InstallState.idle();

  void _set(DependencyId id, InstallState s) => state = {...state, id: s};

  /// Downloads whatever [id] is missing (its prerequisites first). Does nothing
  /// while that is already running or when there is nothing to fetch. Completes
  /// when it has finished, failed or been cancelled.
  Future<void> start(DependencyId id) async {
    if (of(id).isRunning) return;
    final log = ref.read(consoleLogProvider);
    final run = _runs[id] = _Run();

    final List<DependencyId> plan;
    try {
      plan = await missingFor(
        id,
        ref.read(dependencyProbeProvider),
        os: ref.read(dependencyTargetOsProvider),
      );
    } catch (e) {
      _set(id, InstallState.failed('$e'));
      return;
    }
    if (plan.isEmpty) return;

    for (final step in plan) {
      if (run.cancelled) return;
      _set(id, InstallState.running(
          const DownloadProgress(phase: DownloadPhase.connecting), step));

      final done = run.stepDone = Completer<void>();
      var failed = false;
      run.sub = ref.read(dependencyInstallerProvider).install(step).listen(
        (tick) {
          if (tick.phase == DownloadPhase.done) return;
          _set(id, InstallState.running(tick, step));
        },
        onError: (Object e) {
          failed = true;
          log.warning('Download of ${kManifest[step]!.spec.title} failed: $e');
          _set(id, InstallState.failed(_readable(e)));
          if (!done.isCompleted) done.complete();
        },
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
        cancelOnError: true,
      );
      await done.future;
      if (failed || run.cancelled) return;
      log.info('Installed ${kManifest[step]!.spec.title}');
    }

    _set(id, const InstallState.idle());
    _refreshAfter(plan.toSet()..add(id));
  }

  /// Stops a running download (see [InstallState.canCancel]).
  void cancel(DependencyId id) {
    if (!of(id).canCancel) return;
    final run = _runs[id];
    run?.cancelled = true;
    run?.sub?.cancel();
    if (!(run?.stepDone?.isCompleted ?? true)) run!.stepDone!.complete();
    _set(id, const InstallState.idle());
    ref.read(consoleLogProvider).info('Download cancelled');
  }

  /// Dismisses a failure message.
  void clearError(DependencyId id) {
    if (of(id).status == InstallStatus.failed) {
      _set(id, const InstallState.idle());
    }
  }

  /// The files are on disk now: re-check what depends on them, so options turn
  /// ready and the engine that was waiting for them starts, without a restart.
  void _refreshAfter(Set<DependencyId> ids) {
    // Every option's state, not just the ones installed: fetching a whisper
    // model also brings the program the other whisper models needed.
    for (final id in DependencyId.values) {
      ref.invalidate(missingDependenciesProvider(id));
    }
    if (ids.contains(DependencyId.kokoroVoices) ||
        ids.contains(DependencyId.qwenVoice) ||
        ids.contains(DependencyId.qwenEngine)) {
      ref.invalidate(ttsCapabilitiesProvider);
      ref.invalidate(voiceOptionsProvider);
    }
    if (ids.any(_isSpeechRecognition)) {
      ref.invalidate(whisperServerManagerProvider);
      ref.invalidate(speechEngineBootProvider);
      ref.invalidate(speechTranscriberProvider);
    }
    if (ids.contains(DependencyId.embeddingModel)) {
      ref.invalidate(textEmbedderProvider);
    }
    if (ids.contains(DependencyId.llamaBinary) ||
        ids.contains(DependencyId.loreModelFast) ||
        ids.contains(DependencyId.loreModelQuality)) {
      ref.invalidate(llmFilesInstalledProvider);
      ref.invalidate(llamaServerManagerProvider);
    }
  }

  static bool _isSpeechRecognition(DependencyId id) => switch (id) {
        DependencyId.whisperBinary ||
        DependencyId.whisperModelFast ||
        DependencyId.whisperModelStandard ||
        DependencyId.whisperModelAccurate ||
        DependencyId.sherpaMoonshine ||
        DependencyId.sherpaTransducer =>
          true,
        _ => false,
      };

  static String _readable(Object e) => e
      .toString()
      .replaceFirst('Bad state: ', '')
      .replaceFirst('HttpException: ', '');
}
