import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/persona_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> start([Map<String, Object> stored = const {}]) async {
    SharedPreferences.setMockInitialValues(stored);
    final container = ProviderContainer(overrides: [
      settingsStoreProvider.overrideWithValue(SettingsStore(await SharedPreferences.getInstance())),
    ]);
    addTearDown(container.dispose);
    return container;
  }

  test('a persona is off until the pilot turns it on, and then a new install changes nothing', () async {
    final container = await start();
    expect(container.read(personaEnabledProvider), isFalse);
    expect(container.read(personaProvider), isNull);
    // Even with its file loaded, off means null: no line anywhere is themed.
    await container.read(personaPackProvider.future);
    expect(container.read(personaProvider), isNull);
  });

  test('turning it on gives the chosen persona, and it is kept', () async {
    final container = await start();
    await container.read(personaEnabledProvider.notifier).set(true);
    await container.read(personaPackProvider.future);
    final persona = container.read(personaProvider);
    expect(persona, isNotNull);
    expect(persona!.pack.id, 'thursday');
    expect(persona.address, 'boss');
    expect(container.read(settingsStoreProvider).personaEnabled, isTrue);
  });

  test('the pilot can change what it calls them, or switch the address off', () async {
    final container = await start({'persona.enabled': true});
    await container.read(personaPackProvider.future);
    await container.read(personaAddressProvider.notifier).set('Captain');
    expect(container.read(personaProvider)!.address, 'Captain');
    await container.read(personaAddressProvider.notifier).set('');
    expect(container.read(personaProvider)!.address, isEmpty);
    await container.read(personaAddressProvider.notifier).set(null);
    expect(container.read(personaProvider)!.address, 'boss');
  });

  test('an id nobody offers falls back to the first persona', () async {
    final container = await start({'persona.id': 'ghost'});
    expect(container.read(personaIdProvider), 'thursday');
  });

  test('the persona\'s name is a call word only while it is on', () async {
    final container = await start();
    expect(container.read(personaCallWordsProvider), isEmpty);
    await container.read(personaEnabledProvider.notifier).set(true);
    await container.read(personaPackProvider.future);
    expect(container.read(personaCallWordsProvider), ['thursday']);
    await container.read(personaEnabledProvider.notifier).set(false);
    expect(container.read(personaCallWordsProvider), isEmpty);
  });

  test('renaming what it calls the pilot does not touch the call words (no speech-engine restart)', () async {
    final container = await start({'persona.enabled': true});
    await container.read(personaPackProvider.future);
    final before = container.read(personaCallWordsProvider);
    await container.read(personaAddressProvider.notifier).set('Captain');
    expect(identical(container.read(personaCallWordsProvider), before), isTrue);
  });

  test('the ship lexicon answers to "Thursday" with the persona on, and not off', () async {
    final container = await start();
    expect((await container.read(shipLexiconProvider.future)).isCall('thursday'), isFalse);
    await container.read(personaEnabledProvider.notifier).set(true);
    await container.read(personaPackProvider.future);
    expect((await container.read(shipLexiconProvider.future)).isCall('thursday'), isTrue);
    await container.read(personaEnabledProvider.notifier).set(false);
    expect((await container.read(shipLexiconProvider.future)).isCall('thursday'), isFalse);
  });}
