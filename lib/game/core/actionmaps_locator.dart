import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// A discovered Star Citizen control-binding file.
class ActionmapsFile {
  const ActionmapsFile({
    required this.path,
    required this.channel,
    required this.modified,
    this.source = ActionmapsSource.discovered,
  });

  final String path;

  /// Game channel the file belongs to (`LIVE`, `PTU`, …) or `''` when unknown
  /// (env override / manual pick).
  final String channel;
  final DateTime modified;
  final ActionmapsSource source;

  @override
  String toString() => 'ActionmapsFile($channel: $path)';
}

enum ActionmapsSource { env, discovered }

/// Finds the player's live `actionmaps.xml`.
///
/// The game writes it to
/// `<install>\<CHANNEL>\USER\Client\0\Profiles\default\actionmaps.xml`. This
/// locator scans likely install roots on Windows; on other platforms only the
/// `AVA_SC_ACTIONMAPS` environment override applies (dev + tests).
class ActionmapsLocator {
  ActionmapsLocator({
    List<String>? searchRoots,
    Map<String, String>? environment,
  })  : _rootsOverride = searchRoots,
        _env = environment ?? Platform.environment;

  static const _channels = ['LIVE', 'PTU', 'EPTU', 'HOTFIX', 'TECH-PREVIEW'];
  static const _relPath = r'USER\Client\0\Profiles\default\actionmaps.xml';
  static const envVar = 'AVA_SC_ACTIONMAPS';

  final List<String>? _rootsOverride;
  final Map<String, String> _env;

  /// All candidates, newest first. An [envVar] file is always first.
  Future<List<ActionmapsFile>> discover() async {
    final out = <ActionmapsFile>[];

    final envPath = _env[envVar]?.trim();
    if (envPath != null && envPath.isNotEmpty) {
      final f = File(envPath);
      if (f.existsSync()) {
        out.add(ActionmapsFile(
          path: f.path,
          channel: '',
          modified: f.statSync().modified,
          source: ActionmapsSource.env,
        ));
      }
    }

    for (final root in _installRoots()) {
      for (final channel in _channels) {
        final path = p.joinAll([root, channel, ..._relPath.split(r'\')]);
        final f = File(path);
        if (!f.existsSync()) continue;
        if (out.any((e) => p.equals(e.path, f.path))) continue;
        out.add(ActionmapsFile(
          path: f.path,
          channel: channel,
          modified: f.statSync().modified,
        ));
      }
    }

    out.sort((a, b) {
      if (a.source != b.source) {
        return a.source == ActionmapsSource.env ? -1 : 1;
      }
      return b.modified.compareTo(a.modified);
    });
    return out;
  }

  /// Each channel's `Game.log`, the one written last first.
  List<String> gameLogs() {
    final found = [
      for (final root in _installRoots())
        for (final channel in _channels)
          if (File(p.join(root, channel, 'Game.log')) case final file when file.existsSync()) file,
    ]..sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
    return [for (final file in found) file.path];
  }

  Iterable<String> _installRoots() sync* {
    if (_rootsOverride != null) {
      yield* _rootsOverride;
      return;
    }
    if (!Platform.isWindows) return;

    final seen = <String>{};
    String? norm(String? path) {
      if (path == null || path.trim().isEmpty) return null;
      final n = p.normalize(path.trim());
      return seen.add(n.toLowerCase()) ? n : null;
    }

    // RSI launcher remembers the library folder.
    for (final lib in _launcherLibraryFolders()) {
      final r = norm(p.join(lib, 'StarCitizen'));
      if (r != null) yield r;
    }

    final pf = _env['ProgramFiles'] ?? r'C:\Program Files';
    for (final base in [
      p.join(pf, 'Roberts Space Industries', 'StarCitizen'),
    ]) {
      final r = norm(base);
      if (r != null) yield r;
    }

    for (final drive in ['C', 'D', 'E', 'F', 'G', 'H']) {
      for (final tail in [
        r'Program Files\Roberts Space Industries\StarCitizen',
        r'Roberts Space Industries\StarCitizen',
        r'Games\StarCitizen',
        r'Games\Roberts Space Industries\StarCitizen',
        r'StarCitizen',
      ]) {
        final r = norm('$drive:\\$tail');
        if (r != null) yield r;
      }
    }
  }

  Iterable<String> _launcherLibraryFolders() sync* {
    final appData = _env['APPDATA'];
    if (appData == null) return;
    for (final name in ['launcher-settings.json', 'settings.json']) {
      final f = File(p.join(appData, 'rsilauncher', name));
      if (!f.existsSync()) continue;
      try {
        final json = jsonDecode(f.readAsStringSync());
        final v = _deepFind(json, const {
          'library-folder',
          'libraryFolder',
          'librarypath',
          'libraryPath',
        });
        if (v is String && v.trim().isNotEmpty) yield v.trim();
      } catch (_) {
        // malformed settings — skip
      }
    }
  }

  Object? _deepFind(Object? node, Set<String> keys) {
    if (node is Map) {
      for (final entry in node.entries) {
        if (keys.contains(entry.key)) return entry.value;
        final nested = _deepFind(entry.value, keys);
        if (nested != null) return nested;
      }
    } else if (node is List) {
      for (final item in node) {
        final nested = _deepFind(item, keys);
        if (nested != null) return nested;
      }
    }
    return null;
  }
}
