import 'dart:convert';
import 'dart:typed_data';

import 'package:ava/core/audio/whisper_model.dart';
import 'package:ava/core/audio/whisper_server_manager.dart';
import 'package:ava/core/audio/whisper_server_transcriber.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A manager that never spawns anything: just reports whether it is "ready".
class _FakeManager extends WhisperServerManager {
  _FakeManager({required this.ready}) : super(modelPref: WhisperModelPref.fast);

  final bool ready;

  @override
  bool get isReady => ready;
}

String _body({
  required String text,
  double noSpeech = 0.02,
  double logProb = -0.3,
}) =>
    jsonEncode({
      'text': text,
      'segments': [
        {'text': text, 'no_speech_prob': noSpeech, 'avg_logprob': logProb},
      ],
    });

void main() {
  test('keeps a confident transcription', () {
    expect(
      parseWhisperResponse(_body(text: ' ship raise the gear ')),
      'ship raise the gear',
    );
  });

  test('keeps speech even when no_speech_prob is high, if the decode is sure', () {
    // Real case: whisper scores clean short / non-English clips at ~0.86
    // no_speech_prob with a perfectly good avg_logprob.
    expect(
      parseWhisperResponse(
          _body(text: 'nave abrir o trem de pouso', noSpeech: 0.86, logProb: -0.22)),
      'nave abrir o trem de pouso',
    );
  });

  test('drops it only when BOTH signals agree it is noise', () {
    expect(
      parseWhisperResponse(_body(text: 'you', noSpeech: 0.92, logProb: -1.4)),
      '',
    );
  });

  test('a low avg_logprob alone does not discard', () {
    expect(
      parseWhisperResponse(_body(text: 'raise the gear', logProb: -1.6)),
      'raise the gear',
    );
  });

  test('drops a hallucination even at nominal confidence', () {
    expect(parseWhisperResponse(_body(text: 'Thank you.')), '');
  });

  test('falls back to plain-text filtering for a non-JSON body', () {
    expect(parseWhisperResponse('  raise gear  '), 'raise gear');
    expect(parseWhisperResponse('[BLANK_AUDIO]'), '');
  });
  group('WhisperServerTranscriber.transcribe', () {
    final pcm = Uint8List.fromList(List.filled(3200, 7));

    test('posts the utterance as a WAV and returns the cleaned text', () async {
      http.BaseRequest? seen;
      final client = MockClient((req) async {
        seen = req;
        return http.Response(_body(text: 'raise the landing gear'), 200);
      });
      final t = WhisperServerTranscriber(
          manager: _FakeManager(ready: true), client: client);

      expect(await t.transcribe(pcm), 'raise the landing gear');
      expect(seen!.method, 'POST');
      expect(seen!.url.path, '/inference');
      expect(await t.describe(), contains('whisper-server'));
      expect(await t.isReady(), isTrue);
    });

    test('sends English, verbose JSON and a real RIFF/WAV body', () async {
      late List<int> bytes;
      final client = MockClient.streaming((req, stream) async {
        bytes = await stream.expand((c) => c).toList();
        return http.StreamedResponse(
            Stream.value(utf8.encode(_body(text: 'ok gear'))), 200);
      });
      final t = WhisperServerTranscriber(
          manager: _FakeManager(ready: true), client: client);
      await t.transcribe(pcm);

      final sent = latin1.decode(bytes);
      expect(sent, contains('name="language"'));
      expect(sent, contains('en'));
      expect(sent, contains('verbose_json'));
      expect(sent, contains('RIFF')); // the WAV header the server needs
      expect(sent, isNot(contains('name="prompt"')), reason: 'no prompt unless given one');
    });

    test('a vocabulary prompt goes with every request when given', () {
      final req = whisperInferenceRequest(Uri.parse('http://127.0.0.1:1/inference'), pcm,
          prompt: 'AVA, quantum, chaff');
      expect(req.fields['prompt'], 'AVA, quantum, chaff');
      expect(req.fields['language'], 'en');
    });

    test('a server that is not ready is never called', () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return http.Response('', 200);
      });
      final t = WhisperServerTranscriber(
          manager: _FakeManager(ready: false), client: client);

      expect(await t.transcribe(pcm), '');
      expect(await t.isReady(), isFalse);
      expect(calls, 0);
    });

    test('an HTTP error is logged and yields no text', () async {
      final log = ConsoleLog();
      final t = WhisperServerTranscriber(
        manager: _FakeManager(ready: true),
        log: log,
        client: MockClient((_) async => http.Response('boom', 500)),
      );

      expect(await t.transcribe(pcm), '');
      expect(log.history.single.message, contains('HTTP 500'));
    });

    test('a dropped connection is logged and yields no text', () async {
      final log = ConsoleLog();
      final t = WhisperServerTranscriber(
        manager: _FakeManager(ready: true),
        log: log,
        client: MockClient((_) async => throw http.ClientException('reset')),
      );

      expect(await t.transcribe(pcm), '');
      expect(log.history.single.message, contains('request failed'));
    });

    test('noise the model itself flags as non-speech is dropped', () async {
      final t = WhisperServerTranscriber(
        manager: _FakeManager(ready: true),
        client: MockClient((_) async => http.Response(
            _body(text: 'raise gear', noSpeech: 0.9, logProb: -1.5), 200)),
      );
      expect(await t.transcribe(pcm), '');
    });
  });
}
