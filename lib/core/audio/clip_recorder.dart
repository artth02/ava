import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../logging/console_log.dart';
import 'pcm.dart';

/// Opt-in: saves every utterance the listener heard as a WAV with what the
/// speech engine made of it, so real voice in real conditions (game audio,
/// comms, fans) can be measured by `tool/bench/pipeline_bench.dart`.
///
///     flutter run -d windows --dart-define=AVA_SAVE_CLIPS=reports/real_wavs
///
/// Each clip goes into `manifest.json` in the folder as
/// `{"heard": …, "transcript": …, "action": null, "verified": false}`: fix
/// `transcript` to what was really said, set `action` to the command it meant
/// (or leave null), then `verified` to true. The bench scores verified clips
/// only. Off unless the define is set; never in a release by accident, since
/// it needs the flag at build time.
class ClipRecorder {
  ClipRecorder(this.dir, {this.log});

  /// The recorder `AVA_SAVE_CLIPS` asks for, or null when it isn't set.
  static ClipRecorder? fromEnvironment({ConsoleLog? log}) {
    const path = String.fromEnvironment('AVA_SAVE_CLIPS');
    return path.isEmpty ? null : ClipRecorder(Directory(path), log: log);
  }

  final Directory dir;
  final ConsoleLog? log;

  Future<void> _last = Future<void>.value();

  /// Queues [pcm16] (16 kHz mono) and [heard] to be written; saves run one
  /// at a time and a failure is logged, never thrown into the listener.
  Future<void> save(Uint8List pcm16, String heard) {
    final next = _last.then((_) => _write(pcm16, heard)).catchError((Object e) {
      log?.warning('Clip not saved: $e');
    });
    _last = next;
    return next;
  }

  Future<void> _write(Uint8List pcm16, String heard) async {
    await dir.create(recursive: true);
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp = '${now.year}${two(now.month)}${two(now.day)}-'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}-'
        '${now.millisecond.toString().padLeft(3, '0')}';
    final name = 'clip-$stamp.wav';
    await File('${dir.path}/$name').writeAsBytes(pcm16ToWav(pcm16));

    final manifestFile = File('${dir.path}/manifest.json');
    final manifest = await manifestFile.exists()
        ? jsonDecode(await manifestFile.readAsString()) as Map<String, dynamic>
        : <String, dynamic>{};
    manifest[name] = {
      'heard': heard,
      'transcript': heard,
      'action': null,
      'verified': false,
    };
    await manifestFile.writeAsString(const JsonEncoder.withIndent('  ').convert(manifest));
  }
}
