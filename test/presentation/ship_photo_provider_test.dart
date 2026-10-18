import 'dart:convert';
import 'dart:io';

import 'package:ava/presentation/providers/hangar_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A 3 x 2 PNG.
const _png = 'iVBORw0KGgoAAAANSUhEUgAAAAMAAAACCAYAAACddGYaAAAAEklEQVR42mNk+M9Qz8DAwMgABxkCAfK3bWsAAAAASUVORK5CYII=';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the banner photo comes with its own pixel size, so it is never shown larger', () async {
    final dir = await Directory.systemTemp.createTemp('ship_photo');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/ship.png')..writeAsBytesSync(base64Decode(_png));
    final container = ProviderContainer(overrides: [
      entityPictureProvider.overrideWith((ref, key) async => file),
    ]);
    addTearDown(container.dispose);

    final photo = await container.read(shipPhotoProvider('AEGS_Gladius').future);
    expect(photo?.file.path, file.path);
    expect((photo?.width, photo?.height), (3, 2));
  });

  test('no photo, nothing to size', () async {
    final container = ProviderContainer(overrides: [
      entityPictureProvider.overrideWith((ref, key) async => null),
    ]);
    addTearDown(container.dispose);
    expect(await container.read(shipPhotoProvider('AEGS_Gladius').future), isNull);
  });
}
