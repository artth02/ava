/// `installed.json` in the app's `universe/` folder: which downloaded game
/// data files are in use. Files are named by what they hold and never change
/// once written, so switching to new data is one small write of this file:
/// it either happened or it didn't.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// The files the game data comes in. The online half is served as two:
/// prices and mining spots, new every day, and the articles with their
/// embeddings, new about once a month and most of its size.
enum DataFile { game, online, articles }

/// One downloaded file in use, or kept to go back to.
class InstalledFile {
  const InstalledFile({required this.file, required this.sha256, required this.gameVersion});

  factory InstalledFile.fromJson(Map<String, dynamic> json) {
    final file = json['file'] as String;
    if (p.basename(file) != file) throw FormatException('not a file name', file);
    return InstalledFile(file: file, sha256: json['sha256'] as String, gameVersion: json['gameVersion'] as String);
  }

  /// Its name in the folder.
  final String file;

  /// Of the database, as published.
  final String sha256;
  final String gameVersion;

  Map<String, dynamic> toJson() => {'file': file, 'sha256': sha256, 'gameVersion': gameVersion};
}

class InstalledData {
  const InstalledData({this.current = const {}, this.previous = const {}, this.rejected = const []});

  /// By [dataKey].
  final Map<String, InstalledFile> current;

  /// The game file before the current one, by [dataKey]: "Restore previous
  /// version". Prices and articles have none: yesterday's are no use.
  final Map<String, InstalledFile> previous;

  /// Databases (SHA-256) not to install again: they didn't open, or the pilot
  /// went back from them. Newest last.
  final List<String> rejected;

  static const _format = 1;
  static const _kRejectedKept = 20;

  static File _file(String dir) => File(p.join(dir, 'installed.json'));

  /// What [dir] has in use; nothing when nothing was ever downloaded. An
  /// unreadable file counts as nothing too: the data is fetched again.
  static InstalledData read(String dir) {
    final file = _file(dir);
    if (!file.existsSync()) return const InstalledData();
    try {
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      if (json['format'] != _format) return const InstalledData();
      Map<String, InstalledFile> files(String key) => {
            for (final MapEntry(:key, :value) in (json[key] as Map<String, dynamic>).entries)
              key: InstalledFile.fromJson(value as Map<String, dynamic>),
          };
      return InstalledData(
        current: files('current'),
        previous: files('previous'),
        rejected: (json['rejected'] as List).cast<String>().toList(),
      );
    } on FormatException {
      return const InstalledData();
    } on TypeError {
      return const InstalledData();
    } on FileSystemException {
      return const InstalledData();
    }
  }

  /// Written beside the old one and moved over it, so a crash leaves one or
  /// the other whole.
  void write(String dir) {
    Directory(dir).createSync(recursive: true);
    Map<String, dynamic> files(Map<String, InstalledFile> m) => {for (final e in m.entries) e.key: e.value.toJson()};
    final next = File('${_file(dir).path}.new')
      ..writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert({
            'format': _format,
            'current': files(current),
            'previous': files(previous),
            'rejected': rejected.length <= _kRejectedKept ? rejected : rejected.sublist(rejected.length - _kRejectedKept),
          }),
          flush: true);
    next.renameSync(_file(dir).path);
  }

  InstalledData copyWith({
    Map<String, InstalledFile>? current,
    Map<String, InstalledFile>? previous,
    List<String>? rejected,
  }) =>
      InstalledData(
        current: current ?? this.current,
        previous: previous ?? this.previous,
        rejected: rejected ?? this.rejected,
      );
}

/// "game-live", "online", "articles": a file's key in [InstalledData] and the
/// start of its name.
String dataKey(DataFile kind, {required String channel}) => kind == DataFile.game ? 'game-$channel' : kind.name;
