import 'dart:async';

import '../logging/console_log.dart';
import 'tts_speaker.dart';
import 'voice_listener.dart';

/// How a spoken reply ended.
enum ReplyPlayback {
  /// Played to the end (or the speaker gave up quietly).
  finished,

  /// The pilot talked over it and it was cut off.
  interrupted,
}

/// What [SpokenReplyPlayer.play] asks the speaker to say, and how.
typedef ReplyLine = ({
  String text,
  String voiceId,
  String languageTag,
  double volume,
  double speed,
  double pitch,
});

/// Plays one spoken reply around the mic, in one of two ways:
///
///  - **closed capture** (the default): `pauseForPlayback`, speak, wait [tail]
///    for the room to go quiet, `resumeAfterPlayback`. A.V.A can never hear
///    itself, and the pilot can't interrupt it.
///  - **barge-in** (`bargeIn: true`, when the listener is running): capture
///    stays open behind a [BargeInGate] (`VoiceListener.guardPlayback`). The
///    pilot talking over the reply stops the speaker at once and is heard as a
///    normal utterance; otherwise the gate stays up through [tail] too, then
///    normal listening resumes.
///
/// [onSpeaking] follows what the pilot hears: true while A.V.A talks, false
/// the moment it stops (for a barge-in, before the speaker has finished
/// stopping).
class SpokenReplyPlayer {
  SpokenReplyPlayer({
    required this.listener,
    this.log,
    this.tail = const Duration(milliseconds: 700),
  });

  final VoiceListener listener;
  final ConsoleLog? log;

  /// After the reply: speaker decay and room reverb before normal listening.
  final Duration tail;

  Future<ReplyPlayback> play(
    TtsSpeaker speaker,
    ReplyLine line, {
    required bool bargeIn,
    void Function(bool speaking)? onSpeaking,
  }) async {
    if (bargeIn && await listener.guardPlayback()) {
      return _playGuarded(speaker, line, onSpeaking);
    }
    await listener.pauseForPlayback();
    onSpeaking?.call(true);
    try {
      await _speak(speaker, line);
    } finally {
      await Future<void>.delayed(tail);
      await listener.resumeAfterPlayback();
      onSpeaking?.call(false);
    }
    return ReplyPlayback.finished;
  }

  Future<ReplyPlayback> _playGuarded(
    TtsSpeaker speaker,
    ReplyLine line,
    void Function(bool speaking)? onSpeaking,
  ) async {
    final interrupted = Completer<void>();
    final sub = listener.events.listen((e) {
      if (e is VoiceBargeIn && !interrupted.isCompleted) interrupted.complete();
    });
    var talking = true;
    void quiet() {
      if (!talking) return;
      talking = false;
      onSpeaking?.call(false);
    }

    onSpeaking?.call(true);
    try {
      final spoken = _speak(speaker, line, onStart: listener.playbackStarted);
      final cut = await Future.any([
        spoken.then((_) => false),
        interrupted.future.then((_) => true),
      ]);
      if (!cut) {
        final cutInTail = await Future.any([
          Future<void>.delayed(tail).then((_) => false),
          interrupted.future.then((_) => true),
        ]);
        // Talking in the tail: nothing left to stop, the pilot is heard.
        if (!cutInTail) await listener.endGuard();
        return ReplyPlayback.finished;
      }
      quiet();
      log?.info('Voice: reply cut off by the pilot');
      await speaker.stop();
      // Its future ends on stop; never leave an error from it unhandled.
      unawaited(spoken.catchError((_) {}));
      return ReplyPlayback.interrupted;
    } finally {
      await sub.cancel();
      quiet();
    }
  }

  Future<void> _speak(
    TtsSpeaker speaker,
    ReplyLine line, {
    void Function()? onStart,
  }) => speaker.speak(
    line.text,
    voiceId: line.voiceId,
    languageTag: line.languageTag,
    volume: line.volume,
    speed: line.speed,
    pitch: line.pitch,
    onStart: onStart,
  );
}
