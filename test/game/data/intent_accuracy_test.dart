import 'dart:convert';
import 'dart:io';

import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/game/domain/intent_catalog.dart';
import 'package:ava/game/domain/usecases/execute_command_chain.dart';
import 'package:flutter_test/flutter_test.dart';

/// Accuracy guard for the offline intent parser: every phrase in
/// `test/fixtures/intent_corpus.json` must resolve to the action it names (or to
/// nothing, for chatter). Anything that changes how transcripts are matched —
/// parser tweaks, catalogue edits — is judged against this, so a speed-up can't
/// quietly cost accuracy.
///
/// `"gap": true` cases are known misses: reported, but they don't fail. The
/// corpus therefore only ratchets upward — fix the parser, then drop the flag.
void main() {
  final corpus = (jsonDecode(File('test/fixtures/intent_corpus.json')
          .readAsStringSync()) as Map<String, dynamic>)['cases']
      as List<dynamic>;
  const parser = FakeIntentParser();
  final known = {for (final s in kIntentCatalog) s.action};

  test('the corpus only names real catalogue actions', () {
    for (final c in corpus.cast<Map<String, dynamic>>()) {
      final expect_ = c['expect'] as String?;
      if (expect_ != null) {
        expect(known, contains(expect_), reason: '"${c['say']}"');
      }
    }
  });

  test('covers a broad slice of the catalogue, with negatives', () {
    final actions = {
      for (final c in corpus.cast<Map<String, dynamic>>())
        if (c['expect'] != null) c['expect'] as String,
    };
    expect(actions.length, greaterThanOrEqualTo(45));
    expect(corpus.where((c) => (c as Map)['expect'] == null).length,
        greaterThanOrEqualTo(6));
  });

  test('every non-gap phrase resolves as expected', () async {
    final wrong = <String>[];
    var right = 0;
    var gaps = 0;
    var gapsFixed = 0;

    for (final c in corpus.cast<Map<String, dynamic>>()) {
      final say = c['say'] as String;
      final want = c['expect'] as String?;
      // The words the chain hands the parser: a polite wrapper is off.
      final got = await parser.parse(commandWords(say));
      final action = got.isActionable ? got.action : null;
      final ok = action == want;

      if (c['gap'] == true) {
        gaps++;
        if (ok) gapsFixed++;
        continue;
      }
      if (ok) {
        right++;
      } else {
        wrong.add('"$say": expected $want, got $action');
      }
    }

    // ignore: avoid_print
    print('intent corpus: $right correct, ${wrong.length} wrong, '
        '$gaps known gaps ($gapsFixed now fixed)');
    expect(wrong, isEmpty, reason: wrong.join('\n'));
    expect(gapsFixed, 0,
        reason: 'a known gap now passes — remove its "gap" flag');
  });
}
