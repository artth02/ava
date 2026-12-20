import 'dart:convert';

import 'secret_protector.dart';

/// For tests and non-Windows development: reversible, so NOT protection.
class FakeSecretProtector implements SecretProtector {
  static const _prefix = 'fake:';

  @override
  String protect(String secret) => '$_prefix${base64.encode(utf8.encode(secret))}';

  @override
  String unprotect(String stored) {
    if (!stored.startsWith(_prefix)) throw const FormatException('not a protected value');
    return utf8.decode(base64.decode(stored.substring(_prefix.length)));
  }
}
