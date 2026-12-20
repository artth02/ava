import 'dart:io';

import 'package:ava/core/platform/secret_protector_windows.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Windows protects a secret and gives it back', () {
    final protector = WindowsSecretProtector();
    final stored = protector.protect('open sesame');

    expect(stored, isNot(contains('open sesame')));
    expect(protector.unprotect(stored), 'open sesame');
    expect(() => protector.unprotect('bm90IHByb3RlY3RlZA=='), throwsFormatException);
  }, skip: Platform.isWindows ? false : 'Windows only');
}
