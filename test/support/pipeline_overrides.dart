import 'package:ava/core/platform/focus_guard_fake.dart';
import 'package:ava/game/domain/ship_lexicon.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Minimal ship lexicon for pipeline tests — "ship" / "nave" plus a couple of
/// names, no asset load.
Override get testShipLexiconOverride => shipLexiconProvider.overrideWith(
      (ref) async => ShipLexicon.fromJson(
        '{"generic":["ship"],'
        '"ships":[{"name":"Perseus","aka":["percy"]},{"name":"Gladius"}]}',
      ),
    );

/// Force the pipeline's focus gate open. Without this the real provider hands
/// back `WindowsFocusGuard` on a Windows host, which blocks every injection
/// because StarCitizen.exe isn't the foreground window under the test runner.
Override get testFocusGuardOverride =>
    focusGuardProvider.overrideWithValue(FakeFocusGuard());

/// Enable every catalogue command for the container.
Future<void> enableAllCommands(ProviderContainer c) =>
    c.read(enabledCommandsProvider.notifier).setAll(true);
