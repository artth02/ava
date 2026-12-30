/// How close the embedding classifier thinks chatter is to a command: for each
/// phrase of `test/fixtures/intent_corpus.json` plus some talk that must not
/// trigger anything, the best cosine, the best cosine to a different action,
/// the margin between them and the confidence the parser would report.
///
///   flutter run -d windows --profile -t tool/bench/intent_margin_probe.dart
///
/// Writes reports/intent_margin.txt. A Flutter entrypoint because the model
/// only runs inside one.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/core/ml/text_embedder.dart';
import 'package:ava/game/domain/intent_catalog.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

const _chatter = [
  'finish again',
  'come over my praises',
  'yeah i will be there in a minute',
  'did you see that clip',
  'let me check my mic',
  'what are you doing tonight',
  'i am going to grab a drink',
  'that was really funny',
  'wait for me at the station',
  'no no no go left',
];

double _dot(List<double> a, List<double> b) {
  var s = 0.0;
  for (var i = 0; i < a.length; i++) {
    s += a[i] * b[i];
  }
  return s;
}

double _conf(double c) => 0.5 + ((c - 0.30) / 0.50).clamp(0.0, 1.0) * 0.45;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox());
  try {
    final embedder = await OnnxTextEmbedder.load((await getApplicationSupportDirectory()).path);
    final texts = <String>[];
    final actions = <String>[];
    for (final spec in kIntentCatalog) {
      for (final p in [spec.label, ...spec.keywords]) {
        if (p.trim().isEmpty) continue;
        texts.add(p);
        actions.add(spec.action);
      }
    }
    final anchors = await embedder.embedBatch(texts);
    final corpus = (jsonDecode(File('test/fixtures/intent_corpus.json').readAsStringSync())
        as Map<String, dynamic>)['cases'] as List;
    final rows = <(String, String?, bool)>[
      for (final c in corpus.cast<Map<String, dynamic>>())
        if ((c['say'] as String).trim().isNotEmpty) (c['say'] as String, c['expect'] as String?, c['gap'] == true),
      for (final t in _chatter) (t, null, false),
    ];
    final out = StringBuffer('want  best  2nd  margin conf  phrase -> action\n');
    for (final (text, want, gap) in rows) {
      final q = await embedder.embed(text);
      var best = -1.0, second = -1.0;
      var action = '';
      for (var i = 0; i < anchors.length; i++) {
        final c = _dot(q, anchors[i]);
        if (c > best) {
          best = c;
          action = actions[i];
        }
      }
      for (var i = 0; i < anchors.length; i++) {
        if (actions[i] == action) continue;
        final c = _dot(q, anchors[i]);
        if (c > second) second = c;
      }
      out.writeln('${want == null ? 'NONE' : (want == action ? 'ok  ' : 'BAD ')}${gap ? '*' : ' '} '
          '${best.toStringAsFixed(2)}  ${second.toStringAsFixed(2)}  ${(best - second).toStringAsFixed(2)}   '
          '${_conf(best).toStringAsFixed(2)}  $text -> $action');
    }
    Directory('reports').createSync(recursive: true);
    File('reports/intent_margin.txt').writeAsStringSync(out.toString());
    exit(0);
  } catch (e, st) {
    stderr.writeln('$e\n$st');
    exit(1);
  }
}
