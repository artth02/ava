/// Checks the loadout simulator against the API's own stock totals: runs
/// [simulateLoadout] on every ship's stock loadout from stage 1's output
/// (`normalized-game.json`, no database needed) in both power modes, and
/// compares power, cooling, EM, IR and pilot DPS with the ship's stored
/// measures (vehicle `power`, `cooling`, `signature`, `weaponry`).
///
///   dart run tool/lore/sim_check.dart [path/to/normalized-game.json] [--ship AEGS_Gladius] [--misses "pilot DPS"] [--json sim.json]
///
/// Prints, per stat, how many ships match within 1% and 5%, the worst
/// misses, and the named ships in full. A miss is reported, never tuned
/// away: `docs/loadout-simulation.md` says why each known one happens.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/game/domain/loadout/loadout.dart';
import 'package:ava/game/domain/loadout/loadout_simulator.dart';
import 'package:ava/game/domain/lore/measure.dart';

const _defaultPath = 'build/corpus/normalized-game.json';
const _defaultShips = ['AEGS_Gladius', 'ANVL_Arrow', 'DRAK_Cutlass_Black'];

class _JsonCatalog implements LoadoutCatalog {
  _JsonCatalog(this._ports, this._specs);

  final Map<String, List<PortSpec>> _ports;
  final Map<String, ItemSpec> _specs;

  @override
  Future<List<PortSpec>> shipPorts(String shipId) async => _ports['ship:$shipId'] ?? const [];

  @override
  Future<List<PortSpec>> itemPorts(String itemId) async => _ports['item:$itemId'] ?? const [];

  @override
  Future<Map<String, ItemSpec>> items(Iterable<String> ids) async =>
      {for (final id in ids) id: ?_specs[id]};
}

/// One compared stat: what the simulator says, what the API says.
typedef _Row = ({String stat, double sim, double api});

Future<void> main(List<String> args) async {
  final path = args.firstWhere((a) => !a.startsWith('--') && !_isShipArg(args, a),
      orElse: () => _defaultPath);
  final named = <String>[
    for (var i = 0; i < args.length - 1; i++)
      if (args[i] == '--ship') args[i + 1],
  ];
  final missesOf = <String>[
    for (var i = 0; i < args.length - 1; i++)
      if (args[i] == '--misses') args[i + 1],
  ];
  // --json <file>: per stat, ships compared and matched, for the corpus
  // quality gate (tool/lore/check_corpus.dart) to compare between builds.
  final jsonOut = [
    for (var i = 0; i < args.length - 1; i++)
      if (args[i] == '--json') args[i + 1],
  ].firstOrNull;
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('No $path: run tool/lore/fetch_sources.dart --part game first.');
    exitCode = 2;
    return;
  }
  final corpus = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;

  final specs = <String, ItemSpec>{
    for (final i in (corpus['items'] as List).cast<Map<String, dynamic>>())
      i['id'] as String: ItemSpec(
        id: i['id'] as String,
        name: i['name'] as String,
        type: i['type'] as String,
        subType: i['subType'] as String?,
        size: i['size'] as int?,
        kind: i['kind'] as String?,
      ),
  };
  final ports = <String, List<PortSpec>>{};
  for (final p in (corpus['ports'] as List).cast<Map<String, dynamic>>()) {
    (ports['${p['ownerKind']}:${p['ownerId']}'] ??= []).add(PortSpec(
      path: p['path'] as String,
      parentPath: p['parentPath'] as String?,
      name: p['name'] as String,
      category: p['category'] as String?,
      minSize: p['minSize'] as int?,
      maxSize: p['maxSize'] as int?,
      editable: p['editable'] as bool,
      stockItemId: p['stockItemId'] as String?,
      fits: [
        for (final t in (p['types'] as List).cast<List>())
          PortFit(t[0] as String, (t[1] as String?)?.isEmpty ?? true ? null : t[1] as String),
      ],
    ));
  }
  final measures = <String, Map<Measure, MeasureValue>>{};
  for (final a in (corpus['attributes'] as List).cast<Map<String, dynamic>>()) {
    final value = a['text'] != null
        ? MeasureValue.text(a['text'] as String)
        : MeasureValue.number((a['number'] as num).toDouble());
    (measures['${a['entityKind']}:${a['entityId']}'] ??= {})[Measure.values.byName(a['measure'] as String)] =
        value;
  }
  final itemStats = {
    for (final e in measures.entries)
      if (e.key.startsWith('item:')) e.key.substring(5): e.value,
  };
  final catalog = _JsonCatalog(ports, specs);

  final byStat = <String, List<({String ship, double sim, double api})>>{};
  final shipIds = [
    for (final s in (corpus['ships'] as List).cast<Map<String, dynamic>>()) s['id'] as String,
  ];
  final details = <String, List<_Row>>{};
  for (final shipId in shipIds) {
    final api = measures['ship:$shipId'] ?? const {};
    if (api[Measure.powerSegments] == null) continue; // no stock totals to check against
    final slots = await resolveLoadout(catalog, shipId, const {});
    LoadoutStats sim(PowerMode mode) =>
        simulateLoadout(slots: slots, specs: specs, stats: itemStats, ship: api, mode: mode);
    final shields = sim(PowerMode.shields);
    final quantum = sim(PowerMode.quantum);
    final rows = <_Row>[];
    void compare(String stat, double value, Measure m) {
      final expected = api[m]?.number;
      if (expected == null) return;
      rows.add((stat: stat, sim: value, api: expected));
      (byStat[stat] ??= []).add((ship: shipId, sim: value, api: expected));
    }

    compare('power generated', shields.powerGenerated, Measure.powerSegments);
    compare('power used, shields', shields.powerUsed, Measure.powerUsedShields);
    compare('power used, quantum', quantum.powerUsed, Measure.powerUsedQuantum);
    compare('cooling generated', shields.coolingGenerated, Measure.coolingSegments);
    compare('cooling used, shields', shields.coolingUsed, Measure.coolingUsedShields);
    compare('cooling used, quantum', quantum.coolingUsed, Measure.coolingUsedQuantum);
    compare('EM, shields', shields.em, Measure.emShields);
    compare('EM, quantum', quantum.em, Measure.emQuantum);
    // The published totals price the power plant's EM at shields-mode power
    // in both modes; the simulator at the power drawn in the mode. Priced
    // their way, the rest of the quantum EM must match.
    compare('EM, quantum (API way)', quantum.em - quantum.emPowerPlant + shields.emPowerPlant,
        Measure.emQuantum);
    compare('IR, shields', shields.ir, Measure.irShields);
    compare('IR, quantum', quantum.ir, Measure.irQuantum);
    compare('pilot DPS', shields.dps, Measure.dps);
    compare('pilot sustained DPS', shields.dpsSustained, Measure.dpsSustained);
    compare('pilot alpha', shields.alpha, Measure.alphaDamage);
    details[shipId] = rows;
  }

  bool within(double sim, double api, double tolerance) =>
      (sim - api).abs() <= tolerance * (api.abs() < 1 ? 1 : api.abs());
  stdout.writeln('Loadout simulator vs the API\'s stock totals (${details.length} ships)\n');
  stdout.writeln('stat                      ships   ≤1%   ≤5%   worst misses');
  for (final e in byStat.entries) {
    final list = e.value;
    final ok1 = list.where((r) => within(r.sim, r.api, 0.01)).length;
    final ok5 = list.where((r) => within(r.sim, r.api, 0.05)).length;
    final worst = [...list]..sort((a, b) => _miss(b).compareTo(_miss(a)));
    stdout.writeln('${e.key.padRight(26)}${'${list.length}'.padLeft(5)}'
        '${'$ok1'.padLeft(6)}${'$ok5'.padLeft(6)}   '
        '${worst.take(3).where((r) => !within(r.sim, r.api, 0.01)).map((r) => '${r.ship} ${_f(r.sim)} vs ${_f(r.api)}').join('; ')}');
  }
  if (jsonOut != null) {
    File(jsonOut).writeAsStringSync(const JsonEncoder.withIndent('  ').convert({
      for (final e in byStat.entries)
        e.key: {
          'ships': e.value.length,
          'within1': e.value.where((r) => within(r.sim, r.api, 0.01)).length,
          'within5': e.value.where((r) => within(r.sim, r.api, 0.05)).length,
        },
    }));
  }
  for (final stat in missesOf) {
    final misses = [for (final r in byStat[stat] ?? const []) if (!within(r.sim, r.api, 0.01)) r];
    stdout.writeln('\n$stat: ${misses.length} misses');
    for (final r in misses) {
      stdout.writeln('  ${r.ship.padRight(40)} sim ${_f(r.sim).padLeft(10)}   api ${_f(r.api).padLeft(10)}');
    }
  }
  for (final ship in named.isEmpty ? _defaultShips : named) {
    final rows = details[ship];
    stdout.writeln('\n$ship${rows == null ? ': no stock totals' : ''}');
    for (final r in rows ?? const <_Row>[]) {
      final mark = within(r.sim, r.api, 0.01) ? '  ' : (within(r.sim, r.api, 0.05) ? '~ ' : '! ');
      stdout.writeln('  $mark${r.stat.padRight(24)} sim ${_f(r.sim).padLeft(10)}   api ${_f(r.api).padLeft(10)}');
    }
  }
}

bool _isShipArg(List<String> args, String a) {
  final i = args.indexOf(a);
  return i > 0 && (args[i - 1] == '--ship' || args[i - 1] == '--misses' || args[i - 1] == '--json');
}

double _miss(({String ship, double sim, double api}) r) =>
    (r.sim - r.api).abs() / (r.api.abs() < 1 ? 1 : r.api.abs());

String _f(double v) => v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);
