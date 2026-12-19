/// The two halves of the game database, and the outside names its rows go by.
/// Pure Dart: the app, the builder and the fetcher all use these.
library;

/// Which half of the corpus a file holds (`docs/corpus-auto-update-plan.md`
/// §3): [game] is what the game's own files describe, one per channel;
/// [online] is what they don't: prices, mining spots, articles, picture
/// links. They change on different days, so they're built and fetched apart.
enum UniversePart { game, online }

/// What kind of outside key a `GameIds` row holds.
enum GameIdType {
  /// The game's own uuid for a ship, item, commodity, blueprint or place.
  uuid,

  /// The game's class or record name ("AEGS_Gladius").
  className,

  /// The wiki's readable key for a place ("area18").
  slug,
}
