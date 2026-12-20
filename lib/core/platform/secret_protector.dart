/// Keeps a secret unreadable at rest.
abstract interface class SecretProtector {
  /// [secret] as text that is safe to store.
  String protect(String secret);

  /// The secret back. Throws [FormatException] when [stored] wasn't written by
  /// this user on this PC.
  String unprotect(String stored);
}
