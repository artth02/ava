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

/// Plays one spoken reply around the mic. With push to talk
/// (`VoiceListener.holdToTalk`) the mic hears nothing unless the key is held,
/// so it stays open and the key going down cuts the reply off. Otherwise, in
/// one of two ways:
///
///  - **closed capture** (the default): `pauseForPlayback`, speak, wait [tail]
///    for the room to go quiet, `resumeAfterPlayback`. A.V.A can never hear
///    itself, and the pilot can't interrupt it.
///  - **barge-in** (`bargeIn: true`, when the listener is running): capture
///    stays open behind a [BargeInGate] (`VoiceListener.guardPlayback`). Sound
///    over the reply only **ducks** it (to [duckVolume] of its volume) while
///    the words are heard as a normal utterance; then [interrupts] decides.
///    Words that matter (a new question, a command, "stop") cut the reply
///    off; anything else (noise, chatter, nothing recognised within
///    [hearWindow], or [transcribeWindow] once transcription started) brings
///    the volume back and guards the rest of the reply again. The gate stays
///    up through [tail] too, then normal listening resumes.
///
/// [onSpeaking] follows what the pilot hears: true while A.V.A talks, false
/// the moment it stops (for a barge-in, before the speaker has finished
/// stopping).
class SpokenReplyPlayer {
  SpokenReplyPlayer({
    required this.listener,
    this.log,
    this.interrupts,
    this.cancelled,
    this.onSound,
    this.tail = const Duration(milliseconds: 700),
    this.duckVolume = 0.2,
    this.hearWindow = const Duration(milliseconds: 2500),
    this.transcribeWindow = const Duration(seconds: 4),
  });

  final VoiceListener listener;
  final ConsoleLog? log;

  /// Whether what the pilot said over the reply should stop it. Null: any
  /// recognised words do (noise that never becomes words still doesn't).
  final bool Function(String transcript)? interrupts;

  /// Asked right before the speaker is given the reply: true says it isn't
  /// wanted any more. Getting here takes a while (closing the mic), and a
  /// [TtsSpeaker.stop] in that time finds nothing to stop.
  final bool Function()? cancelled;

  /// The reply's sound started coming out.
  final void Function()? onSound;

  /// After the reply: speaker decay and room reverb before normal listening.
  final Duration tail;

  /// The share of its volume a reply keeps while A.V.A listens to what was
  /// said over it.
  final double duckVolume;

  /// How long a ducked reply waits for the sound over it to become speech
  /// being transcribed before it carries on at full volume.
  final Duration hearWindow;

  /// How long it then waits for the transcript.
  final Duration transcribeWindow;

  Future<ReplyPlayback> play(
    TtsSpeaker speaker,
    ReplyLine line, {
    required bool bargeIn,
    void Function(bool speaking)? onSpeaking,
  }) async {
    if (listener.holdToTalk) return _playUntilHeld(speaker, line, onSpeaking);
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

  Future<ReplyPlayback> _playUntilHeld(
    TtsSpeaker speaker,
    ReplyLine line,
    void Function(bool speaking)? onSpeaking,
  ) async {
    // Already talking again: the reply would go over the pilot.
    if (listener.isHeld) return ReplyPlayback.interrupted;
    final pressed = Completer<bool>();
    final sub = listener.events.listen((e) {
      if (e is VoiceHoldStarted && !pressed.isCompleted) pressed.complete(true);
    });
    listener.replyPlaying(true);
    onSpeaking?.call(true);
    try {
      final spoken = _speak(speaker, line);
      final cut = await Future.any([spoken.then((_) => false), pressed.future]);
      if (!cut) return ReplyPlayback.finished;
      unawaited(spoken.catchError((_) {}));
      log?.info('Voice: reply cut off by the talk key');
      await speaker.stop();
      return ReplyPlayback.interrupted;
    } finally {
      listener.replyPlaying(false);
      onSpeaking?.call(false);
      await sub.cancel();
    }
  }

  Future<ReplyPlayback> _playGuarded(
    TtsSpeaker speaker,
    ReplyLine line,
    void Function(bool speaking)? onSpeaking,
  ) async {
    // Every listener event, for the barge-in and then the words after it.
    final queue = _Inbox();
    final sub = listener.events.listen(queue.add);
    var talking = true;
    void quiet() {
      if (!talking) return;
      talking = false;
      onSpeaking?.call(false);
    }

    onSpeaking?.call(true);
    final spoken = _speak(speaker, line, onStart: listener.playbackStarted);
    var done = false;
    unawaited(spoken.whenComplete(() => done = true).catchError((_) {}));
    try {
      while (true) {
        // Until the reply ends (then its tail), or sound comes over it.
        final heard = await _nextBargeIn(queue, spoken);
        if (!heard) {
          final heardInTail = await _nextBargeIn(queue, Future<void>.delayed(tail));
          // Talking in the tail: nothing left to stop, the pilot is heard.
          if (!heardInTail) await listener.endGuard();
          return ReplyPlayback.finished;
        }
        if (done) return ReplyPlayback.finished;

        await speaker.setVolume(line.volume * duckVolume);
        final said = await _wordsOver(queue);
        if (said != null && (interrupts?.call(said) ?? true)) {
          quiet();
          log?.info('Voice: reply cut off by the pilot ("$said")');
          await speaker.stop();
          return ReplyPlayback.interrupted;
        }
        log?.info(said == null
            ? 'Voice: sound over the reply, no words: carrying on'
            : 'Voice: "$said" over the reply, not for A.V.A: carrying on');
        if (done) return ReplyPlayback.finished;
        await speaker.setVolume(line.volume);
        // Guard the rest of the reply again; nothing to guard once it ended.
        if (!await listener.guardPlayback()) {
          await spoken;
          return ReplyPlayback.finished;
        }
        listener.playbackStarted();
      }
    } finally {
      await sub.cancel();
      quiet();
    }
  }

  /// True once a [VoiceBargeIn] arrives, false if [until] completes first.
  static Future<bool> _nextBargeIn(_Inbox queue, Future<void> until) async {
    final ended = until.then((_) => true, onError: (_) => true);
    while (true) {
      final e = await queue.next(until: ended);
      if (e == null) return false;
      if (e is VoiceBargeIn) return true;
    }
  }

  /// What the pilot said after a barge-in: the next transcript, or null when
  /// nothing became words. While the pilot is still talking it keeps
  /// waiting (up to [kMaxHeard]); otherwise it gives up when no transcription
  /// started within [hearWindow], when the segment the VAD closed never
  /// reached transcription (too little voice: [_kSegmentGap]), when it
  /// transcribed to nothing, or after [transcribeWindow].
  Future<String?> _wordsOver(_Inbox queue) async {
    final start = DateTime.now();
    var deadline = start.add(hearWindow);
    var transcribing = false;
    while (true) {
      final left = deadline.difference(DateTime.now());
      if (left <= Duration.zero) return null;
      final e = await queue.next(within: left);
      switch (e) {
        case null:
          return null;
        case VoiceTranscript(:final text):
          return text;
        case VoicePhaseChanged(phase: VoiceListenerPhase.hearing) when !transcribing:
          deadline = start.add(kMaxHeard);
        case VoicePhaseChanged(phase: VoiceListenerPhase.transcribing):
          transcribing = true;
          deadline = DateTime.now().add(transcribeWindow);
        case VoicePhaseChanged(phase: VoiceListenerPhase.listening):
          // Transcribed to nothing, or the VAD dropped the segment: give
          // transcription a moment to start, then carry on.
          if (transcribing) return null;
          deadline = DateTime.now().add(_kSegmentGap);
        default:
          break;
      }
    }
  }

  /// Longest the pilot can keep talking over a ducked reply before it
  /// carries on anyway.
  static const kMaxHeard = Duration(seconds: 8);

  /// After the VAD closes a segment, how long transcription has to start.
  static const _kSegmentGap = Duration(milliseconds: 600);

  Future<void> _speak(
    TtsSpeaker speaker,
    ReplyLine line, {
    void Function()? onStart,
  }) {
    if (cancelled?.call() ?? false) return Future.value();
    return speaker.speak(
      line.text,
      voiceId: line.voiceId,
      languageTag: line.languageTag,
      volume: line.volume,
      speed: line.speed,
      pitch: line.pitch,
      onStart: () {
        onStart?.call();
        onSound?.call();
      },
    );
  }
}

/// The listener's events in order, read one at a time with a way out: unlike
/// a `StreamIterator`, a read that gives up leaves nothing pending.
class _Inbox {
  final _items = <VoiceEvent>[];
  Completer<void>? _arrived;

  void add(VoiceEvent e) {
    _items.add(e);
    final arrived = _arrived;
    _arrived = null;
    arrived?.complete();
  }

  /// The next event; null when [until] completes or [within] passes first.
  Future<VoiceEvent?> next({Future<bool>? until, Duration? within}) async {
    final timeout = within == null ? null : Future<bool>.delayed(within, () => true);
    while (_items.isEmpty) {
      final arrived = (_arrived ??= Completer<void>()).future.then((_) => false);
      final gaveUp = await Future.any([arrived, ?until, ?timeout]);
      if (gaveUp && _items.isEmpty) return null;
    }
    return _items.removeAt(0);
  }
}
