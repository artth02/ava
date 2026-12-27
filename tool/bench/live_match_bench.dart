/// Which live question the local model hears in wordings it wasn't given.
///
///   flutter run -d windows --profile -t tool/bench/live_match_bench.dart
///
/// Writes reports/live_match.txt. A Flutter entrypoint because the model only
/// runs inside one.
library;

import 'dart:io';

import 'package:ava/core/ml/text_embedder.dart';
import 'package:ava/game/data/intent/live_topic_matcher.dart';
import 'package:ava/game/domain/telemetry/live_questions.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

const _cases = <(String, LiveTopic?)>[
  ('how is my bird holding up', LiveTopic.ship),
  ('what shape is my ship in', LiveTopic.ship),
  ('do i need to refuel', LiveTopic.fuel),
  ('how much juice do i have left', LiveTopic.fuel),
  ('are my shields still up', LiveTopic.shields),
  ('did we take any damage', LiveTopic.hull),
  ('how beat up is my ship', LiveTopic.hull),
  ('did i put the gear down', LiveTopic.gear),
  ('are my doors shut', LiveTopic.doors),
  ('what is my location', LiveTopic.where),
  ('which moon am i standing on', LiveTopic.where),
  ('is it safe to breathe here', LiveTopic.air),
  ('do i need my helmet here', LiveTopic.air),
  ('what is it like outside', LiveTopic.conditions),
  ('is it freezing here', LiveTopic.conditions),
  ('what have i got equipped', LiveTopic.wearing),
  ('what am i dressed in', LiveTopic.wearing),
  ('which armor am i running', LiveTopic.wearing),
  ('what are my vitals', LiveTopic.vitals),
  ('am i bleeding out', LiveTopic.vitals),
  ('when are we getting there', LiveTopic.trip),
  ('how much longer is our flight', LiveTopic.trip),
  ('what is my next task', LiveTopic.contract),
  ('remind me what i have to do', LiveTopic.contract),
  ('what ships do i have', null),
  ('what have i got in my hangar', null),
  ('what armor should i get', null),
  ('what is my best option for mining', null),
  ('how much quantainium do i have', null),
  ('where can i refuel my ship', null),
  ('how much fuel does my arrow hold', null),
  ('what guns are on my gladius', null),
  ('where can i repair my hull', null),
  ('what shields fit my ship', null),
  ('where can i buy a helmet near me', null),
  ('how do i open my doors', null),
  ('what is the weather like on hurston', null),
  ('can i mine here', null),
  ('is there anything to do here', null),
  ('thanks, how am i supposed to hear you', null),
];

/// Written after the cut-offs were set: the honest number.
const _heldOut = <(String, LiveTopic?)>[
  ('is my ship in good shape', LiveTopic.ship),
  ('have i got enough fuel', LiveTopic.fuel),
  ('what is the state of my shields', LiveTopic.shields),
  ('is our hull okay', LiveTopic.hull),
  ('is my gear still out', LiveTopic.gear),
  ('did i close the doors', LiveTopic.doors),
  ('where have i ended up', LiveTopic.where),
  ('can i breathe out here without a helmet', LiveTopic.air),
  ('how warm is it out here', LiveTopic.conditions),
  ('which gear have i got on me', LiveTopic.wearing),
  ('am i in good health', LiveTopic.vitals),
  ('how far out are we', LiveTopic.trip),
  ('what was i meant to be doing', LiveTopic.contract),
  ('how many ships do i own', null),
  ('where is my cargo', null),
  ('how big is my hangar', null),
  ('what can my ship carry', null),
  ('how fast is my ship', null),
  ('which weapons are best for me', null),
  ('am i allowed to mine here', null),
  ('who makes my armor', null),
  ('what is my ship worth', null),
  ('do i own a mining laser', null),
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox());
  try {
    final embedder = await OnnxTextEmbedder.load((await getApplicationSupportDirectory()).path);
    final matcher = await LiveTopicMatcher.create(embedder);
    final out = StringBuffer();
    for (final (name, cases) in [('tuning', _cases), ('held out', _heldOut)]) {
    var hit = 0, live = 0, wrong = 0, other = 0;
    for (final (text, expected) in cases) {
      final s = await matcher.score(text);
      final got = await matcher.match(text);
      expected == null ? other++ : live++;
      if (expected != null && got == expected) hit++;
      if (got != null && got != expected) wrong++;
      out.writeln('${got == expected ? 'ok  ' : 'MISS'} ${s.score.toStringAsFixed(2)} ${s.other.toStringAsFixed(2)} '
          '${LiveTopicMatcher.mayBeLive(text) ? 'q' : '-'} $text -> ${s.topic.name} (want ${expected?.name ?? 'none'})');
    }
    out.writeln('$name: live heard $hit/$live, wrong answers $wrong (of $other that must not be taken)\n');
    }
    Directory('reports').createSync(recursive: true);
    File('reports/live_match.txt').writeAsStringSync(out.toString());
    exit(0);
  } catch (e, st) {
    stderr.writeln('$e\n$st');
    exit(1);
  }
}
