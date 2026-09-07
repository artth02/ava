import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../logging/console_log.dart';
import 'pcm.dart';
import 'speech_transcriber.dart';
import 'whisper_model.dart';
import 'whisper_server_manager.dart';

/// [SpeechTranscriber] that talks to a resident [WhisperServerManager] over
/// HTTP — one `multipart POST /inference` per utterance, model already loaded.
class WhisperServerTranscriber implements SpeechTranscriber {
  WhisperServerTranscriber({
    required this.manager,
    this.log,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final WhisperServerManager manager;
  final ConsoleLog? log;
  final http.Client _client;

  @override
  Future<bool> isReady() async => manager.isReady;

  @override
  Future<String> describe() async =>
      'whisper-server :${manager.inferenceUri.port}';

  @override
  Future<String> transcribe(
    Uint8List pcm16, {
    required String language,
  }) async {
    if (!manager.isReady) return '';
    try {
      final req = http.MultipartRequest('POST', manager.inferenceUri)
        ..fields['response_format'] = 'text'
        ..fields['language'] = language
        ..fields['temperature'] = '0'
        ..files.add(http.MultipartFile.fromBytes(
          'file',
          pcm16ToWav(pcm16),
          filename: 'utt.wav',
        ));

      final streamed = await _client
          .send(req)
          .timeout(const Duration(seconds: 20));
      final res = await http.Response.fromStream(streamed);

      if (res.statusCode != 200) {
        log?.warning('whisper-server HTTP ${res.statusCode}: ${res.body}');
        return '';
      }
      return cleanWhisperText(res.body);
    } catch (e) {
      log?.warning('whisper-server request failed: $e');
      return '';
    }
  }

  void dispose() => _client.close();
}
