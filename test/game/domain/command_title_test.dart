import 'package:ava/game/domain/intent_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  IntentSpec spec(String action) => kIntentByAction[action]!;

  test('a command card names what was asked, not every use of the binding', () {
    expect(commandTitle(spec('request_atc'), 'Ship, request landing'), 'Request landing');
    expect(commandTitle(spec('request_atc'), 'ship request take off'), 'Request take-off');
    expect(commandTitle(spec('request_atc'), 'ava, call atc'), 'Request ATC', reason: 'neither: its short name');
    expect(commandTitle(spec('lock_doors'), 'ship, unlock doors'), 'Unlock doors', reason: '"unlock" holds "lock"');
    expect(commandTitle(spec('lock_doors'), 'ship, lock doors'), 'Lock doors');
  });

  test('a short label stays as it is', () {
    final gear = kIntentCatalog.firstWhere((s) => s.short == null && s.asked.isEmpty);
    expect(commandTitle(gear, 'anything'), gear.label);
  });

  test('every short title is shorter than the label it stands for', () {
    for (final s in kIntentCatalog) {
      for (final title in [?s.short, for (final (_, t) in s.asked) t]) {
        expect(title.length, lessThan(s.label.length), reason: '${s.action}: $title');
      }
    }
  });
}
