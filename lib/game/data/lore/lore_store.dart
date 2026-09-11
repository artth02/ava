import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../objectbox.g.dart';
import 'lore_chunk.dart';

/// Thin wrapper around the ObjectBox [Store] holding lore vectors (ADR-06).
///
/// Scaffold for this build: opens/closes cleanly and exposes the box. Ingest
/// and nearest-neighbour query land with the RAG increment.
class LoreStore {
  LoreStore._(this._store);

  final Store _store;

  static Future<LoreStore> open(String baseDirectory) async {
    final dir = p.join(baseDirectory, 'lore-db');
    Directory(dir).createSync(recursive: true);
    final store = await openStore(directory: dir);
    return LoreStore._(store);
  }

  Box<LoreChunk> get chunks => _store.box<LoreChunk>();

  int get count => chunks.count();

  void close() => _store.close();
}
