import '../entities/keybind.dart';

/// Layer 3 contract: access to the active profile's resolved control bindings.
abstract interface class KeybindRepository {
  /// Parses / refreshes the underlying binding source. Throws [StateError] or
  /// [FormatException] on an unreadable or malformed source — callers surface
  /// this loudly rather than running with an empty keymap.
  Future<void> load();

  /// All bindings, in source order. Empty until [load] succeeds.
  List<Keybind> all();

  /// Binding for a Star Citizen action string, or null if absent.
  Keybind? byAction(String scBinding);

  /// Case-insensitive `LIKE %query%` over action string and raw input.
  List<Keybind> search(String query);
}
