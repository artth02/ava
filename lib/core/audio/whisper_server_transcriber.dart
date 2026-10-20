import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../logging/console_log.dart';
import 'pcm.dart';
import 'speech_transcriber.dart';
import 'whisper_model.dart';
import 'whisper_server_manager.dart';

// Whisper's `<|nospeech|>` probability fires high even on clean speech
// (especially short / non-English clips), so it is only trusted when the decode
// was *also* unsure — matching openai-whisper's own logic: a segment counts as
// silence only when `no_speech_prob` is high AND `avg_logprob` is low.
const double _kNoSpeechCutoff = 0.6;
const double _kLogProbFloor = -1.0;

/// Pull `text` from a whisper.cpp `verbose_json` body and drop it only when the
/// model's confidence signals *agree* it was noise. Falls back to plain-text
/// filtering when [body] isn't the JSON we expect (older server / `text`).
String parseWhisperResponse(String body, {ConsoleLog? log}) {
  Map<String, dynamic>? json;
  try {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) json = decoded;
  } catch (_) {/* not json */}

  if (json == null) return filterWhisperText(body);

  final raw = ((json['text'] as String?) ?? '').trim();
  final text = filterWhisperText(raw);
  if (text.isEmpty) {
    if (raw.isNotEmpty) log?.info('STT: filtered out "$raw" (noise/hallucination)');
    return '';
  }

  final segments = (json['segments'] as List?) ?? const [];
  if (segments.isEmpty) return text;

  // A clip is noise only if *every* segment looks like noise.
  final allNoise = segments.whereType<Map>().every((s) {
    final ns = (s['no_speech_prob'] as num?)?.toDouble() ?? 0.0;
    final lp = (s['avg_logprob'] as num?)?.toDouble() ?? 0.0;
    return ns > _kNoSpeechCutoff && lp < _kLogProbFloor;
  });
  if (allNoise) {
    log?.info('STT: dropped "$text" — Whisper scored it as non-speech');
    return '';
  }
  return text;
}

/// One `POST /inference` for [pcm16] (16 kHz mono): English, greedy at
/// temperature 0, `verbose_json` for [parseWhisperResponse]. [prompt] is
/// whisper's initial prompt: words it should expect (see
/// `buildWhisperPrompt`); empty sends none. The app and the bench build
/// their requests here, so they can't drift.
http.MultipartRequest whisperInferenceRequest(Uri uri, Uint8List pcm16, {String prompt = ''}) {
  final req = http.MultipartRequest('POST', uri)
    ..fields['response_format'] = 'verbose_json'
    ..fields['language'] = 'en'
    ..fields['temperature'] = '0'
    ..files.add(http.MultipartFile.fromBytes(
      'file',
      pcm16ToWav(pcm16),
      filename: 'utt.wav',
    ));
  if (prompt.isNotEmpty) req.fields['prompt'] = prompt;
  return req;
}

/// [SpeechTranscriber] that talks to a resident [WhisperServerManager] over
/// HTTP — one `multipart POST /inference` per utterance, model already loaded.
class WhisperServerTranscriber implements SpeechTranscriber {
  WhisperServerTranscriber({
    required this.manager,
    this.log,
    this.prompt = '',
    http.Client? client,
  }) : _client = client ?? http.Client();

  final WhisperServerManager manager;
  final ConsoleLog? log;

  /// Whisper's initial prompt for every utterance: see
  /// [whisperInferenceRequest].
  final String prompt;
  final http.Client _client;

  @override
  Future<bool> isReady() async => manager.isReady;

  @override
  Future<String> describe() async =>
      'whisper-server :${manager.inferenceUri.port}';

  @override
  Future<String> transcribe(Uint8List pcm16) async {
    if (!manager.isReady) return '';
    try {
      final req = whisperInferenceRequest(manager.inferenceUri, pcm16, prompt: prompt);
      final streamed = await _client
          .send(req)
          .timeout(const Duration(seconds: 20));
      final res = await http.Response.fromStream(streamed);

      if (res.statusCode != 200) {
        log?.warning('whisper-server HTTP ${res.statusCode}: ${res.body}');
        return '';
      }
      return parseWhisperResponse(res.body, log: log);
    } catch (e) {
      log?.warning('whisper-server request failed: $e');
      return '';
    }
  }

  void dispose() => _client.close();
}
