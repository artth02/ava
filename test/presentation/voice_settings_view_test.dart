import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/core/audio/stt_model.dart';
import 'package:ava/domain/entities/tts_voice.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:ava/presentation/screens/tactical/voice_settings_view.dart';
import 'package:ava/presentation/widgets/ava_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/voice_edges.dart';

/// The Voice settings as a player uses them: pick the mic, the speech model and
/// the reply voice, tune the end-of-speech delay, switch listening / spoken
/// replies on and off. Each change must take effect *and* be remembered.
void main() {
  Future<AppHarness> open(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
    FakeMicrophoneService? mic,
    FakeSpeechTranscriber? stt,
  }) =>
      AppHarness.pump(
        tester,
        const VoiceSettingsView(),
        prefs: prefs,
        overrides: voiceEdges(mic: mic, stt: stt),
      );

  Future<void> choose<T>(WidgetTester tester, String current, String next) async {
    await tester.tap(find.text(current).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(next).last);
    await tester.pumpAndSettle();
  }

  testWidgets('lists the microphones and remembers the one you pick',
      (tester) async {
    final app = await open(tester);

    await choose<String?>(tester, 'System default', 'USB Headset Mic');

    expect(app.container.read(selectedMicProvider).value?.id, 'mic-usb-01');
    expect(
        (await tester.runAsync(app.reopenSettings))!.selectedMicId, 'mic-usb-01');
  });

  testWidgets('without microphone access it says so and can ask for it',
      (tester) async {
    final mic = FakeMicrophoneService(permission: false);
    await open(tester, mic: mic);

    expect(find.text('Microphone access is not granted'), findsWidgets);
    await tester.tap(find.text('GRANT ACCESS'));
    await tester.pumpAndSettle();
    expect(mic.requestCount, 1);
  });

  testWidgets('a machine with no input devices is told so', (tester) async {
    await open(tester, mic: FakeMicrophoneService(devices: const []));
    expect(find.text('No input devices found'), findsOneWidget);
  });

  testWidgets('changing the speech model takes effect and is remembered',
      (tester) async {
    final app = await open(tester);
    expect(app.container.read(sttModelProvider), SttModel.whisperStandard);

    await choose<SttModel>(
        tester, 'Whisper Standard, recommended', 'Whisper Tiny, near-instant');

    expect(app.container.read(sttModelProvider), SttModel.whisperFast);
    expect((await tester.runAsync(app.reopenSettings))!.sttModel, 'whisperFast');
  });

  testWidgets('the end-of-speech delay slider changes and keeps its value',
      (tester) async {
    final app = await open(tester);
    expect(app.container.read(sttHangoverProvider), 380);

    await tester.drag(find.byType(AvaSlider).first, const Offset(200, 0));
    await tester.pumpAndSettle();

    final ms = app.container.read(sttHangoverProvider);
    expect(ms, greaterThan(380));
    expect(ms, inInclusiveRange(200, 1200));
    expect((await tester.runAsync(app.reopenSettings))!.sttSilenceHangoverMs, ms);
  });

  testWidgets('continuous listening switches on and off, and is remembered',
      (tester) async {
    final app = await open(tester);
    final row = find.ancestor(
        of: find.text('Continuous listening'), matching: find.byType(SwitchListTile));

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(app.container.read(continuousListeningProvider), isTrue);
    expect(
        (await tester.runAsync(app.reopenSettings))!.continuousListening, isTrue);

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(app.container.read(continuousListeningProvider), isFalse);
  });

  testWidgets('listening with no speech engine installed explains why it is off',
      (tester) async {
    await open(
      tester,
      prefs: {'audio.input.continuousListening': true},
      stt: FakeSpeechTranscriber(ready: false),
    );
    expect(find.textContaining('Speech engine not installed'), findsOneWidget);
  });

  testWidgets('with spoken replies off the voice controls give way to a note',
      (tester) async {
    final app = await open(tester);
    expect(find.text('Voice source'), findsOneWidget);

    await tester.tap(find.ancestor(
        of: find.text('Spoken replies'), matching: find.byType(SwitchListTile)));
    await tester.pumpAndSettle();

    expect(app.container.read(spokenRepliesProvider), isFalse);
    expect(find.text('Commands run silently — no voice output.'), findsOneWidget);
    expect(find.text('Voice source'), findsNothing);
  });

  testWidgets('the reply voice source can be switched, and is remembered',
      (tester) async {
    final app = await open(tester);

    await choose<TtsEngine>(
        tester, 'Edge · online neural', 'System · OS built-in');

    expect(app.container.read(speechSourceProvider), TtsEngine.system);
    expect((await tester.runAsync(app.reopenSettings))!.ttsSource, 'system');
  });

  testWidgets('the reply volume slider changes the volume', (tester) async {
    final app = await open(tester);
    final before = app.container.read(ttsVolumeProvider);

    await tester.drag(find.byType(AvaSlider).last, const Offset(-150, 0));
    await tester.pumpAndSettle();

    expect(app.container.read(ttsVolumeProvider), lessThan(before));
  });

  testWidgets('the test button speaks the shown phrase and moves to the next',
      (tester) async {
    final app = await open(tester);
    final first = app.container.read(ttsTestPhraseProvider);
    expect(find.text(first), findsOneWidget);

    await tester.tap(find.text('TEST'));
    await tester.pumpAndSettle();

    expect(app.container.read(ttsTestPhraseProvider), isNot(first));
  });
}
