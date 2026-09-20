import 'package:ava/core/scancode/scancode_map.dart';
import 'package:ava/game/data/keybind/actionmaps_xml_parser.dart';
import 'package:ava/game/data/keybind/human_key_parser.dart';
import 'package:ava/game/domain/entities/keybind.dart';
import 'package:ava/game/presentation/widgets/key_labels.dart';
import 'package:flutter_test/flutter_test.dart';

Keybind _bind(String raw, List<String> tokens, {int? holdMs}) => Keybind(
      action: 'x',
      rawInput: raw,
      keyTokens: tokens,
      scancodes: const [1],
      holdMs: holdMs,
    );

void main() {
  group('keyLabel', () {
    test('modifiers spell out their side', () {
      expect(keyLabel('lctrl'), 'Left Ctrl');
      expect(keyLabel('rctrl'), 'Right Ctrl');
      expect(keyLabel('lalt'), 'Left Alt');
      expect(keyLabel('ralt'), 'Right Alt');
      expect(keyLabel('lshift'), 'Left Shift');
      expect(keyLabel('rshift'), 'Right Shift');
    });

    test('punctuation shows the symbol, not its name', () {
      const expected = {
        'lbracket': '[', 'rbracket': ']', 'minus': '-', 'equals': '=',
        'semicolon': ';', 'apostrophe': "'", 'grave': '`', 'comma': ',',
        'period': '.', 'slash': '/', 'backslash': r'\',
      };
      expected.forEach((token, symbol) => expect(keyLabel(token), symbol));
    });

    test('letters, digits and function keys are upper-case', () {
      expect(keyLabel('n'), 'N');
      expect(keyLabel('7'), '7');
      expect(keyLabel('f5'), 'F5');
      expect(keyLabel('f12'), 'F12');
    });

    test('navigation, editing and lock keys read as on a keyboard', () {
      const expected = {
        'space': 'Space', 'enter': 'Enter', 'escape': 'Esc',
        'backspace': 'Backspace', 'tab': 'Tab', 'capslock': 'Caps Lock',
        'numlock': 'Num Lock', 'scrolllock': 'Scroll Lock',
        'up': '↑', 'down': '↓', 'left': '←', 'right': '→',
        'home': 'Home', 'end': 'End', 'pageup': 'Page Up',
        'pagedown': 'Page Down', 'insert': 'Insert', 'delete': 'Delete',
      };
      expected.forEach((token, label) => expect(keyLabel(token), label));
    });

    test('keypad keys are marked as such', () {
      expect(keyLabel('np_7'), 'Num 7');
      expect(keyLabel('np_multiply'), 'Num *');
      expect(keyLabel('np_enter'), 'Num Enter');
      expect(keyLabel('np_period'), 'Num .');
    });

    test('an unknown token is prettified rather than shown raw', () {
      expect(keyLabel('button3'), 'Button 3');
      expect(keyLabel('mouse1'), 'Mouse 1');
      expect(keyLabel('mwheel_up'), 'Wheel Up');
      expect(keyLabel('some_key'), 'Some Key');
    });

    test('no key the scancode table can inject is left as a raw token', () {
      // Every token ScancodeMap resolves, i.e. every key a binding can hold.
      final tokens = [
        ...'abcdefghijklmnopqrstuvwxyz0123456789'.split(''),
        for (var i = 1; i <= 12; i++) 'f$i',
        'escape', 'esc', 'minus', 'equals', 'backspace', 'tab', 'lbracket',
        'rbracket', 'enter', 'return', 'lctrl', 'semicolon', 'apostrophe',
        'grave', 'lshift', 'backslash', 'comma', 'period', 'slash', 'rshift',
        'np_multiply', 'lalt', 'space', 'capslock', 'numlock', 'scrolllock',
        for (var i = 0; i <= 9; i++) 'np_$i',
        'np_subtract', 'np_add', 'np_period', 'rctrl', 'ralt', 'np_enter',
        'np_divide', 'up', 'down', 'left', 'right', 'home', 'end', 'pageup',
        'pagedown', 'insert', 'delete',
      ];
      for (final t in tokens) {
        expect(ScancodeMap.lookup(t), isNotNull, reason: '$t is injectable');
        final label = keyLabel(t);
        expect(label, isNotEmpty, reason: t);
        // A label is either a one-character key/symbol or a proper name — never
        // the lower-case internal token ("rbracket", "np_add", "lctrl", ...).
        expect(label == t && t.length > 1 && !RegExp(r'^f\d+$').hasMatch(t),
            isFalse,
            reason: '$t is shown raw');
        expect(label.contains('_'), isFalse, reason: '$t -> $label');
      }
    });
  });

  group('keyLabels', () {
    test('an actionmaps.xml binding: no device prefix, no token names', () {
      final b = _bind('kb1_rctrl+rbracket', ['rctrl', 'rbracket']);
      expect(keyLabels(b), ['Right Ctrl', ']']);
    });

    test('follows the tokens whatever the notation of the raw text', () {
      expect(keyLabels(_bind('Right Ctrl + [', ['rctrl', 'lbracket'])),
          ['Right Ctrl', '[']);
      expect(keyLabels(_bind('Spacebar', ['space'])), ['Space']);
    });

    test('parsers feed it end to end', () {
      final fromXml = const ActionmapsXmlParser().parse('''
<ActionMaps><ActionProfiles><actionmap name="m">
  <action name="a"><rebind input="kb1_lalt+pgdn"/></action>
</actionmap></ActionProfiles></ActionMaps>''').single;
      expect(keyLabels(fromXml), ['Left Alt', 'Page Down']);

      final human = const HumanKeyParser().parse('Right Alt + K');
      expect(
          keyLabels(Keybind(
              action: 'y',
              rawInput: 'Right Alt + K',
              keyTokens: human.tokens,
              scancodes: human.scancodes)),
          ['Right Alt', 'K']);
    });

    test('non-keyboard bindings fall back to their tidied raw text', () {
      expect(keyLabels(const Keybind(action: 'x', rawInput: 'mo1_mouse1')),
          ['Mouse 1']);
      expect(keyLabels(const Keybind(action: 'x', rawInput: 'js1_button3')),
          ['Joy 1 Button 3']);
      expect(
          keyLabels(const Keybind(
              action: 'x', rawInput: 'Left Mouse Button', device: InputDevice.mouse)),
          ['Left Mouse Button']);
      expect(keyLabels(const Keybind(action: 'x', rawInput: 'mo1_mwheel_up')),
          ['Wheel Up']);
    });

    test('the (Hold) note is not a key', () {
      expect(keyLabels(const Keybind(action: 'x', rawInput: 'V (Hold)')), ['V']);
    });
  });

  group('keybindIsHold', () {
    test('from the hold duration or the "(Hold)" note', () {
      expect(keybindIsHold(_bind('V', ['v'], holdMs: 900)), isTrue);
      expect(keybindIsHold(_bind('V (Hold)', ['v'])), isTrue);
      expect(keybindIsHold(_bind('V', ['v'])), isFalse);
    });
  });
}
