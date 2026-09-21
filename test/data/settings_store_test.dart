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
    await a.setIntentEngine(IntentEngine.llama.id);
    await a.setSetupCompleted(true);

    final b = await SettingsStore.open();
    expect(IntentEngine.fromId(b.intentEngine), IntentEngine.llama);
    expect(b.setupCompleted, isTrue);
  });

  test('setupCompleted defaults to false', () async {
    final s = await SettingsStore.open();
    expect(s.setupCompleted, isFalse);
  });

  test('logPanelVisible: shown by default, persists across instances', () async {
    final a = await SettingsStore.open();
    expect(a.logPanelVisible, isTrue);

    await a.setLogPanelVisible(false);

    final b = await SettingsStore.open();
    expect(b.logPanelVisible, isFalse);
  });

  test('customKeybinds: empty by default, persists across instances', () async {
    final a = await SettingsStore.open();
    expect(a.customKeybinds, isEmpty);

    await a.setCustomKeybinds({'v_toggle_landing_system': 'Left Alt + G'});

    final b = await SettingsStore.open();
    expect(b.customKeybinds, {'v_toggle_landing_system': 'Left Alt + G'});
  });
}
