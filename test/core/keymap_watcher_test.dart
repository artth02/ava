import 'dart:io';

import 'package:ava/core/keybind/keymap_watcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fires onChanged when the file mtime advances', () async {
    final file = File('${Directory.systemTemp.path}/ava-watch-${DateTime.now().microsecondsSinceEpoch}.xml')
      ..writeAsStringSync('a');
    addTearDown(() => file.existsSync() ? file.deleteSync() : null);

    var hits = 0;
    final watcher = KeymapWatcher(interval: const Duration(milliseconds: 40));
    addTearDown(watcher.stop);
    watcher.watch(file.path, () => hits++);

    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(hits, 0);

    file.setLastModifiedSync(DateTime.now().add(const Duration(seconds: 5)));
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(hits, greaterThanOrEqualTo(1));

    watcher.stop();
    expect(watcher.isWatching, isFalse);
  });
}
