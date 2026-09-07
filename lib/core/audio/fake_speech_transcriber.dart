import 'dart:collection';
import 'dart:typed_data';

import 'speech_transcriber.dart';

/// Deterministic transcriber for tests / headless runs.
///
/// Returns [scripted] lines in order (one per [transcribe] call); once
/// exhausted, returns [fallback].
class FakeSpeechTranscriber implements SpeechTranscriber {
  FakeSpeechTranscriber({
    this.ready = true,
    List<String> scripted = const [],
    this.fallback = '',
  }) : _queue = Queue<String>.of(scripted);

  bool ready;
  final String fallback;
  final Queue<String> _queue;

  final List<({int bytes, String language})> calls = [];

  @override
  Future<bool> isReady() async => ready;

  @override
  Future<String> describe() async => 'fake transcriber';

  @override
  Future<String> transcribe(Uint8List pcm16, {required String language}) async {
    calls.add((bytes: pcm16.length, language: language));
    if (!ready) return '';
    return _queue.isNotEmpty ? _queue.removeFirst() : fallback;
  }
}
