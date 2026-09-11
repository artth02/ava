import 'dart:io';

import 'package:ava/core/scancode/scancode_map.dart';
import 'package:ava/game/data/keybind/actionmaps_xml_parser.dart';
import 'package:ava/game/domain/entities/keybind.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = ActionmapsXmlParser();
  final sampleXml =
      File('assets/game/samples/actionmaps.sample.xml').readAsStringSync();

  test('parses the bundled sample', () {
    final binds = parser.parse(sampleXml);
    expect(binds, isNotEmpty);

    final gear = binds.firstWhere((b) => b.action == 'v_toggle_landing_gear');
    expect(gear.actionMap, 'spaceship_movement');
    expect(gear.device, InputDevice.keyboard); // keyboard preferred over js1
    expect(gear.keyTokens, ['n']);
    expect(gear.scancodes, [ScancodeMap.lookup('n')]);
    expect(gear.isInjectable, isTrue);
  });

  test('resolves modifier chords with extended modifiers', () {
    final binds = parser.parse(sampleXml);
    final shields = binds.firstWhere((b) => b.action == 'v_toggle_all_shields');
    expect(shields.keyTokens, ['rctrl', 'k']);
    expect(isExtendedScancode(shields.scancodes.first), isTrue);
    expect(shields.isInjectable, isTrue);
  });

  test('mouse bindings are kept but not injectable', () {
    final binds = parser.parse(sampleXml);
    final door = binds.firstWhere((b) => b.action == 'pc_useDoor');
    expect(door.device, InputDevice.mouse);
    expect(door.isInjectable, isFalse);
    expect(door.isBound, isTrue);
  });

  test('throws FormatException on malformed input', () {
    expect(() => parser.parse('<not-actionmaps/>'),
        throwsA(isA<FormatException>()));
    expect(() => parser.parse('<<<'), throwsA(isA<FormatException>()));
  });
}
