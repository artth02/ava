import 'dart:async';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/voice_listener.dart';
import '../../game/domain/loadout/personal_loadout.dart';
import '../../game/domain/spoken_form.dart';
import '../../game/domain/telemetry/destination_guide.dart';
import '../../game/domain/telemetry/game_telemetry.dart';
import '../../game/domain/telemetry/spoken_warnings.dart';
import '../../game/domain/telemetry/warning_announcer.dart';
import '../../game/domain/telemetry/warning_kinds.dart';
import 'app_providers.dart';
import 'chat_providers.dart';
import 'countermeasure_load_provider.dart';
import 'listening_providers.dart';
import 'persona_providers.dart';
import 'spoken_warning_kinds_provider.dart';
import 'voice_providers.dart';
import 'wearing_providers.dart';

/// "Spoken warnings", off until the pilot turns it on.
final spokenWarningsEnabledProvider =
    NotifierProvider<SpokenWarningsEnabled, bool>(SpokenWarningsEnabled.new);

class SpokenWarningsEnabled extends Notifier<bool> {
  @override
  bool build() => ref.watch(settingsStoreProvider).spokenWarnings;

  Future<void> set(bool on) async {
    await ref.read(settingsStoreProvider).setSpokenWarnings(on);
    state = on;
  }
}

/// Puts each warning in the chat and says it. A new one starts with each switch
/// on, so what is wrong then is said.
final warningAnnouncerProvider = Provider<WarningAnnouncer?>((ref) {
  if (!ref.watch(spokenWarningsEnabledProvider)) return null;
  final announcer = WarningAnnouncer(
    watch: WarningWatch(),
    // Read when a warning is said, so switching the persona applies at once.
    themed: (warning) => ref.read(personaProvider)?.warning(warning),
    say: (line) {
      final said = LiveWarningSaid(line);
      ref.read(chatLogProvider.notifier).add(said);
      // Said as the Play button says it (letters for "ETA", units as words).
      unawaited(ref.read(confirmationSpeakerProvider).speak(spokenForm(line), of: said));
    },
    busy: () =>
        ref.read(spokenReplyProvider) != null ||
        ref.read(talkHeldProvider) ||
        switch (ref.read(voicePipelineProvider).phase) {
          VoiceListenerPhase.hearing || VoiceListenerPhase.transcribing => true,
          VoiceListenerPhase.listening || VoiceListenerPhase.stopped => false,
        },
  );
  ref.onDispose(announcer.reset);
  return announcer;
});

/// What is known about the places the pilot may head for.
final destinationGuideProvider = FutureProvider<DestinationGuide>((ref) async =>
    DestinationGuide.fromJson(await rootBundle.loadString('assets/game/data/sc_destinations.json')));

/// Checks a new frame for something to say.
void watchForWarnings(Ref ref, LiveState state) {
  final announcer = ref.read(warningAnnouncerProvider);
  if (announcer == null) return;
  final wearing = ref.read(wearingProvider).value;
  final load = ref.read(countermeasureLoadProvider);
  final on = ref.read(spokenWarningKindsProvider);
  final due = announcer.watch.update(
    state,
    rated: wearing?.stats?.temperature,
    // Only a helmet the log shows taken off: an unknown one says nothing.
    helmetOff: wearing != null &&
        wearing.pieces.containsKey(BodySlot.helmet) &&
        wearing.pieces[BodySlot.helmet] == null,
    fullFlares: load?.flares ?? 0,
    fullNoise: load?.noise ?? 0,
    destinations: ref.read(destinationGuideProvider).value,
  );
  // A warning switched off is still watched, so switching it on later says
  // only what has gone wrong since.
  announcer.announce([
    for (final warning in due)
      if (on.contains(WarningKind.of(warning.key))) warning,
  ]);
}
