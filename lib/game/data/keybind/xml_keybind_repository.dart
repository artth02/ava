import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;

import '../../../core/logging/console_log.dart';
import '../../domain/entities/keybind.dart';
import '../../domain/repositories/keybind_repository.dart';
import 'actionmaps_xml_parser.dart';

/// [KeybindRepository] backed by a Star Citizen `actionmaps.xml` file.
///
/// [source] is either a bundled asset key (default: the sample shipped in
/// `assets/game/samples/`) or, when [fromAsset] is false, an absolute filesystem
/// path to the player's live file.
class XmlKeybindRepository implements KeybindRepository {
  XmlKeybindRepository({
    this.source = 'assets/game/samples/actionmaps.sample.xml',
    this.fromAsset = true,
    this.log,
    ActionmapsXmlParser? parser,
  }) : _parser = parser ?? const ActionmapsXmlParser();

  final String source;
  final bool fromAsset;
  final ConsoleLog? log;
  final ActionmapsXmlParser _parser;

  List<Keybind> _binds = const <Keybind>[];
  Map<String, Keybind> _byAction = const <String, Keybind>{};

  @override
  Future<void> load() async {
    final String xml;
    if (fromAsset) {
      xml = await rootBundle.loadString(source);
    } else {
      final file = File(source);
      if (!file.existsSync()) {
        throw StateError('actionmaps.xml not found at "$source"');
      }
      xml = await file.readAsString();
    }

    _binds = _parser.parse(xml);
    _byAction = <String, Keybind>{for (final b in _binds) b.action: b};

    final injectable = _binds.where((b) => b.isInjectable).length;
    log?.success(
      'Loaded ${_binds.length} bindings from $source '
      '($injectable injectable)',
    );
  }

  @override
  List<Keybind> all() => List<Keybind>.unmodifiable(_binds);

  @override
  Keybind? byAction(String scBinding) => _byAction[scBinding];

  @override
  List<Keybind> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all();
    return _binds
        .where((b) =>
            b.action.toLowerCase().contains(q) ||
            b.rawInput.toLowerCase().contains(q) ||
            b.actionMap.toLowerCase().contains(q))
        .toList(growable: false);
  }
}
