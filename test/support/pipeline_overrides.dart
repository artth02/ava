import 'package:ava/domain/ship_lexicon.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Minimal ship lexicon for pipeline tests — "ship" / "nave" plus a couple of
/// names, no asset load.
Override get testShipLexiconOverride => shipLexiconProvider.overrideWith(
      (ref) async => ShipLexicon.fromJson(
        '{"generic":{"en":["ship"],"pt":["nave"]},'
        '"ships":[{"name":"Perseus","aka":["percy"]},{"name":"Gladius"}]}',
      ),
    );

/// Enable every catalogue command for the container.
Future<void> enableAllCommands(ProviderContainer c) =>
    c.read(enabledCommandsProvider.notifier).setAll(true);
