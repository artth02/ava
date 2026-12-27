import 'dart:io';

import 'package:path/path.dart' as p;

/// The Base model: Qwen3-TTS 1.7B (Apache 2.0), the one that speaks in a
/// cloned voice. Both files come from `Serveurperso/Qwen3-TTS-GGUF`.
const String kQwenTalkerFile = 'qwen-talker-1.7b-base-Q8_0.gguf';

/// The 12 Hz speech codec the talker needs.
const String kQwenCodecFile = 'qwen-tokenizer-12hz-Q8_0.gguf';

/// The OpenAI-compatible server of `qwentts.cpp` (MIT).
String get kQwenServerExe => Platform.isWindows ? 'tts-server.exe' : 'tts-server';

/// Where the pieces live under the app-support folder: the program in
/// `bin/qwen/`, the two model files in `qwen/`.
const String kQwenEngineSubdir = 'bin/qwen';
const String kQwenModelSubdir = 'qwen';

/// The three files `tts-server` is started with.
class QwenFiles {
  const QwenFiles({
    required this.server,
    required this.talker,
    required this.codec,
  });

  final String server;
  final String talker;
  final String codec;

  /// The program, or null while it is not installed.
  static String? locateServer(String appSupport) {
    final f = File(p.join(appSupport, kQwenEngineSubdir, kQwenServerExe));
    return f.existsSync() ? f.path : null;
  }

  /// Both model files, or null while either is missing.
  static ({String talker, String codec})? locateModels(String appSupport) {
    final talker = File(p.join(appSupport, kQwenModelSubdir, kQwenTalkerFile));
    final codec = File(p.join(appSupport, kQwenModelSubdir, kQwenCodecFile));
    if (!talker.existsSync() || !codec.existsSync()) return null;
    return (talker: talker.path, codec: codec.path);
  }

  /// Everything needed to speak, or null while any piece is missing.
  static QwenFiles? locate(String appSupport) {
    final server = locateServer(appSupport);
    final models = locateModels(appSupport);
    if (server == null || models == null) return null;
    return QwenFiles(server: server, talker: models.talker, codec: models.codec);
  }
}
