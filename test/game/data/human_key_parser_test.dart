import 'package:ava/game/data/keybind/human_key_parser.dart';
import 'package:ava/game/domain/entities/keybind.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const p = HumanKeyParser();

  test('single letter', () {
    final k = p.parse('N');
    expect(k.device, InputDevice.keyboard);
    expect(k.tokens, ['n']);
    expect(k.isInjectable, isTrue);
    expect(k.isHold, isFalse);
  });

  test('modifier chord', () {
    final k = p.parse('Left Alt + N');
    expect(k.tokens, ['lalt', 'n']);
    expect(k.isInjectable, isTrue);
  });

  test('right-hand modifier chord', () {
    final k = p.parse('Right Alt + Y');
    expect(k.tokens, ['ralt', 'y']);
    expect(k.isInjectable, isTrue);
  });

  test('hold annotation is detected and stripped', () {
    final k = p.parse('Backspace (Hold)');
    expect(k.tokens, ['backspace']);
    expect(k.isHold, isTrue);
    expect(k.isInjectable, isTrue);
  });

  test('spacebar / function keys', () {
    expect(p.parse('Spacebar').tokens, ['space']);
    expect(p.parse('F7').tokens, ['f7']);
  });

  test('mouse and wheel are non-injectable', () {
    expect(p.parse('Left Mouse Button').device, InputDevice.mouse);
    expect(p.parse('Left Mouse Button').isInjectable, isFalse);
    expect(p.parse('Mouse Wheel Up').isInjectable, isFalse);
    expect(p.parse('Left Alt + Mouse Wheel').isInjectable, isFalse);
  });

  test('descriptive / ranged bindings are non-injectable', () {
    final k =
        p.parse('F4 (Hold) + Arrow Keys / Page Up / Page Down');
    expect(k.isInjectable, isFalse);
    expect(k.isHold, isTrue);
    expect(p.parse('Hold respective F-key (F5/F6/F7)').isInjectable, isFalse);
  });
}
