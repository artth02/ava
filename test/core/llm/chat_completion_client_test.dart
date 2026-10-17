import 'dart:convert';

import 'package:ava/core/llm/chat_completion_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

ChatCompletionRequest _request({JsonSchemaFormat? responseFormat}) =>
    ChatCompletionRequest(
      messages: const [
        ChatMessage(role: 'system', content: 'sys'),
        ChatMessage(role: 'user', content: 'hi'),
      ],
      responseFormat: responseFormat,
      seed: 7,
    );

void main() {
  test('the request body carries schema, kwargs, cache_prompt, seed', () async {
    Map<String, dynamic>? captured;
    final client = ChatCompletionClient(
      endpoint: Uri.parse('http://127.0.0.1:8178/v1/chat/completions'),
      client: MockClient((req) async {
        captured = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': '{"answer":"ok"}'}
                },
              ],
            }),
            200);
      }),
    );

    final schema = JsonSchemaFormat(name: 'lore_reply', schema: const {'type': 'object'});
    await client.complete(_request(responseFormat: schema));

    expect(captured!['cache_prompt'], isTrue);
    expect(captured!['chat_template_kwargs'], {'enable_thinking': false});
    expect(captured!['seed'], 7);
    expect(captured!['response_format']['type'], 'json_schema');
    expect(captured!['response_format']['json_schema']['name'], 'lore_reply');
    expect(captured!['response_format']['json_schema']['strict'], isTrue);
    expect(captured!['messages'], [
      {'role': 'system', 'content': 'sys'},
      {'role': 'user', 'content': 'hi'},
    ]);
  });

  test('parses choices[0].message.content and usage tokens', () async {
    final client = ChatCompletionClient(
      endpoint: Uri.parse('http://127.0.0.1:8178/v1/chat/completions'),
      client: MockClient((req) async => http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': 'hello there'}
                },
              ],
              'usage': {'prompt_tokens': 42, 'completion_tokens': 8},
            }),
            200,
          )),
    );

    final result = await client.complete(_request());

    expect(result, isA<Success>());
    final ok = result as Success;
    expect(ok.content, 'hello there');
    expect(ok.promptTokens, 42);
    expect(ok.completionTokens, 8);
    expect(ok.timings, isNull, reason: 'no timings block, no timings');
  });

  test("parses llama-server's timings block", () async {
    final client = ChatCompletionClient(
      endpoint: Uri.parse('http://127.0.0.1:8178/v1/chat/completions'),
      client: MockClient((req) async => http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': 'hello there'}
                },
              ],
              'timings': {
                'cache_n': 287,
                'prompt_n': 57,
                'prompt_ms': 396.6,
                'predicted_n': 39,
                'predicted_ms': 368.9,
              },
            }),
            200,
          )),
    );

    final t = (await client.complete(_request()) as Success).timings!;

    expect((t.cachedTokens, t.promptTokens, t.generatedTokens), (287, 57, 39));
    expect(t.describe(), '57 prompt tok (287 cached) / 397 ms · 39 tok / 369 ms');
    expect(LlmTimings.fromJson({'prompt_n': 1}), isNull, reason: 'a partial block is no timings');
  });

  test('strips a leading empty <think></think>', () async {
    final client = ChatCompletionClient(
      endpoint: Uri.parse('http://127.0.0.1:8178/v1/chat/completions'),
      client: MockClient((req) async => http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': '<think>\n\n</think>\n\nreal answer'}
                },
              ],
            }),
            200,
          )),
    );

    final result = await client.complete(_request()) as Success;
    expect(result.content, 'real answer');
  });

  test('503 while the model is still loading maps to notReady', () async {
    final client = ChatCompletionClient(
      endpoint: Uri.parse('http://127.0.0.1:8178/v1/chat/completions'),
      client: MockClient((req) async => http.Response('loading', 503)),
    );

    final result = await client.complete(_request());
    expect(result, isA<Failure>());
    expect((result as Failure).error, ChatCompletionError.notReady);
  });

  test('a non-200/503 status maps to httpStatus', () async {
    final client = ChatCompletionClient(
      endpoint: Uri.parse('http://127.0.0.1:8178/v1/chat/completions'),
      client: MockClient((req) async => http.Response('server error', 500)),
    );

    final result = await client.complete(_request());
    expect((result as Failure).error, ChatCompletionError.httpStatus);
  });

  test('unparsable JSON maps to malformed', () async {
    final client = ChatCompletionClient(
      endpoint: Uri.parse('http://127.0.0.1:8178/v1/chat/completions'),
      client: MockClient((req) async => http.Response('not json at all', 200)),
    );

    final result = await client.complete(_request());
    expect((result as Failure).error, ChatCompletionError.malformed);
  });

  test('a response with no choices maps to malformed', () async {
    final client = ChatCompletionClient(
      endpoint: Uri.parse('http://127.0.0.1:8178/v1/chat/completions'),
      client: MockClient((req) async => http.Response(jsonEncode({'choices': []}), 200)),
    );

    final result = await client.complete(_request());
    expect((result as Failure).error, ChatCompletionError.malformed);
  });

  test('a transport exception maps to transport', () async {
    final client = ChatCompletionClient(
      endpoint: Uri.parse('http://127.0.0.1:8178/v1/chat/completions'),
      client: MockClient((req) async => throw Exception('connection refused')),
    );

    final result = await client.complete(_request());
    expect((result as Failure).error, ChatCompletionError.transport);
  });

  test('FakeLlm pops one queued result per call and records requests', () async {
    final fake = FakeLlm(queue: [
      const Success(content: 'first', elapsed: Duration.zero),
      const Failure(ChatCompletionError.transport, 'boom'),
    ]);

    final first = await fake.complete(_request());
    final second = await fake.complete(_request());

    expect((first as Success).content, 'first');
    expect((second as Failure).error, ChatCompletionError.transport);
    expect(fake.requests, hasLength(2));
  });
}
