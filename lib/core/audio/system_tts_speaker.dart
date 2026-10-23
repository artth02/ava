import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

import '../../domain/entities/tts_voice.dart';
import '../logging/console_log.dart';
import 'tts_speaker.dart';

/// [TtsSpeaker] backed by the OS speech engine via `flutter_tts`
/// (NSSpeechSynthesizer on macOS, SAPI on Windows). Always offline.
class SystemTtsSpeaker implements TtsSpeaker {
  SystemTtsSpeaker({this.log, FlutterTts? tts}) : _injected = tts;

  final ConsoleLog? log;
  final FlutterTts? _injected;
  FlutterTts? _lazy;
  bool _completionAwaited = false;

  // Lazy — `FlutterTts()` binds a plugin channel on construction.
  FlutterTts get _tts => _injected ?? (_lazy ??= FlutterTts());

  @override
  TtsEngine get engine => TtsEngine.system;

  @override
  Future<bool> isAvailable() async {
    try {
      final voices = await _tts.getVoices as List<Object?>?;
      return voices != null && voices.isNotEmpty;
    } catch (e) {
      log?.warning('System TTS unavailable: $e');
      return false;
    }
  }

  @override
  Future<List<TtsVoice>> voicesFor(String languageTag) async {
    final List<Object?> raw;
    try {
      raw = (await _tts.getVoices as List<Object?>?) ?? const [];
    } catch (e) {
      log?.warning('System TTS voice list failed: $e');
      return const [];
    }

    final want = languageTag.toLowerCase().replaceAll('_', '-');
    final wantLang = want.split('-').first;
    final out = <TtsVoice>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final name = (entry['name'] ?? entry['identifier'] ?? '').toString();
      final locale =
          (entry['locale'] ?? '').toString().toLowerCase().replaceAll('_', '-');
      if (name.isEmpty || locale.isEmpty) continue;
      if (locale != want && locale.split('-').first != wantLang) continue;
      out.add(TtsVoice(
        id: name,
        label: _prettyLabel(name),
        languageTag: languageTag,
        engine: TtsEngine.system,
        gender: _genderOf(entry['gender']?.toString()),
      ));
    }
    out.sort((a, b) => a.label.compareTo(b.label));
    if (out.isNotEmpty) {
      out[0] = TtsVoice(
        id: out.first.id,
        label: out.first.label,
        languageTag: languageTag,
        engine: TtsEngine.system,
        gender: out.first.gender,
        isDefault: true,
      );
    }
    return out;
  }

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
    try {
      if (!_completionAwaited) {
        await _tts.awaitSpeakCompletion(true);
        _completionAwaited = true;
      }
      await _tts.setVolume(volume.clamp(0.0, 1.0));
      await _tts.setVoice({'name': voiceId, 'locale': languageTag});
      // The OS voice gives no start callback we can rely on everywhere, and
      // starts within a few ms of the call.
      onStart?.call();
      await _tts.speak(text);
    } catch (e) {
      log?.warning('System TTS speak failed: $e');
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }

  /// The OS voice takes its volume when a line starts; a line already
  /// speaking keeps it.
  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> dispose() => stop();

  String _prettyLabel(String name) {
    // macOS: "com.apple.voice.compact.en-US.Samantha" → "Samantha"
    final tail = name.split('.').last;
    return tail.isEmpty ? name : tail;
  }

  VoiceGender _genderOf(String? g) => switch (g?.toLowerCase()) {
        'male' => VoiceGender.male,
        'female' => VoiceGender.female,
        _ => VoiceGender.neutral,
      };
}
