import 'dart:async';
import 'dart:typed_data';

import 'package:ava/core/audio/speech_transcriber.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A transcriber whose readiness check takes a moment (a worker spawning) and
/// which reports "not ready" once it has been disposed — the way the real
/// sherpa transcriber does when its provider rebuilds mid-start.
class _SlowTranscriber implements SpeechTranscriber {
  _SlowTranscriber(this.hotwords);

  final String hotwords;
  bool disposed = false;
  int readyChecks = 0;

  @override
  Future<bool> isReady() async {
    readyChecks++;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return !disposed;
  }

  @override
  Future<String> describe() async => 'slow fake';

  @override
  Future<String> transcribe(Uint8List pcm16) async => '';
}

void main() {
  late Completer<String> hotwords;
  late List<_SlowTranscriber> created;

  setUp(() {
    SharedPreferences.setMockInitialValues({'stt.model': 'sherpaTransducer'});
    hotwords = Completer<String>();
    created = [];
  });

  Future<ProviderContainer> make() async {
    final store = await SettingsStore.open();
    final c = ProviderContainer(overrides: [
      settingsStoreProvider.overrideWithValue(store),
      speechEngineBootProvider.overrideWith((ref) async {}),
      sherpaHotwordsProvider.overrideWith((ref) => hotwords.future),
      // Rebuilds — and disposes the previous instance — when the hotwords land,
      // exactly like the real provider.
      speechTranscriberProvider.overrideWith((ref) {
        final t = _SlowTranscriber(ref.watch(sherpaHotwordsProvider).value ?? '');
        ref.onDispose(() => t.disposed = true);
        created.add(t);
        return t;
      }),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('ready once the hotwords have loaded — not stuck "no engine"',
      () async {
    final c = await make();
    final sub = c.listen(speechReadyProvider, (_, _) {});
    addTearDown(sub.close);

    // The hotwords arrive while the app is starting up.
    Future<void>.delayed(
        const Duration(milliseconds: 5), () => hotwords.complete('GEAR :2.0'));

    expect(await c.read(speechReadyProvider.future), isTrue);
    expect(c.read(speechReadyProvider).value, isTrue);
  });

  test('the readiness check runs on the transcriber that will be used',
      () async {
    final c = await make();
    final sub = c.listen(speechReadyProvider, (_, _) {});
    addTearDown(sub.close);

    Future<void>.delayed(
        const Duration(milliseconds: 5), () => hotwords.complete('GEAR :2.0'));
    await c.read(speechReadyProvider.future);

    final checked = created.where((t) => t.readyChecks > 0).toList();
    expect(checked, hasLength(1), reason: 'no throw-away instance was started');
    expect(checked.single.hotwords, 'GEAR :2.0');
    expect(checked.single.disposed, isFalse);
  });

  test('a rebuilt transcriber is checked again (the check is not read-once)',
      () async {
    final c = await make();
    hotwords.complete('GEAR :2.0');
    final sub = c.listen(speechReadyProvider, (_, _) {});
    addTearDown(sub.close);
    expect(await c.read(speechReadyProvider.future), isTrue);

    final first = created.last;
    c.invalidate(speechTranscriberProvider); // e.g. a settings change
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(first.disposed, isTrue);
    expect(created.last, isNot(same(first)));
    expect(created.last.readyChecks, greaterThan(0),
        reason: 'the new instance must be re-checked');
    expect(c.read(speechReadyProvider).value, isTrue);
  });

  test('failing hotwords do not leave the engine unavailable', () async {
    final c = await make();
    final sub = c.listen(speechReadyProvider, (_, _) {});
    addTearDown(sub.close);

    hotwords.completeError(StateError('lexicon exploded'));
    expect(await c.read(speechReadyProvider.future), isTrue);
  });
}
