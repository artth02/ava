import 'dart:async';

import 'package:ava/core/setup/dependency.dart';
import 'package:ava/core/setup/dependency_installer.dart';
import 'package:ava/core/setup/dependency_probe.dart';

/// Answers "installed?" from a set the test controls.
class FakeDependencyProbe implements DependencyProbe {
  FakeDependencyProbe([Set<DependencyId>? installed])
      : installed = {...?installed};

  final Set<DependencyId> installed;

  @override
  Future<bool> isInstalled(DependencyId id) async => installed.contains(id);
}

/// A [DependencyInstaller] the test drives by hand: [install] hands out a stream
/// the test feeds with [tick], ends with [finish] or breaks with [fail].
class FakeDependencyInstaller implements DependencyInstaller {
  FakeDependencyInstaller({this.probe});

  /// When set, [finish] marks the piece installed in it — like the real files
  /// appearing on disk.
  final FakeDependencyProbe? probe;

  final installs = <DependencyId>[]; // in the order install() was called
  StreamController<DownloadProgress>? _controller;
  DependencyId? _current;
  bool cancelled = false;

  @override
  Stream<DownloadProgress> install(DependencyId id) {
    installs.add(id);
    _current = id;
    cancelled = false;
    return (_controller = StreamController<DownloadProgress>(
      onCancel: () => cancelled = true,
    ))
        .stream;
  }

  void tick(DownloadPhase phase, {int received = 0, int? total}) =>
      _controller!.add(
          DownloadProgress(phase: phase, received: received, total: total));

  Future<void> finish() async {
    probe?.installed.add(_current!);
    _controller!.add(const DownloadProgress(phase: DownloadPhase.done));
    await _controller!.close();
  }

  Future<void> fail(Object error) async {
    _controller!.addError(error);
    await _controller!.close();
  }
}
