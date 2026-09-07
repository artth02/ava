import 'dart:io';

import 'package:ava/core/keybind/actionmaps_locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('env override is picked up and ranked first', () async {
    final dir = Directory.systemTemp.createTempSync('ava-loc');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File(p.join(dir.path, 'actionmaps.xml'))
      ..writeAsStringSync('<ActionMaps/>');

    final locator = ActionmapsLocator(
      searchRoots: const [],
      environment: {ActionmapsLocator.envVar: file.path},
    );
    final found = await locator.discover();

    expect(found, hasLength(1));
    expect(found.first.path, file.path);
    expect(found.first.source, ActionmapsSource.env);
  });

  test('scans install roots for <root>/<channel>/USER/.../actionmaps.xml',
      () async {
    final root = Directory.systemTemp.createTempSync('ava-sc');
    addTearDown(() => root.deleteSync(recursive: true));
    final live = Directory(p.join(
      root.path,
      'LIVE',
      'USER',
      'Client',
      '0',
      'Profiles',
      'default',
    ))
      ..createSync(recursive: true);
    final file = File(p.join(live.path, 'actionmaps.xml'))
      ..writeAsStringSync('<ActionMaps/>');

    final locator = ActionmapsLocator(
      searchRoots: [root.path],
      environment: const {},
    );
    final found = await locator.discover();

    expect(found.map((f) => f.path), contains(file.path));
    expect(found.firstWhere((f) => f.path == file.path).channel, 'LIVE');
  });

  test('nothing found -> empty list', () async {
    final locator = ActionmapsLocator(
      searchRoots: const ['/definitely/not/here'],
      environment: const {},
    );
    expect(await locator.discover(), isEmpty);
  });
}
