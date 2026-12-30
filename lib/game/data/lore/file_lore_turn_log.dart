/// The turn log as an append-only JSON Lines file under the app's data folder.
/// A rating is its own line, so a crash mid-write loses at most the last line
/// and nothing already kept is ever rewritten, except when the file is trimmed.
library;

import 'dart:convert';
import 'dart:io';

import '../../domain/lore/lore_turn_log.dart';

/// The most turns kept; older ones go when the file is trimmed.
const kMaxLoggedTurns = 2000;

class FileLoreTurnLog implements LoreTurnLog {
  FileLoreTurnLog(this.file, {this.maxTurns = kMaxLoggedTurns}) {
    if (maxTurns < 1) throw ArgumentError.value(maxTurns, 'maxTurns', 'must be at least 1');
  }

  final File file;
  final int maxTurns;
  int _appended = 0;

  // One write at a time: appends and trims must not interleave.
  Future<void> _queue = Future.value();

  Future<void> _later(Future<void> Function() job) {
    final done = _queue.then((_) => job());
    _queue = done.catchError((Object _) {});
    return done;
  }

  @override
  Future<void> record(LoreTurnRecord turn) => _later(() async {
        await file.parent.create(recursive: true);
        await file.writeAsString('${jsonEncode(turn.toJson())}\n',
            mode: FileMode.append, flush: true);
        // Trim now and then, not on every turn: a tenth of the cap over.
        if (++_appended >= maxTurns ~/ 10 + 1) {
          _appended = 0;
          await _trim();
        }
      });

  @override
  Future<void> rate(int id, TurnVerdict verdict) => _later(() async {
        await file.parent.create(recursive: true);
        await file.writeAsString('${jsonEncode({'rate': id, 'verdict': verdict.name})}\n',
            mode: FileMode.append, flush: true);
      });

  @override
  Future<List<LoreTurnRecord>> read() => _later(() async {}).then((_) => _load());

  Future<List<LoreTurnRecord>> _load() async {
    if (!await file.exists()) return const [];
    final turns = <LoreTurnRecord>[];
    final index = <int, int>{};
    for (final line in await file.readAsLines()) {
      if (line.trim().isEmpty) continue;
      final Object? decoded;
      try {
        decoded = jsonDecode(line);
      } on FormatException {
        continue; // a line cut short by a crash
      }
      if (decoded is! Map<String, dynamic>) continue;
      final json = decoded;
      if (json.containsKey('rate')) {
        final i = index[json['rate']];
        final verdict =
            TurnVerdict.values.where((v) => v.name == json['verdict']).firstOrNull;
        if (i != null && verdict != null) turns[i] = turns[i].withVerdict(verdict);
        continue;
      }
      try {
        final turn = LoreTurnRecord.fromJson(json);
        index[turn.id] = turns.length;
        turns.add(turn);
      } on FormatException {
        continue; // an entry this version cannot read
      }
    }
    return turns;
  }

  /// Keeps the newest [maxTurns], ratings folded in.
  Future<void> _trim() async {
    final turns = await _load();
    if (turns.length <= maxTurns) return;
    final kept = turns.sublist(turns.length - maxTurns);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString('${[for (final t in kept) jsonEncode(t.toJson())].join('\n')}\n',
        flush: true);
    await tmp.rename(file.path);
  }
}
