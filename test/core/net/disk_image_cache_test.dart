import 'dart:io';

import 'package:ava/core/net/disk_image_cache.dart';
import 'package:flutter_test/flutter_test.dart';

class _Fetcher implements ImageFetcher {
  _Fetcher({this.fail = false});

  final bool fail;
  final asked = <Uri>[];

  @override
  Future<List<int>> get(Uri url) async {
    asked.add(url);
    if (fail) throw const SocketException('offline');
    return [1, 2, 3];
  }
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('ava_images_'));
  tearDown(() => dir.deleteSync(recursive: true));

  const url = 'https://media.starcitizen.tools/thumb/gladius.webp';

  test('fetched once, then the file on disk (this run and the next)', () async {
    final fetcher = _Fetcher();
    final cache = DiskImageCache(dir: dir, fetcher: fetcher);
    final first = await cache.file(url);
    expect(first!.readAsBytesSync(), [1, 2, 3]);
    expect((await cache.file(url))!.path, first.path);
    expect(fetcher.asked, hasLength(1));

    final nextRun = _Fetcher();
    expect((await DiskImageCache(dir: dir, fetcher: nextRun).file(url))!.path, first.path);
    expect(nextRun.asked, isEmpty);
    expect(dir.listSync().where((f) => f.path.endsWith('.part')), isEmpty);
  });

  test('a failed fetch is null and not retried this run', () async {
    final fetcher = _Fetcher(fail: true);
    final cache = DiskImageCache(dir: dir, fetcher: fetcher);
    expect(await cache.file(url), isNull);
    expect(await cache.file(url), isNull);
    expect(fetcher.asked, hasLength(1));
  });

  test('only https links are fetched', () async {
    final fetcher = _Fetcher();
    final cache = DiskImageCache(dir: dir, fetcher: fetcher);
    expect(await cache.file('http://example.com/a.png'), isNull);
    expect(await cache.file('not a link'), isNull);
    expect(fetcher.asked, isEmpty);
  });

  test('file names: stable per link, distinct across links, the extension kept', () {
    final a = DiskImageCache.cacheName(url);
    expect(DiskImageCache.cacheName(url), a);
    expect(DiskImageCache.cacheName('$url?v=2'), isNot(a));
    expect(a, matches(RegExp(r'^[0-9a-f]{16}\.webp$')));
    expect(DiskImageCache.cacheName('https://x.test/picture'), endsWith('.img'));
  });
}
