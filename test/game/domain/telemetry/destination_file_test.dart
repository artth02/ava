import 'dart:io';

import 'package:ava/game/domain/telemetry/destination_guide.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the shipped file parses and speaks for places of all three systems', () {
    final guide = DestinationGuide.fromJson(File('assets/game/data/sc_destinations.json').readAsStringSync());
    expect(guide.isEmpty, isFalse);
    expect(guide.lines('Ruin Station', fromSystem: 'Pyro'), ['Ruin Station is Rough & Ready territory.']);
    expect(guide.lines('Monox', fromSystem: 'Pyro'), ['No law at Monox.', 'Monox has bad air. Helmet on.']);
    expect(guide.lines('Pyro II', fromSystem: 'Pyro'), isNotEmpty);
    expect(guide.lines('Magda', fromSystem: 'Stanton'), ['Magda has bad air. Helmet on.']);
    expect(guide.lines('Levski', fromSystem: 'Nyx'), isEmpty);
    expect(guide.lines('Keeger Belt', fromSystem: 'Nyx'), ['No law at Keeger Belt.']);
  });
}
