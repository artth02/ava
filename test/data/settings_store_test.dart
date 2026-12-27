import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/domain/intent_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('intentEngine: unset → null → IntentEngine.embedding default', () async {
    final s = await SettingsStore.open();
    expect(s.intentEngine, isNull);
    expect(IntentEngine.fromId(s.intentEngine), IntentEngine.embedding);
  });

  test('intentEngine + setupCompleted persist across instances', () async {
    final a = await SettingsStore.open();
    await a.setIntentEngine(IntentEngine.keyword.id);
    await a.setSetupCompleted(true);

    final b = await SettingsStore.open();
    expect(IntentEngine.fromId(b.intentEngine), IntentEngine.keyword);
    expect(b.setupCompleted, isTrue);
  });

  test('a pref file from a build with the removed "llama" engine still opens '
      'and degrades to embedding', () async {
    final a = await SettingsStore.open();
    await a.setIntentEngine('llama');

    final b = await SettingsStore.open();
    expect(IntentEngine.fromId(b.intentEngine), IntentEngine.embedding);
  });

  group('listening default', () {
    test('a new install listens, always on, and still does next time', () async {
      for (var i = 0; i < 2; i++) {
        final s = await SettingsStore.open();
        expect(s.continuousListening, isTrue);
        expect(s.listenMode, isNull);
        expect(s.sttModel, 'sherpaTransducer');
      }
    });

    test('an install from before never set it: it stays off', () async {
      SharedPreferences.setMockInitialValues({'tts.volume': 0.5});
      expect((await SettingsStore.open()).continuousListening, isFalse);
      expect((await SettingsStore.open()).continuousListening, isFalse);
    });

    test('an install that listened keeps listening', () async {
      SharedPreferences.setMockInitialValues({'audio.input.continuousListening': true});
      expect((await SettingsStore.open()).continuousListening, isTrue);
    });
  });

  group('speech model default', () {
    test('a new install gets the Zipformer', () async {
      final store = await SettingsStore.open();
      expect(store.sttModel, 'sherpaTransducer');
    });

    test('an install that never picked one keeps whisper, the old default', () async {
      SharedPreferences.setMockInitialValues({'tts.source': 'edge'});
      final store = await SettingsStore.open();
      expect(store.sttModel, 'whisperStandard');
      expect((await SharedPreferences.getInstance()).getString('stt.model'), 'whisperStandard',
          reason: 'written down, so it stays when the default changes again');
    });

    test('a model the pilot picked is left alone', () async {
      SharedPreferences.setMockInitialValues({'tts.source': 'edge', 'stt.model': 'sherpaMoonshine'});
      expect((await SettingsStore.open()).sttModel, 'sherpaMoonshine');
    });
  });

  test('setupCompleted defaults to false', () async {
    final s = await SettingsStore.open();
    expect(s.setupCompleted, isFalse);
  });

  test('showPictures: on by default (the pilot chose real pictures), off stays off', () async {
    final a = await SettingsStore.open();
    expect(a.showPictures, isTrue);

    await a.setShowPictures(false);

    final b = await SettingsStore.open();
    expect(b.showPictures, isFalse);
  });


  test('customKeybinds: empty by default, persists across instances', () async {
    final a = await SettingsStore.open();
    expect(a.customKeybinds, isEmpty);

    await a.setCustomKeybinds({'v_toggle_landing_system': 'Left Alt + G'});

    final b = await SettingsStore.open();
    expect(b.customKeybinds, {'v_toggle_landing_system': 'Left Alt + G'});
  });

  test('loreEnabled defaults on, persists across instances', () async {
    final a = await SettingsStore.open();
    expect(a.loreEnabled, isTrue);

    await a.setLoreEnabled(false);

    final b = await SettingsStore.open();
    expect(b.loreEnabled, isFalse);
  });

  test('loreModel: unset is null (LoreModel.fromId defaults to fast)', () async {
    final s = await SettingsStore.open();
    expect(s.loreModel, isNull);
  });

  test('loreModel persists across instances', () async {
    final a = await SettingsStore.open();
    await a.setLoreModel('quality');

    final b = await SettingsStore.open();
    expect(b.loreModel, 'quality');
  });

  test('replyLanguage defaults to English, persists across instances', () async {
    final a = await SettingsStore.open();
    expect(a.replyLanguage, 'en-US');

    await a.setReplyLanguage('pt-BR');

    final b = await SettingsStore.open();
    expect(b.replyLanguage, 'pt-BR');
  });

  test('an unrecognised persisted replyLanguage falls back to English', () async {
    SharedPreferences.setMockInitialValues({'lore.replyLanguage': 'xx-XX'});
    final s = await SettingsStore.open();
    expect(s.replyLanguage, 'en-US');
  });

  test('a persona is off by default and what the pilot picks is kept', () async {
    final a = await SettingsStore.open();
    expect(a.personaEnabled, isFalse);
    expect(a.personaId, isNull);
    expect(a.personaAddress, isNull);
    await a.setPersonaEnabled(true);
    await a.setPersonaId('thursday');
    await a.setPersonaAddress('');
    final b = await SettingsStore.open();
    expect(b.personaEnabled, isTrue);
    expect(b.personaId, 'thursday');
    expect(b.personaAddress, '', reason: 'empty means never addressed, not the default');
    await b.setPersonaAddress(null);
    expect((await SettingsStore.open()).personaAddress, isNull);
  });}
