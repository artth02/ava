/// Downloads one published file and unpacks it beside the ones in use.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'corpus_index.dart';

/// Why data couldn't be fetched, in words for the pilot. Trying again later
/// may work.
class CorpusFetchFailed implements Exception {
  const CorpusFetchFailed(this.reason);
  final String reason;

  @override
  String toString() => reason;
}

class CorpusFetcher {
  CorpusFetcher(this._client, this._base);

  final http.Client _client;
  final Uri _base;

  /// For an answer to start, and between two pieces of it.
  static const timeout = Duration(seconds: 30);

  /// The index as text, or null when it is still the one [etag] names.
  Future<({String body, String? etag})?> index({String? etag}) => _reaching(() async {
        final res = await _client
            .get(_base.resolve('index.json'), headers: {'If-None-Match': ?etag}).timeout(timeout);
        return switch (res.statusCode) {
          200 => (body: utf8.decode(res.bodyBytes), etag: res.headers['etag']),
          304 => null,
          // Nothing published yet, or the site is between deploys.
          404 => throw const CorpusFetchFailed('no game data is published yet'),
          final code => throw CorpusFetchFailed('the update site answered HTTP $code'),
        };
      });

  /// [f]'s database at [target], checked against its hash. A download cut off
  /// goes on where it stopped, next time too; one that arrived whole but wrong
  /// starts over. Already there and right: nothing is downloaded.
  Future<void> fetch(PublishedFile f, String target, {void Function(int received)? onProgress}) async {
    if (File(target).existsSync()) {
      if (await _checkApart(target, f.databaseBytes, f.databaseSha256)) {
        onProgress?.call(f.bytes);
        return;
      }
      File(target).deleteSync();
    }
    Directory(File(target).parent.path).createSync(recursive: true);
    final part = File('$target.gz.part');
    if (!part.existsSync() || part.lengthSync() != f.bytes) await _reaching(() => _download(f, part, onProgress));
    final ok = await _unpackApart(part.path, f.sha256, target, f.databaseSha256, f.databaseBytes);
    part.deleteSync();
    if (!ok) throw const CorpusFetchFailed('the download arrived damaged');
  }

  Future<void> _download(PublishedFile f, File part, void Function(int received)? onProgress) async {
    var received = part.existsSync() ? part.lengthSync() : 0;
    if (received >= f.bytes) received = 0;
    final request = http.Request('GET', _base.resolve(f.path))
      // The bytes as published: a range of anything else wouldn't join up.
      ..headers['Accept-Encoding'] = 'identity';
    if (received > 0) request.headers['Range'] = 'bytes=$received-';
    final res = await _client.send(request).timeout(timeout);
    final resumed = res.statusCode == 206 && (res.headers['content-range'] ?? '').startsWith('bytes $received-');
    if (res.statusCode != 200 && !resumed) {
      unawaited(res.stream.listen(null).cancel());
      if (received > 0 && part.existsSync()) part.deleteSync();
      throw CorpusFetchFailed('the update site answered HTTP ${res.statusCode} for the game data');
    }
    if (!resumed) received = 0;
    final sink = part.openWrite(mode: resumed ? FileMode.append : FileMode.write);
    try {
      await for (final chunk in res.stream.timeout(timeout)) {
        received += chunk.length;
        if (received > f.bytes) break;
        sink.add(chunk);
        onProgress?.call(received);
      }
    } finally {
      await sink.close();
    }
    if (received > f.bytes) {
      part.deleteSync();
      throw const CorpusFetchFailed('the update site sent something else than the game data');
    }
    if (received < f.bytes) throw const CorpusFetchFailed('the download was cut off');
  }

  /// [call], with any way of not reaching the site said in plain words.
  Future<T> _reaching<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on TimeoutException {
      throw const CorpusFetchFailed('the update site didn\'t answer');
    } on http.ClientException {
      throw const CorpusFetchFailed('the update site can\'t be reached, check your internet connection');
    } on SocketException {
      throw const CorpusFetchFailed('the update site can\'t be reached, check your internet connection');
    } on HandshakeException {
      throw const CorpusFetchFailed('the update site can\'t be reached safely');
    } on FileSystemException catch (e) {
      throw CorpusFetchFailed('it can\'t be saved on this computer (${e.osError?.message ?? e.message})');
    }
  }
}

// On an isolate of their own: 57 MB to hash and unpack would freeze the window.
// Functions of their own too, so the closures sent carry nothing else along.
Future<bool> _checkApart(String path, int bytes, String sha) => Isolate.run(() => _isIntact(path, bytes, sha));
Future<bool> _unpackApart(String packed, String packedSha, String target, String sha, int bytes) =>
    Isolate.run(() => _unpack(packed, packedSha, target, sha, bytes));

Future<bool> _isIntact(String path, int bytes, String sha) async {
  final file = File(path);
  return file.lengthSync() == bytes && '${await sha256.bind(file.openRead()).first}' == sha;
}

/// [packed] unpacked to [target] when both hashes hold; false, and nothing at
/// [target], when one doesn't.
Future<bool> _unpack(String packed, String packedSha, String target, String sha, int bytes) async {
  if ('${await sha256.bind(File(packed).openRead()).first}' != packedSha) return false;
  final next = File('$target.new');
  try {
    var size = 0;
    final sink = next.openWrite();
    try {
      await for (final chunk in File(packed).openRead().transform(gzip.decoder)) {
        size += chunk.length;
        if (size > bytes) return false;
        sink.add(chunk);
      }
    } finally {
      await sink.close();
    }
    if (!await _isIntact(next.path, bytes, sha)) return false;
    next.renameSync(target);
    return true;
  } on FormatException {
    return false;
  } finally {
    if (next.existsSync()) next.deleteSync();
  }
}
