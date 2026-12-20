import 'dart:convert';
import 'dart:io';

import '../../domain/telemetry/worn_gear.dart';

/// Follows `Game.log` as the game writes it: what is worn, each time it
/// changes. The game starts a new, shorter log at launch. Cancel to stop.
Stream<WornGear> watchWornGear(String path, {Duration every = const Duration(seconds: 2)}) async* {
  var reader = WornGearReader();
  var offset = 0;
  WornGear? last;
  while (true) {
    try {
      final file = File(path);
      final length = await file.length();
      if (length < offset) {
        reader = WornGearReader();
        offset = 0;
      }
      if (length > offset) {
        // Only whole lines; the rest is read next time.
        var rest = <int>[];
        await for (final chunk in file.openRead(offset, length)) {
          rest.addAll(chunk);
          final end = rest.lastIndexOf(0x0A) + 1;
          if (end == 0) continue;
          const LineSplitter().convert(utf8.decode(rest.sublist(0, end), allowMalformed: true)).forEach(reader.add);
          offset += end;
          rest = rest.sublist(end);
        }
      }
    } on FileSystemException {
      // Not there yet, or being replaced: try again.
    }
    final worn = reader.worn;
    if (last == null || !_same(last, worn)) yield last = worn;
    await Future<void>.delayed(every);
  }
}

bool _same(WornGear a, WornGear b) =>
    a.length == b.length && a.keys.every((slot) => b.containsKey(slot) && a[slot] == b[slot]);
