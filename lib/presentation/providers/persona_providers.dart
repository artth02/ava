import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../game/domain/persona/persona.dart';
import '../../game/domain/persona/persona_catalog.dart';
import '../../game/domain/persona/persona_pack.dart';
import 'app_providers.dart';

/// A persona's wording for A.V.A's own replies, off until the pilot turns it
/// on (Configuration > Persona).
final personaEnabledProvider = NotifierProvider<PersonaEnabled, bool>(PersonaEnabled.new);

class PersonaEnabled extends Notifier<bool> {
  @override
  bool build() => ref.watch(settingsStoreProvider).personaEnabled;

  Future<void> set(bool on) async {
    await ref.read(settingsStoreProvider).setPersonaEnabled(on);
    state = on;
  }
}

/// Which persona (an id from [kPersonaCatalog]).
final personaIdProvider = NotifierProvider<PersonaId, String>(PersonaId.new);

class PersonaId extends Notifier<String> {
  @override
  String build() => personaEntryOf(ref.watch(settingsStoreProvider).personaId).id;

  Future<void> set(String id) async {
    await ref.read(settingsStoreProvider).setPersonaId(id);
    state = id;
  }
}

/// What the persona calls the pilot: null is the persona's own default,
/// empty is never.
final personaAddressProvider = NotifierProvider<PersonaAddress, String?>(PersonaAddress.new);

class PersonaAddress extends Notifier<String?> {
  @override
  String? build() => ref.watch(settingsStoreProvider).personaAddress;

  Future<void> set(String? address) async {
    await ref.read(settingsStoreProvider).setPersonaAddress(address?.trim());
    state = address?.trim();
  }
}

/// The chosen persona's file, read and checked. A pack that is malformed is
/// a bug in a bundled file: it fails here, loudly, and nothing is themed.
final personaPackProvider = FutureProvider<PersonaPack>((ref) async {
  final entry = personaEntryOf(ref.watch(personaIdProvider));
  return PersonaPack.fromJson(await rootBundle.loadString(entry.asset));
});

/// The persona in use right now, or null: it is switched off, or its pack
/// isn't loaded (yet). Everything that words a reply asks this and falls
/// back to the standard line on null.
final personaProvider = Provider<Persona?>((ref) {
  if (!ref.watch(personaEnabledProvider)) return null;
  final pack = ref.watch(personaPackProvider).value;
  if (pack == null) return null;
  return Persona(pack, address: ref.watch(personaAddressProvider));
});

/// The words the pilot may call A.V.A by because of the persona, none while it is
/// off. Depends only on the switch and the pack, so renaming what the persona
/// calls the pilot leaves the speech engine's word list alone.
final personaCallWordsProvider = Provider<List<String>>((ref) {
  if (!ref.watch(personaEnabledProvider)) return const [];
  return ref.watch(personaPackProvider).value?.callWords ?? const [];
});
