import 'dart:convert';
import 'dart:io';

import 'package:ava/core/text/clause_split.dart';
import 'package:ava/domain/request_frame.dart';
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/question_parser.dart';
import 'package:ava/game/domain/lore/utterance_router.dart';
import 'package:ava/game/domain/usecases/execute_command_chain.dart';
import 'package:ava/game/domain/usecases/execute_voice_command.dart';
import 'package:flutter_test/flutter_test.dart';

/// What AVA does with an utterance, end to end in its decisions (lore on,
/// every command switched on): `test/fixtures/routing_corpus.json`. A
/// polite ask for an action must press its key, a question must be
/// answered, and speech without the call word must never press a key.
/// The same steps as `CommandRunner._run` / `_answerUnaddressed`, with the
/// corpus name lookup stood in by each case's `names`.
void main() {
  final cases = (jsonDecode(File('test/fixtures/routing_corpus.json').readAsStringSync())
          as Map<String, dynamic>)['cases']
      as List<dynamic>;
  const parser = FakeIntentParser();
  const threshold = 0.55; // GameProfile.confidenceThreshold's default

  List<EntityHit> hitsFor(String? name) => name == null
      ? const []
      : [
          EntityHit(
            ref: EntityRef(kind: EntityKind.item, id: name, name: name),
            score: 1,
            matchedText: name,
          ),
        ];

  Future<String> decide(String say, bool addressed, List<EntityHit> hits) async {
    if (!addressed) {
      final route = routeUnaddressed(
        questionShaped: isQuestionShaped(say),
        namesGameData: namesGameVocabulary(const QuestionParser().parse(say, entityHits: hits), say, hits),
        inConversation: false,
        sessionTakes: false,
        locationStatement: false,
        followsUp: false,
      );
      return route is LoreRoute ? 'lore' : 'ignored';
    }
    final route = routeUtterance(
      sessionPending: false,
      loreEnabled: true,
      questionShaped: asksForInfo(say, hits),
      commandsEnabled: true,
      hasEntityHit: hits.isNotEmpty,
      isLocationStatement: isLocationStatement(say, hits),
    );
    if (route is LoreRoute) return 'lore';
    if (route is! CommandRoute) return route.runtimeType.toString();
    final intent = await parser.parse(commandWords(splitClauses(withoutAndFrame(say)).first));
    if (intent.isActionable && intent.confidence >= threshold) return 'command:${intent.action}';
    final outcome = intent.isActionable ? CommandOutcome.lowConfidence : CommandOutcome.parseFailed;
    return shouldFallbackToLore(outcome: outcome, loreEnabled: true, hasEntityHit: hits.isNotEmpty)
        ? 'lore'
        : 'command:none';
  }

  test('every utterance is routed as the corpus says', () async {
    final wrong = <String>[];
    for (final c in cases.cast<Map<String, dynamic>>()) {
      final say = c['say'] as String;
      final addressed = c['addressed'] as bool;
      final got = await decide(say, addressed, hitsFor(c['names'] as String?));
      if (got != c['expect']) {
        wrong.add('${addressed ? 'AVA, ' : ''}"$say": expected ${c['expect']}, got $got');
      }
    }
    // ignore: avoid_print
    print('routing corpus: ${cases.length - wrong.length}/${cases.length} as expected');
    expect(wrong, isEmpty, reason: wrong.join('\n'));
  });

  test('speech without the call word never presses a key', () async {
    for (final c in cases.cast<Map<String, dynamic>>().where((c) => c['addressed'] == false)) {
      final got = await decide(c['say'] as String, false, hitsFor(c['names'] as String?));
      expect(got, isNot(startsWith('command')), reason: c['say'] as String);
    }
  });
}
