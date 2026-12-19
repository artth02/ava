import 'dart:io';

import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_open.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

/// Copies a whole corpus file into its two halves in [dir], rows untouched:
/// what the same data looks like when it's built as two files. Places that
/// nothing sits under and no shop is at go to the online half, like the ones
/// only the mining source names.
Future<UniverseFiles> splitUniverse(String wholePath, Directory dir) async {
  final files = UniverseFiles.parts(
      game: p.join(dir.path, 'game-live.sqlite'), online: p.join(dir.path, 'online.sqlite'));
  const onlinePlace = "kind <> 'system' AND id NOT IN (SELECT parent_id FROM src.locations WHERE parent_id IS NOT NULL) "
      'AND id NOT IN (SELECT location_id FROM src.shops WHERE location_id IS NOT NULL)';
  const onlineChunk = "kind IN ('prose', 'location')";

  for (final (part, path) in [(UniversePart.game, files.game!), (UniversePart.online, files.online!)]) {
    final raw = sqlite3.open(path);
    final db = UniverseDatabase(NativeDatabase.opened(raw), part: part);
    await db.corpusMeta(); // creates the tables
    raw.execute('ATTACH DATABASE ? AS src', [wholePath]);
    final online = part == UniversePart.online;
    final have = {for (final r in raw.select("SELECT name FROM src.sqlite_master WHERE type = 'table'")) r['name']};
    for (final t in db.tablesOf(part).map((t) => t.actualTableName)) {
      if (!have.contains(t)) continue; // a corpus from before game_ids
      final columns = [for (final r in raw.select('PRAGMA main.table_info($t)')) '${r['name']}'];
      final where = switch (t) {
        'locations' => online ? onlinePlace : 'NOT ($onlinePlace)',
        'lore_chunks' => online ? onlineChunk : 'NOT ($onlineChunk)',
        _ => '1',
      };
      final from = [for (final c in columns) t == 'lore_chunks' && c == 'id' && online ? 'id + $kOnlineChunkIdBase' : c];
      raw.execute('INSERT INTO main.$t (${columns.join(', ')}) SELECT ${from.join(', ')} FROM src.$t WHERE $where');
    }
    raw.execute("UPDATE corpus_meta_table SET value = (SELECT COUNT(*) FROM main.lore_chunks) WHERE key = 'chunkCount'");
    await db.close();
  }
  return files;
}
