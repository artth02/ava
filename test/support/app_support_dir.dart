import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Points `path_provider`'s application-support directory at [dir] for the
/// current test, so code that resolves `<app-support>/…` runs without the
/// platform plugin. Undone automatically when the test ends.
void mockAppSupportDir(Directory dir) {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async => dir.path);
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
}
