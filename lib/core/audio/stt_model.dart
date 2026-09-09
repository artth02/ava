import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'whisper_model.dart';

/// Which local engine transcribes speech.
enum SttEngine {
  /// whisper.cpp via the resident `whisper-server` / `whisper-cli` (subprocess).
  whisper,

  /// sherpa-onnx, in-process (FFI). Moonshine or a hotword-biased transducer.
  sherpa,
}

/// The user-selectable speech model, spanning both engines. Persisted by [id].
enum SttModel {
  whisperFast(SttEngine.whisper),
  whisperStandard(SttEngine.whisper),
  whisperAccurate(SttEngine.whisper),

  /// sherpa-onnx Moonshine v2 — fastest raw path, no hotword biasing.
  sherpaMoonshine(SttEngine.sherpa),

  /// sherpa-onnx offline Zipformer transducer — supports hotword biasing so the
  /// decoder favours the command vocabulary.
  sherpaTransducer(SttEngine.sherpa);

  const SttModel(this.engine);

  final SttEngine engine;

  String get id => name;

  static SttModel fromId(String? id) => switch (id) {
        'whisperFast' || 'fast' || 'tiny' => SttModel.whisperFast,
        'whisperAccurate' || 'accurate' || 'small' => SttModel.whisperAccurate,
        'sherpaMoonshine' || 'moonshine' => SttModel.sherpaMoonshine,
        'sherpaTransducer' || 'transducer' => SttModel.sherpaTransducer,
        // 'whisperStandard' / 'standard' / 'base' / 'turbo' / null / unknown
        _ => SttModel.whisperStandard,
      };

  /// The whisper.cpp model tier for the whisper-engine entries.
  WhisperModelPref get whisperPref => switch (this) {
        SttModel.whisperFast => WhisperModelPref.fast,
        SttModel.whisperAccurate => WhisperModelPref.accurate,
        _ => WhisperModelPref.standard,
      };

  /// Sub-directory under `<app-support>/sherpa/` for the sherpa-engine entries.
  String get sherpaSubdir => switch (this) {
        SttModel.sherpaMoonshine => 'moonshine',
        SttModel.sherpaTransducer => 'transducer',
        _ => '',
      };

  bool get supportsHotwords => this == SttModel.sherpaTransducer;
}

/// Directories a sherpa model folder may live in, most-preferred first.
Future<List<String>> sherpaModelDirs() async => <String>[
      p.join((await getApplicationSupportDirectory()).path, 'sherpa'),
      p.join(File(Platform.resolvedExecutable).parent.path, 'sherpa'),
    ];

/// Absolute path to the model folder for [model], or null when it isn't
/// installed. A folder counts as installed when it holds `tokens.txt`.
/// [dirs] overrides the search roots (tests).
Future<String?> resolveSherpaDir(SttModel model, {List<String>? dirs}) async {
  if (model.engine != SttEngine.sherpa) return null;
  for (final root in dirs ?? await sherpaModelDirs()) {
    final dir = Directory(p.join(root, model.sherpaSubdir));
    if (dir.existsSync() &&
        File(p.join(dir.path, 'tokens.txt')).existsSync()) {
      return dir.path;
    }
  }
  return null;
}

/// First existing file among [candidates] inside [dir], or `''`.
String firstExisting(String dir, List<String> candidates) {
  for (final name in candidates) {
    final f = p.join(dir, name);
    if (File(f).existsSync()) return f;
  }
  return '';
}
