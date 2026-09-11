import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/logging/console_log.dart';
import '../../../domain/entities/voice_intent.dart';
import '../../domain/intent_catalog.dart';
import '../../../domain/intent_engine.dart' show kOllamaIntentModel;
import '../../../domain/repositories/intent_parser.dart';

/// Layer 2 primary: local Ollama chat completion constrained to JSON (ADR-02).
///
/// Uses `/api/chat` with `format: "json"` and `temperature: 0` so the 1B–1.5B
/// model behaves as a pure extractor. Any transport/parse failure returns
/// [VoiceIntent.none] — the caller decides whether to fall back.
class OllamaIntentParser implements IntentParser {
  OllamaIntentParser({
    required this.systemPrompt,
    this.model = kOllamaIntentModel,
    this.baseUrl = 'http://127.0.0.1:11434',
    // A warm qwen2.5:1.5b answers a one-line JSON extraction in well under a
    // second; this only bounds a hung / cold call so it can't wedge the command
    // pipeline (the caller falls back to the fuzzy/phonetic parser on timeout).
    this.timeout = const Duration(milliseconds: 1500),
    // Off the hot path: the first call pays a 2–5s VRAM load. Give it room.
    this.warmupTimeout = const Duration(seconds: 30),
    this.log,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String systemPrompt;
  final String model;
  final String baseUrl;
  final Duration timeout;
  final Duration warmupTimeout;
  final ConsoleLog? log;
  final http.Client _client;

  /// Loads the model into memory so the first real command isn't a cold start.
  /// Returns whether Ollama answered 200. Never throws.
  Future<bool> warmUp() async {
    try {
      final res = await _client
          .post(
            Uri.parse('$baseUrl/api/chat'),
            headers: const {'content-type': 'application/json'},
            body: jsonEncode(<String, Object?>{
              'model': model,
              'stream': false,
              'keep_alive': '10m',
              'options': <String, Object?>{'num_predict': 1},
              'messages': const [
                {'role': 'user', 'content': 'ok'},
              ],
            }),
          )
          .timeout(warmupTimeout);
      return res.statusCode == 200;
    } catch (e) {
      log?.warning('Ollama warm-up failed: $e');
      return false;
    }
  }

  @override
  Future<VoiceIntent> parse(String transcript) async {
    final body = jsonEncode(<String, Object?>{
      'model': model,
      'stream': false,
      'format': 'json',
      'keep_alive': '10m',
      'options': <String, Object?>{'temperature': 0, 'num_predict': 48},
      'messages': <Object?>[
        {'role': 'system', 'content': systemPrompt},
        {'role': 'user', 'content': transcript},
      ],
    });

    try {
      final res = await _client
          .post(
            Uri.parse('$baseUrl/api/chat'),
            headers: const {'content-type': 'application/json'},
            body: body,
          )
          .timeout(timeout);

      if (res.statusCode != 200) {
        log?.warning('Ollama /api/chat -> HTTP ${res.statusCode}');
        return VoiceIntent.none.copyWith(sourceText: transcript);
      }

      final envelope = jsonDecode(res.body) as Map<String, dynamic>;
      final content =
          (envelope['message'] as Map<String, dynamic>?)?['content'] as String?;
      if (content == null || content.trim().isEmpty) {
        return VoiceIntent.none.copyWith(sourceText: transcript);
      }

      return _decode(content, transcript);
    } catch (e) {
      log?.warning('Ollama parse failed: $e');
      return VoiceIntent.none.copyWith(sourceText: transcript);
    }
  }

  VoiceIntent _decode(String content, String transcript) {
    final Map<String, dynamic> json;
    try {
      json = jsonDecode(content) as Map<String, dynamic>;
    } catch (_) {
      log?.warning('Ollama returned non-JSON content');
      return VoiceIntent.none.copyWith(sourceText: transcript);
    }

    final action = (json['action'] ?? json['intent'] ?? '').toString().trim();
    if (action.isEmpty || !kIntentByAction.containsKey(action)) {
      log?.warning('Ollama produced unknown action "$action"');
      return VoiceIntent.none.copyWith(sourceText: transcript);
    }

    final rawConfidence = json['confidence'];
    final confidence = switch (rawConfidence) {
      final num n => n.toDouble().clamp(0.0, 1.0),
      final String s => (double.tryParse(s) ?? 0.0).clamp(0.0, 1.0),
      _ => 0.7,
    };

    return VoiceIntent(
      action: action,
      target: (json['target'] as String?)?.trim().isEmpty ?? true
          ? null
          : (json['target'] as String).trim(),
      params: (json['params'] as Map<String, dynamic>?) ?? const {},
      confidence: confidence.toDouble(),
      sourceText: transcript,
    );
  }

  void dispose() => _client.close();
}
