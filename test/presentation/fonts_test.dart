import 'dart:io';

import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('theme text styles all use the bundled Inter face', () {
    final t = AvaTheme.build().textTheme;
    for (final s in [t.displayLarge, t.titleMedium, t.bodyMedium, t.labelSmall]) {
      expect(s!.fontFamily, AvaTheme.fontFamily);
    }
    expect(AvaTheme.fontFamily, 'Inter');
  });

  test('every declared font family is registered with existing asset files', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final family in [AvaTheme.fontFamily, AvaTheme.logoFontFamily]) {
      expect(pubspec, contains('family: $family'));
    }
    final assets = RegExp(r'asset:\s*(assets/fonts/\S+)')
        .allMatches(pubspec)
        .map((m) => m.group(1)!);
    expect(assets, isNotEmpty);
    for (final a in assets) {
      expect(File(a).existsSync(), isTrue, reason: '$a is declared but missing');
    }
  });
}
