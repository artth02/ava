// Writes assets/game/data/sc_destinations.json: who holds each place (from the
// star map's `jurisdiction`) joined to the hand-written hazards below.
// Network, build-time only:  dart run tool/lore/build_destinations.dart
import 'dart:convert';
import 'dart:io';

const gangs = {'Rough & Ready', 'Headhunters', 'XenoThreat'};

// Hazards come from the place guide's own lines (assets/game/data/sc_places.json),
// never from memory: only what a line states outright is here.
const hazards = <Map<String, Object?>>[
  {'name': 'Hurston', 'aliases': ['Stanton I'], 'system': 'Stanton', 'climate': 'hot'},
  {'name': 'MicroTech', 'aliases': ['Stanton IV'], 'system': 'Stanton', 'climate': 'cold'},
  {'name': 'Yela', 'system': 'Stanton', 'climate': 'cold'},
  {'name': 'Wala', 'system': 'Stanton', 'climate': 'cold'},
  {'name': 'Calliope', 'system': 'Stanton', 'climate': 'cold'},
  {'name': 'Euterpe', 'system': 'Stanton', 'climate': 'cold'},
  {'name': 'Magda', 'system': 'Stanton', 'air': 'bad'},
  {'name': 'Pyro I', 'system': 'Pyro', 'climate': 'hot', 'danger': 'violent storms'},
  {'name': 'Monox', 'aliases': ['Pyro II'], 'system': 'Pyro', 'air': 'bad'},
  {'name': 'Bloom', 'aliases': ['Pyro III'], 'system': 'Pyro', 'climate': 'cold'},
  {'name': 'Terminus', 'aliases': ['Pyro VI'], 'system': 'Pyro', 'air': 'bad'},
  {'name': 'Ignis', 'system': 'Pyro', 'climate': 'cold', 'air': 'bad'},
  {'name': 'Vatra', 'system': 'Pyro', 'climate': 'cold'},
  {'name': 'Fuego', 'system': 'Pyro', 'climate': 'cold'},
  {'name': 'Nyx II', 'system': 'Nyx', 'air': 'bad'},
  {'name': 'Nyx III', 'system': 'Nyx', 'climate': 'cold', 'danger': 'violent storms'},
];

// Named in the place guide with nothing hazardous to say: still known, so the
// system's own law applies to them.
const plain = <String, String>{
  'Crusader': 'Stanton', 'ArcCorp': 'Stanton', 'Arial': 'Stanton', 'Aberdeen': 'Stanton',
  'Ita': 'Stanton', 'Cellin': 'Stanton', 'Daymar': 'Stanton', 'Lyria': 'Stanton',
  'Clio': 'Stanton', 'Lorville': 'Stanton', 'Area18': 'Stanton', 'New Babbage': 'Stanton',
  'Orison': 'Stanton', 'Aaron Halo': 'Stanton',
  'Pyro IV': 'Pyro', 'Pyro V': 'Pyro', 'Adir': 'Pyro', 'Fairo': 'Pyro', 'Vuur': 'Pyro',
  'Nyx I': 'Nyx', 'Glaciem Ring': 'Nyx', 'Keeger Belt': 'Nyx',
};

Future<void> main() async {
  final client = HttpClient()..userAgent = 'generic-client';
  final held = <String, Map<String, Object?>>{};
  for (var page = 1; page < 40; page++) {
    final uri = Uri.parse('https://api.star-citizen.wiki/api/locations?page%5Bsize%5D=200&page%5Bnumber%5D=$page');
    final res = await (await client.getUrl(uri)).close();
    final data = (jsonDecode(await utf8.decodeStream(res)) as Map)['data'] as List;
    if (data.isEmpty) break;
    for (final e in data.cast<Map>()) {
      final jurisdiction = (e['jurisdiction'] as Map?)?['name'] as String?;
      final system = (e['system'] as String?)?.replaceAll(' System', '');
      final name = e['name'] as String?;
      if (jurisdiction == null || jurisdiction == 'Ungoverned' || system == null || name == null || system == 'Stanton') continue;
      held[name] = {
        'name': name,
        'system': system,
        if (gangs.contains(jurisdiction)) 'holder': jurisdiction else 'law': 'local',
      };
    }
  }
  final places = [
    ...held.values,
    ...hazards,
    for (final e in plain.entries) {'name': e.key, 'system': e.value},
  ];
  File('assets/game/data/sc_destinations.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert({
    'systems': [
      {'name': 'Stanton', 'space': 'UEE space', 'policed': true},
      {'name': 'Pyro', 'space': 'unclaimed space', 'policed': false},
      {'name': 'Nyx', 'space': 'unclaimed space', 'policed': false},
    ],
    'places': places,
  }));
  stdout.writeln('${places.length} places');
}
