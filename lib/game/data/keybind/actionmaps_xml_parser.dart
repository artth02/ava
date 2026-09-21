import 'package:xml/xml.dart';

import '../../../core/scancode/scancode_map.dart';
import '../../domain/entities/keybind.dart';

/// Parses a Star Citizen `actionmaps.xml` export into [Keybind]s.
///
/// Grammar handled:
/// ```xml
/// <ActionMaps>
///   <ActionProfiles profileName="default">
///     <actionmap name="spaceship_general">
///       <action name="v_toggle_landing_system">
///         <rebind input="kb1_n"/>
///       </action>
/// ```
/// Input tokens: `<device><n>_<mod>+<mod>+<key>`, e.g. `kb1_lalt+n`. Only the
/// first keyboard `rebind` per action is used; joystick/mouse binds are kept as
/// non-injectable [Keybind]s so the search view can still show them.
class ActionmapsXmlParser {
  const ActionmapsXmlParser();

  static const Map<String, InputDevice> _devicePrefix = <String, InputDevice>{
    'kb': InputDevice.keyboard,
    'mo': InputDevice.mouse,
    'gp': InputDevice.gamepad,
    'js': InputDevice.joystick,
  };

  /// SC token -> canonical [ScancodeMap] token.
  static const Map<String, String> _tokenAliases = <String, String>{
    'lshift': 'lshift', 'rshift': 'rshift',
    'lctrl': 'lctrl', 'rctrl': 'rctrl',
    'lalt': 'lalt', 'ralt': 'ralt',
    'space': 'space', 'tab': 'tab', 'enter': 'enter', 'escape': 'escape',
    'backspace': 'backspace', 'capslock': 'capslock',
    'up': 'up', 'down': 'down', 'left': 'left', 'right': 'right',
    'pgup': 'pageup', 'pgdn': 'pagedown', 'home': 'home', 'end': 'end',
    'insert': 'insert', 'delete': 'delete',
    'lbracket': 'lbracket', 'rbracket': 'rbracket',
    'semicolon': 'semicolon', 'apostrophe': 'apostrophe',
    'comma': 'comma', 'period': 'period', 'slash': 'slash',
    'backslash': 'backslash', 'minus': 'minus', 'equals': 'equals',
    'grave': 'grave',
  };

  List<Keybind> parse(String xml) {
    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(xml);
    } on XmlException catch (e) {
      throw FormatException('actionmaps.xml is not valid XML: $e');
    }

    final maps = doc.findAllElements('actionmap').toList();
    if (maps.isEmpty) {
      throw const FormatException(
        'actionmaps.xml contains no <actionmap> elements',
      );
    }

    final out = <Keybind>[];
    for (final map in maps) {
      final mapName = map.getAttribute('name') ?? '';
      for (final action in map.findElements('action')) {
        final actionName = action.getAttribute('name');
        if (actionName == null || actionName.isEmpty) continue;

        final rebinds = action.findElements('rebind').toList();
        final rawInput = _pickInput(rebinds);
        out.add(_toKeybind(actionName, mapName, rawInput));
      }
    }
    return out;
  }

  /// Prefer the first keyboard rebind, else the first rebind of any device.
  String _pickInput(List<XmlElement> rebinds) {
    String? firstAny;
    for (final r in rebinds) {
      final input = (r.getAttribute('input') ?? '').trim();
      if (input.isEmpty) continue;
      firstAny ??= input;
      if (input.startsWith('kb')) return input;
    }
    return firstAny ?? '';
  }

  Keybind _toKeybind(String action, String mapName, String rawInput) {
    if (rawInput.isEmpty) {
      return Keybind(action: action, actionMap: mapName);
    }

    final underscore = rawInput.indexOf('_');
    if (underscore <= 0) {
      return Keybind(
        action: action,
        actionMap: mapName,
        rawInput: rawInput,
        device: InputDevice.unknown,
      );
    }

    final prefix = rawInput.substring(0, underscore);
    final devKey = prefix.replaceAll(RegExp(r'\d+$'), '');
    final device = _devicePrefix[devKey] ?? InputDevice.unknown;
    final combo = rawInput.substring(underscore + 1);

    if (device != InputDevice.keyboard || combo.isEmpty) {
      return Keybind(
        action: action,
        actionMap: mapName,
        rawInput: rawInput,
        device: device,
      );
    }

    final tokens = combo
        .split('+')
        .map((t) => t.trim().toLowerCase())
        .where((t) => t.isNotEmpty)
        .map((t) => _tokenAliases[t] ?? t)
        .toList();

    final scancodes = ScancodeMap.resolve(tokens);
    return Keybind(
      action: action,
      actionMap: mapName,
      rawInput: rawInput,
      device: InputDevice.keyboard,
      keyTokens: tokens,
      scancodes: scancodes ?? const <int>[],
    );
  }
}
