/// Pictures fetched once over https and kept on disk: the first time a
/// link is asked for, its bytes are downloaded into [DiskImageCache.dir]; every
/// later ask (this run or the next) is the file. A link that fails is not
/// retried until the next run, and a caller never waits on anything but
/// its own link.
library;

import 'dart:async';
import 'dart:io';

/// Gets the bytes behind a link (a fake in tests).
abstract interface class ImageFetcher {
  Future<List<int>> get(Uri url);
}

class HttpImageFetcher implements ImageFetcher {
  HttpImageFetcher({Duration timeout = const Duration(seconds: 15)}) : _timeout = timeout;

  final Duration _timeout;

  /// Nothing bigger is a thumbnail.
  static const int maxBytes = 8 * 1024 * 1024;

  @override
  Future<List<int>> get(Uri url) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final response = await (await client.getUrl(url)).close().timeout(_timeout);
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode}', uri: url);
      }
      final bytes = <int>[];
      await for (final chunk in response.timeout(_timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > maxBytes) throw HttpException('over $maxBytes bytes', uri: url);
      }
      return bytes;
    } finally {
      client.close(force: true);
    }
  }
}

class DiskImageCache {
  DiskImageCache({required this.dir, required ImageFetcher fetcher}) : _fetcher = fetcher;

  final Directory dir;
  final ImageFetcher _fetcher;
  final _pending = <String, Future<File?>>{};
  final _failed = <String>{};

  /// The file holding [url]'s picture, fetching it the first time; null
  /// when it can't be had (not https, or the fetch failed).
  Future<File?> file(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || _failed.contains(url)) return Future.value();
    return _pending[url] ??= _load(uri, url);
  }

  Future<File?> _load(Uri uri, String url) async {
    final target = File('${dir.path}${Platform.pathSeparator}${cacheName(url)}');
    if (target.existsSync()) return target;
    try {
      final bytes = await _fetcher.get(uri);
      if (bytes.isEmpty) throw const FormatException('empty picture');
      dir.createSync(recursive: true);
      final part = File('${target.path}.part');
      await part.writeAsBytes(bytes, flush: true);
      await part.rename(target.path);
      return target;
    } catch (_) {
      _failed.add(url);
      _pending.remove(url);
      return null;
    }
  }

  /// A file name for [url]: a hash of the whole link (FNV-1a, 64 bit) and
  /// the link's own extension, so two pictures never share a file.
  static String cacheName(String url) {
    // Dart's native int is 64-bit two's complement: the multiply wraps.
    var hash = 0xcbf29ce484222325;
    for (final unit in url.codeUnits) {
      hash ^= unit;
      hash *= 0x100000001b3;
    }
    String half(int v) => v.toRadixString(16).padLeft(8, '0');
    final path = Uri.tryParse(url)?.path ?? '';
    final dot = path.lastIndexOf('.');
    final ext = dot < 0 ? '' : path.substring(dot).toLowerCase();
    final safeExt = RegExp(r'^\.[a-z0-9]{1,5}$').hasMatch(ext) ? ext : '.img';
    return '${half(hash >>> 32)}${half(hash & 0xFFFFFFFF)}$safeExt';
  }
}
