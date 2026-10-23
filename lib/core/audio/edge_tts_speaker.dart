import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:crypto/crypto.dart';

import '../../domain/entities/tts_voice.dart';
import '../../domain/tts_voice_catalog.dart';
import '../logging/console_log.dart';
import 'tts_speaker.dart';

/// Microsoft Edge "read aloud" online neural TTS over WebSocket (ADR-04).
///
/// Undocumented endpoint — treated as best-effort: any protocol/network failure
/// logs and returns silently. Voices come from the static catalogue; playback
/// is an in-memory MP3 through `audioplayers`.
class EdgeTtsSpeaker implements TtsSpeaker {
  EdgeTtsSpeaker({this.log, AudioPlayer? player}) : _injectedPlayer = player;

  final ConsoleLog? log;
  final AudioPlayer? _injectedPlayer;
  AudioPlayer? _lazyPlayer;

  // Created on first use — constructing an AudioPlayer touches a plugin channel.
  AudioPlayer get _player => _injectedPlayer ?? (_lazyPlayer ??= AudioPlayer());

  static const _token = '6A5AA1D4EAFF4E9FB37E23D68491D6F4';
  static const _wss =
      'wss://speech.platform.bing.com/consumer/speech/synthesize/'
      'readaloud/edge/v1?TrustedClientToken=$_token';
  static const _gecVersion = '1-130.0.2849.68';
  static const _outputFormat = 'audio-24khz-48kbitrate-mono-mp3';

  @override
  TtsEngine get engine => TtsEngine.edge;

  @override
  Future<bool> isAvailable() async {
    try {
      final r = await InternetAddress.lookup('speech.platform.bing.com')
          .timeout(const Duration(seconds: 2));
      return r.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<TtsVoice>> voicesFor(String languageTag) async => [
        for (final v in kTtsVoiceCatalog)
          if (v.engine == TtsEngine.edge && sameLanguage(v.languageTag, languageTag))
            v,
      ];

  @override
  Future<void> speak(
    String text, {
    required String voiceId,
    required String languageTag,
    required double volume,
    double speed = 1.0,
    double pitch = 0.0,
    void Function()? onStart,
  }) async {
    final gen = _stopGen;
    Uint8List audio;
    try {
      audio = await _synthesize(text, voiceId, languageTag)
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      log?.warning('Edge TTS synth failed: $e');
      return;
    }
    if (audio.isEmpty) {
      log?.warning('Edge TTS returned no audio');
      return;
    }
    if (gen != _stopGen) return; // stopped while fetching
    final stopped = _stopSignal = Completer<void>();
    try {
      await _player.stop();
      await _player.play(
        BytesSource(audio, mimeType: 'audio/mpeg'),
        volume: volume.clamp(0.0, 1.0),
      );
      if (stopped.isCompleted) {
        await _player.stop(); // [stop] landed while the player was starting
        return;
      }
      onStart?.call();
      // `onPlayerComplete` never fires for a stopped player: [stop] ends the
      // wait.
      await Future.any([_player.onPlayerComplete.first, stopped.future])
          .timeout(const Duration(seconds: 20), onTimeout: () {});
    } catch (e) {
      log?.warning('Edge TTS playback failed: $e');
    }
  }

  /// Bumped by [stop]: a [speak] that started before it plays nothing.
  int _stopGen = 0;
  Completer<void>? _stopSignal;

  @override
  Future<void> stop() async {
    _stopGen++;
    final signal = _stopSignal;
    if (signal != null && !signal.isCompleted) signal.complete();
    try {
      await (_injectedPlayer ?? _lazyPlayer)?.stop();
    } catch (_) {}
  }

  @override
  Future<void> setVolume(double volume) async {
    try {
      await (_injectedPlayer ?? _lazyPlayer)?.setVolume(volume.clamp(0.0, 1.0));
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    try {
      await (_injectedPlayer ?? _lazyPlayer)?.dispose();
    } catch (_) {}
  }

  // --- protocol ------------------------------------------------------------

  Future<Uint8List> _synthesize(
    String text,
    String voiceId,
    String languageTag,
  ) async {
    final ws = await WebSocket.connect(
      '$_wss&Sec-MS-GEC=${_gecToken()}&Sec-MS-GEC-Version=$_gecVersion',
      headers: {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
                '(KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36 Edg/130.0.0.0',
        'Origin':
            'chrome-extension://jdiccldimpahdjlnlkhjbpflljcimbnk',
      },
    ).timeout(const Duration(seconds: 8));

    final audio = BytesBuilder(copy: false);
    final done = Completer<void>();
    final ts = DateTime.now().toUtc().toString();

    ws.add(
      'X-Timestamp:$ts\r\nContent-Type:application/json; charset=utf-8\r\n'
      'Path:speech.config\r\n\r\n'
      '{"context":{"synthesis":{"audio":{"metadataoptions":'
      '{"sentenceBoundaryEnabled":"false","wordBoundaryEnabled":"false"},'
      '"outputFormat":"$_outputFormat"}}}}',
    );

    final ssml = "<speak version='1.0' xml:lang='$languageTag'>"
        "<voice name='$voiceId'>${_escape(text)}</voice></speak>";
    ws.add(
      'X-RequestId:${_requestId()}\r\nContent-Type:application/ssml+xml\r\n'
      'X-Timestamp:$ts\r\nPath:ssml\r\n\r\n$ssml',
    );

    ws.listen(
      (Object? frame) {
        if (frame is String) {
          if (frame.contains('Path:turn.end') && !done.isCompleted) {
            done.complete();
          }
        } else if (frame is List<int>) {
          final bytes = Uint8List.fromList(frame);
          if (bytes.length < 2) return;
          final headerLen = (bytes[0] << 8) | bytes[1];
          final start = 2 + headerLen;
          if (start < bytes.length) {
            audio.add(Uint8List.sublistView(bytes, start));
          }
        }
      },
      onError: (Object e) => done.isCompleted ? null : done.completeError(e),
      onDone: () => done.isCompleted ? null : done.complete(),
      cancelOnError: true,
    );

    try {
      await done.future;
    } finally {
      await ws.close();
    }
    return audio.toBytes();
  }

  /// `Sec-MS-GEC`: SHA-256 of (Windows-epoch ticks rounded to 5 min) + token.
  String _gecToken() {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    var ticks = (nowMs + 11644473600000) * 10000;
    ticks -= ticks % (3000000000 * 100); // floor to 300 s
    final digest = sha256.convert(utf8.encode('$ticks$_token'));
    return digest.toString().toUpperCase();
  }

  String _requestId() {
    final now = DateTime.now().microsecondsSinceEpoch;
    return now.toRadixString(16).padLeft(32, '0').substring(0, 32);
  }

  String _escape(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll("'", '&apos;')
      .replaceAll('"', '&quot;');
}
