import 'dart:async';
import 'dart:io';

import 'package:ava/game/data/telemetry/game_log_watcher.dart';
import 'package:ava/game/domain/loadout/personal_loadout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('follows the log as it grows and starts over with a new one', () async {
    final dir = await Directory.systemTemp.createTemp('ava_log');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/Game.log');
    const login = '<AccountLoginCharacterStatus_Character> Character: x - name Tester - state Y\n';
    const helmet = '<AttachmentReceived> Player[Tester] Attachment[h_2, h, 2] Status[persistent] Port[Armor_Helmet]\n';
    await file.writeAsString(login);

    final seen = StreamIterator(watchWornGear(file.path, every: const Duration(milliseconds: 10)));
    addTearDown(seen.cancel);
    Future<Object> next() async {
      expect(await seen.moveNext().timeout(const Duration(seconds: 5)), isTrue);
      return seen.current;
    }

    expect(await next(), isEmpty);
    // Half a line is left for later.
    await file.writeAsString(helmet.substring(0, 40), mode: FileMode.append);
    await file.writeAsString(helmet.substring(40), mode: FileMode.append);
    expect(await next(), {BodySlot.helmet: 'h'});
    await file.writeAsString(login);
    expect(await next(), isEmpty);
  });
}
