import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/secret_protector.dart';
import '../../core/platform/secret_protector_fake.dart';
import '../../core/platform/secret_protector_windows.dart';
import '../../game/data/telemetry/grpc_game_telemetry.dart';
import '../../game/domain/telemetry/game_telemetry.dart';
import '../../game/domain/telemetry/telemetry_link.dart';
import 'app_providers.dart';

final secretProtectorProvider = Provider<SecretProtector>(
  (ref) => Platform.isWindows ? WindowsSecretProtector() : FakeSecretProtector(),
);

final gameTelemetryProvider = Provider<GameTelemetry>((ref) => const GrpcGameTelemetry());

/// "Live game data", off until the pilot turns it on.
final telemetryEnabledProvider = NotifierProvider<TelemetryEnabled, bool>(TelemetryEnabled.new);

class TelemetryEnabled extends Notifier<bool> {
  @override
  bool build() => ref.watch(settingsStoreProvider).telemetryEnabled;

  Future<void> set(bool on) async {
    await ref.read(settingsStoreProvider).setTelemetryEnabled(on);
    state = on;
  }
}

/// The game's passphrase, stored protected and never logged.
final telemetryPassphraseProvider =
    NotifierProvider<TelemetryPassphrase, String?>(TelemetryPassphrase.new);

class TelemetryPassphrase extends Notifier<String?> {
  // The same passphrase saved again is a request to try again.
  @override
  bool updateShouldNotify(String? previous, String? next) => true;

  @override
  String? build() {
    final stored = ref.watch(settingsStoreProvider).telemetryPassphrase;
    if (stored == null) return null;
    try {
      return ref.watch(secretProtectorProvider).unprotect(stored);
    } on FormatException catch (e) {
      ref.read(consoleLogProvider).warning('Live game data: the saved passphrase cannot be read ($e)');
      return null;
    }
  }

  Future<void> save(String passphrase) async {
    final secret = passphrase.trim();
    if (secret.isEmpty) return;
    await ref
        .read(settingsStoreProvider)
        .setTelemetryPassphrase(ref.read(secretProtectorProvider).protect(secret));
    state = secret;
  }
}

/// The connection to the game, open only while something is watching it, the
/// switch is on and the game runs.
final telemetryProvider = StreamProvider.autoDispose<TelemetryConnection>((ref) {
  Stream<TelemetryConnection> only(TelemetryStatus status) => Stream.value(TelemetryConnection(status));

  if (!ref.watch(telemetryEnabledProvider)) return only(TelemetryStatus.off);
  final passphrase = ref.watch(telemetryPassphraseProvider);
  if (passphrase == null) return only(TelemetryStatus.passphraseNeeded);
  if (ref.watch(gameRunningProvider).value != true) return only(TelemetryStatus.gameNotRunning);
  return keepConnected(ref.watch(gameTelemetryProvider), passphrase);
});
