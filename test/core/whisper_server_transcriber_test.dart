import 'dart:convert';

import 'package:ava/core/audio/whisper_server_transcriber.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
