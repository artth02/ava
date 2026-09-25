/// A minimal OpenAI-shaped chat-completion client, talking to a local
/// `llama-server` (`llama.cpp`'s `--jinja` HTTP server). Generic — no lore or
/// intent concepts belong here, only the wire protocol.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class ChatMessage {
  const ChatMessage({required this.role, required this.content});

  /// `system` | `user` | `assistant`.
  final String role;
  final String content;

  Map<String, dynamic> toJson() => {'role': role, 'content': content};
}

/// llama.cpp's `response_format: {type: "json_schema", json_schema: {...}}` —
/// grammar-constrained decoding, guarantees valid JSON *shape*, never truth.
class JsonSchemaFormat {
  const JsonSchemaFormat({required this.name, required this.schema});

  final String name;
  final Map<String, dynamic> schema;

  Map<String, dynamic> toJson() => {
        'type': 'json_schema',
        'json_schema': {'name': name, 'strict': true, 'schema': schema},
      };
}

class ChatCompletionRequest {
  const ChatCompletionRequest({
    required this.messages,
    this.temperature = 0.7,
    this.topP = 0.9,
    this.maxTokens = 120,
    this.stop = const [],
    this.responseFormat,
    this.cachePrompt = true,
    this.chatTemplateKwargs = const {'enable_thinking': false},
    this.seed,
  });

  final List<ChatMessage> messages;
  final double temperature;
  final double topP;
  final int maxTokens;
  final List<String> stop;
  final JsonSchemaFormat? responseFormat;

  /// llama.cpp extra: reuses the KV cache across requests that share a
  /// prefix — the system prompt is kept byte-identical build to build so this
  /// actually hits (`LorePromptBuilder.kSystemPromptTemplate`).
  final bool cachePrompt;

  /// llama.cpp extra, passed straight to the Jinja chat template. Qwen3's
  /// template branches its "thinking" preamble on this.
  final Map<String, dynamic> chatTemplateKwargs;

  /// Per-turn determinism knob (`docs/lore-rag-plan.md` — `turnSeed`).
  final int? seed;

  Map<String, dynamic> toJson() => {
        'messages': [for (final m in messages) m.toJson()],
        'temperature': temperature,
        'top_p': topP,
        'max_tokens': maxTokens,
        if (stop.isNotEmpty) 'stop': stop,
        if (responseFormat != null) 'response_format': responseFormat!.toJson(),
        'cache_prompt': cachePrompt,
        'chat_template_kwargs': chatTemplateKwargs,
        if (seed != null) 'seed': seed,
      };
}

enum ChatCompletionError { notReady, transport, timeout, httpStatus, malformed }

sealed class ChatCompletionResult {
  const ChatCompletionResult();
}

class Success extends ChatCompletionResult {
  const Success({
    required this.content,
    this.promptTokens,
    this.completionTokens,
    required this.elapsed,
  });

  final String content;
  final int? promptTokens;
  final int? completionTokens;
  final Duration elapsed;
}

class Failure extends ChatCompletionResult {
  const Failure(this.error, this.detail);

  final ChatCompletionError error;
  final String detail;
}

abstract interface class Llm {
  Future<ChatCompletionResult> complete(ChatCompletionRequest request);
}

/// A leading empty `<think></think>` (Qwen3's thinking preamble, even with
/// `enable_thinking: false` some builds still emit the empty tag pair) —
/// stripped defensively so callers never have to special-case it.
final _leadingEmptyThink = RegExp(r'^\s*<think>\s*</think>\s*', dotAll: true);

class ChatCompletionClient implements Llm {
  ChatCompletionClient({
    required this.endpoint,
    http.Client? client,
    this.timeout = const Duration(seconds: 25),
  }) : _client = client ?? http.Client();

  /// The server's `/v1/chat/completions` (or `/chat/completions`) URI.
  final Uri endpoint;
  final Duration timeout;
  final http.Client _client;

  @override
  Future<ChatCompletionResult> complete(ChatCompletionRequest request) async {
    final sw = Stopwatch()..start();
    http.Response res;
    try {
      res = await _client
          .post(
            endpoint,
            headers: const {'content-type': 'application/json'},
            body: jsonEncode(request.toJson()),
          )
          .timeout(timeout);
    } on TimeoutException {
      return const Failure(ChatCompletionError.timeout, 'request timed out');
    } catch (e) {
      return Failure(ChatCompletionError.transport, '$e');
    }
    sw.stop();

    if (res.statusCode == 503) {
      return const Failure(ChatCompletionError.notReady, 'server still loading (503)');
    }
    if (res.statusCode != 200) {
      return Failure(ChatCompletionError.httpStatus,
          'HTTP ${res.statusCode}: ${res.body}');
    }

    final Map<String, dynamic> json;
    try {
      json = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (e) {
      return Failure(ChatCompletionError.malformed, 'not JSON: $e');
    }

    final choices = json['choices'];
    if (choices is! List || choices.isEmpty) {
      return const Failure(ChatCompletionError.malformed, 'no choices in response');
    }
    final message = (choices.first as Map)['message'];
    final content = message is Map ? message['content'] : null;
    if (content is! String) {
      return const Failure(
          ChatCompletionError.malformed, 'choices[0].message.content missing');
    }

    final usage = json['usage'];
    final promptTokens =
        usage is Map ? (usage['prompt_tokens'] as num?)?.toInt() : null;
    final completionTokens =
        usage is Map ? (usage['completion_tokens'] as num?)?.toInt() : null;

    return Success(
      content: content.replaceFirst(_leadingEmptyThink, ''),
      promptTokens: promptTokens,
      completionTokens: completionTokens,
      elapsed: sw.elapsed,
    );
  }

  void dispose() => _client.close();
}

/// Scripted [Llm] for tests — pops one result per call from [queue] and
/// records every [ChatCompletionRequest] it was asked to run.
class FakeLlm implements Llm {
  FakeLlm({required List<ChatCompletionResult> queue}) : _queue = [...queue];

  final List<ChatCompletionResult> _queue;
  final List<ChatCompletionRequest> requests = [];

  @override
  Future<ChatCompletionResult> complete(ChatCompletionRequest request) async {
    requests.add(request);
    if (_queue.isEmpty) {
      return const Failure(ChatCompletionError.transport, 'FakeLlm queue exhausted');
    }
    return _queue.removeAt(0);
  }
}
