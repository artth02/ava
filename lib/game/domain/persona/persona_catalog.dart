/// The personas A.V.A ships with. A new one is a pack file under
/// `assets/game/data/` and a line here; nothing else in the app names one.
library;

class PersonaEntry {
  const PersonaEntry({required this.id, required this.label, required this.asset});

  final String id;
  final String label;

  /// The bundled pack.
  final String asset;
}

const List<PersonaEntry> kPersonaCatalog = [
  PersonaEntry(id: 'thursday', label: 'Thursday', asset: 'assets/game/data/persona_thursday.json'),
];

PersonaEntry personaEntryOf(String? id) =>
    kPersonaCatalog.firstWhere((p) => p.id == id, orElse: () => kPersonaCatalog.first);
