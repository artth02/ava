import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../audio/kokoro_synth.dart' show KokoroModelFiles;
import '../../domain/entities/tts_voice.dart';
import '../audio/qwen_files.dart';
import '../audio/stt_model.dart';
import '../audio/whisper_model.dart';
import '../ml/text_embedder.dart' show OnnxTextEmbedder;
import 'artifact_manifest.dart';
import 'dependency.dart';

/// Whether one downloadable piece is on this machine, judged the way the code
/// that *uses* it looks for it (so a model dropped in by hand counts too).
abstract interface class DependencyProbe {
  Future<bool> isInstalled(DependencyId id);
}

/// The download behind a speech model choice.
DependencyId sttDependency(SttModel model) => switch (model) {
      SttModel.whisperFast => DependencyId.whisperModelFast,
      SttModel.whisperStandard => DependencyId.whisperModelStandard,
      SttModel.whisperAccurate => DependencyId.whisperModelAccurate,
      SttModel.sherpaMoonshine => DependencyId.sherpaMoonshine,
      SttModel.sherpaTransducer => DependencyId.sherpaTransducer,
    };

/// The download behind a reply voice: Kokoro's model pack, or the Qwen
/// voice's models (which also bring the program, see [missingFor]).
DependencyId ttsDependency(TtsVoice voice) => switch (voice.engine) {
      TtsEngine.kokoro => DependencyId.kokoroVoices,
      TtsEngine.qwen => DependencyId.qwenVoice,
    };

/// The current OS as the manifest names it.
TargetOs currentTargetOs() => Platform.isWindows
    ? TargetOs.windows
    : Platform.isMacOS
        ? TargetOs.macos
        : TargetOs.linux;

/// Which pieces must be present for [id] to work, in the order to fetch them,
/// and which of those are still missing. A whisper.cpp model is useless without
/// the whisper.cpp program, so choosing one that is missing also brings the
/// program when this OS has a download for it. Empty = nothing to download.
Future<List<DependencyId>> missingFor(
  DependencyId id,
  DependencyProbe probe, {
  TargetOs? os,
}) async {
  final target = os ?? currentTargetOs();
  final needs = <DependencyId>[
    if (_needsWhisperProgram(id) &&
        kManifest[DependencyId.whisperBinary]!.platforms.contains(target))
      DependencyId.whisperBinary,
    if (id == DependencyId.qwenVoice &&
        kManifest[DependencyId.qwenEngine]!.platforms.contains(target))
      DependencyId.qwenEngine,
    if (_needsLlamaProgram(id) &&
        kManifest[DependencyId.llamaBinary]!.platforms.contains(target))
      DependencyId.llamaBinary,
    id,
  ];
  return [
    for (final d in needs)
      if (!await probe.isInstalled(d)) d,
  ];
}

bool _needsWhisperProgram(DependencyId id) =>
    id == DependencyId.whisperModelFast ||
    id == DependencyId.whisperModelStandard ||
    id == DependencyId.whisperModelAccurate;

bool _needsLlamaProgram(DependencyId id) =>
    id == DependencyId.loreModelFast || id == DependencyId.loreModelQuality;

class DiskDependencyProbe implements DependencyProbe {
  /// The `*Dirs` overrides replace the folders searched (tests); by default each
  /// resolver looks where the app itself does.
  DiskDependencyProbe({
    Future<String> Function()? appSupportDir,
    this.whisperModelDirs,
    this.whisperBinaryDirs,
    this.sherpaDirs,
  }) : _appSupport = appSupportDir ?? _defaultAppSupport;

  final Future<String> Function() _appSupport;
  final List<String>? whisperModelDirs;
  final List<String>? whisperBinaryDirs;
  final List<String>? sherpaDirs;

  static Future<String> _defaultAppSupport() async =>
      (await getApplicationSupportDirectory()).path;

  @override
  Future<bool> isInstalled(DependencyId id) async {
    switch (id) {
      case DependencyId.whisperModelFast:
        return whisperModelInstalled(WhisperModelPref.fast,
            dirs: whisperModelDirs);
      case DependencyId.whisperModelStandard:
        return whisperModelInstalled(WhisperModelPref.standard,
            dirs: whisperModelDirs);
      case DependencyId.whisperModelAccurate:
        return whisperModelInstalled(WhisperModelPref.accurate,
            dirs: whisperModelDirs);
      case DependencyId.whisperBinary:
        return await resolveWhisperBinary('whisper-server',
                binDirs: whisperBinaryDirs) !=
            null;
      case DependencyId.sherpaMoonshine:
        return await resolveSherpaDir(SttModel.sherpaMoonshine,
                dirs: sherpaDirs) !=
            null;
      case DependencyId.sherpaTransducer:
        return await resolveSherpaDir(SttModel.sherpaTransducer,
                dirs: sherpaDirs) !=
            null;
      case DependencyId.kokoroVoices:
        return KokoroModelFiles.locate(p.join(await _appSupport(), 'kokoro')) !=
            null;
      // Whichever weights file the embedder reads (`model_quantized.onnx`,
      // or an older install's `model.onnx`).
      case DependencyId.embeddingModel:
        return OnnxTextEmbedder.isInstalled(await _appSupport());
      case DependencyId.qwenEngine:
        return QwenFiles.locateServer(await _appSupport()) != null;
      case DependencyId.qwenVoice:
        return QwenFiles.locateModels(await _appSupport()) != null;
      case DependencyId.llamaBinary:
      case DependencyId.loreModelFast:
      case DependencyId.loreModelQuality:
        return _presentInInstallDir(id);
    }
  }

  /// Everything the manifest lists for [id] (bar the optional files) is in its
  /// install folder; for an archive, the folder is there and not empty.
  Future<bool> _presentInInstallDir(DependencyId id) async {
    final entry = kManifest[id]!;
    final dir = Directory(p.join(await _appSupport(), entry.installSubdir));
    if (!dir.existsSync()) return false;
    if (entry.kind != InstallKind.looseFiles) return dir.listSync().isNotEmpty;
    return entry
        .artifactsFor(currentTargetOs())
        .where((a) => !a.optional)
        .every((a) => File(p.join(dir.path, a.destName)).existsSync());
  }
}
