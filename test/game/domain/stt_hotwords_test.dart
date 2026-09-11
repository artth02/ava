import 'package:ava/game/domain/intent_catalog.dart';
import 'package:ava/game/domain/stt_hotwords.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('builds an upper-cased, scored, deduped hotwords body', () {
    final body = buildSttHotwords(kIntentCatalog, ['ship', 'Perseus', 'percy']);
    final lines = body.split('\n');

    expect(lines, isNotEmpty);
    expect(lines.every((l) => l.contains(' :')), isTrue);
    expect(lines.every((l) => l == l.toUpperCase()), isTrue);
    expect(lines.toSet().length, lines.length, reason: 'no dupes');

    expect(lines, contains('SHIP :2.5'));
    expect(lines, contains('PERSEUS :2.5'));
    // a real catalogue keyword, boosted at the keyword score
    expect(body, contains('LANDING GEAR :2.0'));
  });

  test('tolerates an empty call-word list', () {
    expect(buildSttHotwords(kIntentCatalog, const []), isNotEmpty);
  });
}
