import 'package:ava/core/scancode/scancode_map.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ScancodeMap', () {
    test('maps basic letters to Set-1 codes', () {
      expect(ScancodeMap.lookup('n'), 0x31);
      expect(ScancodeMap.lookup('b'), 0x30);
      expect(rawScancode(ScancodeMap.lookup('n')!), 0x31);
    });

    test('flags extended keys', () {
      final rctrl = ScancodeMap.lookup('rctrl')!;
      expect(isExtendedScancode(rctrl), isTrue);
      expect(rawScancode(rctrl), 0x1D);

      final n = ScancodeMap.lookup('n')!;
      expect(isExtendedScancode(n), isFalse);
    });

    test('resolve returns null when any token is unmapped', () {
      expect(ScancodeMap.resolve(['lalt', 'n']), isNotNull);
      expect(ScancodeMap.resolve(['lalt', 'joystick_hat']), isNull);
    });

    test('resolve preserves order', () {
      final codes = ScancodeMap.resolve(['rctrl', 'k'])!;
      expect(rawScancode(codes[0]), 0x1D);
      expect(isExtendedScancode(codes[0]), isTrue);
      expect(rawScancode(codes[1]), 0x25);
    });
  });
}
