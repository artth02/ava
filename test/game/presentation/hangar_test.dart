import 'dart:io';

import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/net/disk_image_cache.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/loadout/loadout.dart';
import 'package:ava/game/domain/loadout/loadout_simulator.dart';
import 'package:ava/game/domain/loadout/part_quality.dart';
import 'package:ava/game/domain/lore/item_glyph.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/profile/hangar_catalog.dart';
import 'package:ava/game/domain/profile/pilot_profile.dart';
import 'package:ava/game/presentation/screens/hangar/hangar_quality.dart';
import 'package:ava/game/presentation/screens/hangar/hangar_places.dart';
import 'package:ava/game/presentation/screens/hangar/hangar_lists.dart';
import 'package:ava/game/presentation/screens/hangar/hangar_screen.dart';
import 'package:ava/game/presentation/screens/hangar/hangar_ships_tab.dart';
import 'package:ava/game/presentation/screens/hangar/hangar_widgets.dart';
import 'package:ava/game/presentation/widgets/item_glyph_icon.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/hangar_providers.dart';
import 'package:ava/presentation/providers/lore_providers.dart';
import 'package:ava/presentation/providers/profile_providers.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:ava/presentation/widgets/hover_toast.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _gimbal = ItemSpec(id: 'Gimbal_S3', name: 'VariPuck S3 Gimbal Mount', type: 'Turret', size: 3);
const _fixed = ItemSpec(id: 'Fixed_S3', name: 'Fixed Mount S3', type: 'Turret', size: 3);
const _gatling = ItemSpec(id: 'Gatling_S3', name: 'Mantis GT-220 Gatling', type: 'WeaponGun', size: 3);
const _panther = ItemSpec(id: 'Panther_S3', name: 'CF-337 Panther Repeater', type: 'WeaponGun', size: 3);
const _allStop = ItemSpec(id: 'AllStop', name: 'AllStop', type: 'Shield', size: 1);
const _bulwark = ItemSpec(id: 'Bulwark', name: 'Bulwark', type: 'Shield', size: 1);

class _Catalog implements HangarCatalog {
  final pictureLinks = <String, String>{};

  @override
  Future<List<PortSpec>> shipPorts(String shipId) async => const [
        PortSpec(
          path: 'gun_nose',
          name: 'hardpoint_gun_nose',
          category: 'Turrets',
          minSize: 3,
          maxSize: 3,
          editable: true,
          stockItemId: 'Gimbal_S3',
          fits: [PortFit('Turret'), PortFit('WeaponGun')],
        ),
        PortSpec(
          path: 'gun_nose/class_2',
          parentPath: 'gun_nose',
          name: 'hardpoint_class_2',
          minSize: 3,
          maxSize: 3,
          editable: true,
          stockItemId: 'Gatling_S3',
          fits: [PortFit('WeaponGun')],
        ),
        PortSpec(
          path: 'shield',
          name: 'hardpoint_shield_generator',
          category: 'Shields',
          minSize: 1,
          maxSize: 1,
          editable: true,
          stockItemId: 'AllStop',
          fits: [PortFit('Shield')],
        ),
        PortSpec(
          path: 'paint',
          name: 'hardpoint_paint',
          category: 'Paints',
          editable: true,
          fits: [PortFit('Paints')],
        ),
      ];

  @override
  Future<List<PortSpec>> itemPorts(String itemId) async => itemId == 'Fixed_S3'
      ? const [
          PortSpec(
            path: 'gun_slot',
            name: 'gun_slot',
            minSize: 3,
            maxSize: 3,
            editable: true,
            stockItemId: 'Panther_S3',
            fits: [PortFit('WeaponGun')],
          ),
        ]
      : const [];

  static const _all = [_gimbal, _fixed, _gatling, _panther, _allStop, _bulwark];

  @override
  Future<Map<String, ItemSpec>> items(Iterable<String> ids) async =>
      {for (final s in _all) if (ids.contains(s.id)) s.id: s};

  @override
  Future<Map<String, PartOption>> partOptions(Iterable<String> ids) async => {
        for (final s in _all)
          if (ids.contains(s.id))
            s.id: PartOption(spec: s, headline: s.type == 'WeaponGun' ? 'DPS 1,000' : null),
      };

  @override
  Future<List<PartOption>> partsFor(PortSpec port) async => [
        for (final s in _all)
          if (port.accepts(s)) PartOption(spec: s, price: 8379),
      ];

  @override
  Future<List<EntityRef>> search(EntityKind kind, String query, {int limit = 40}) async => const [];

  @override
  Future<BlueprintInfo?> blueprint(String id) async => null;

  @override
  Future<Map<String, String>> pictures(EntityKind kind, Iterable<String> ids) async =>
      {for (final id in ids) id: ?pictureLinks[id]};

  @override
  Future<Map<String, ItemGlyph>> itemGlyphs() async => {
        for (final s in _all)
          s.id: itemGlyphOf(kind: 'component', type: s.type, subType: s.subType, line: 'LaserRepeater'),
      };

  @override
  Future<List<({String id, String name})>> blueprintsFor(EntityRef target) async => const [];

  @override
  Future<({double price, String where})?> bestSellPrice(String commodityId) async => null;

  /// What the stats panel simulates: a shield on 1-3 segments, a gun.
  @override
  Future<Map<String, Map<Measure, MeasureValue>>> partStats(Iterable<String> ids) async => {
        for (final id in ids)
          if (id == 'AllStop' || id == 'Bulwark')
            id: {
              Measure.powerDraw: MeasureValue.number(3),
              Measure.powerDrawMin: MeasureValue.number(1),
              Measure.coolantDraw: MeasureValue.number(3),
              Measure.emissionEmMax: MeasureValue.number(1240),
              Measure.shieldHp: MeasureValue.number(3960),
              Measure.shieldRegen: MeasureValue.number(600),
              Measure.powerRanges: MeasureValue.text('1:0.7 2:0.85 3:1'),
            }
          else if (id == 'Gatling_S3')
            id: {Measure.powerDraw: MeasureValue.number(0.1), Measure.dps: MeasureValue.number(853.3)},
      };

  @override
  Future<ShipInfo?> shipInfo(String shipId) async =>
      shipId == 'AEGS_Gladius' ? const ShipInfo(maker: 'Aegis Dynamics', role: 'Light fighter') : null;

  @override
  Future<Map<Measure, MeasureValue>> shipStats(String shipId) async =>
      {
        Measure.shieldsMax: MeasureValue.number(2),
        Measure.weaponPool: MeasureValue.number(4),
        Measure.crossSectionLength: MeasureValue.number(9800),
        Measure.crossSectionWidth: MeasureValue.number(12450),
        Measure.crossSectionHeight: MeasureValue.number(7000),
      };

  /// The shields are crafted: strength x0.9 at quality 0, x1 at 500, x1.1 at 1000.
  @override
  Future<Map<String, List<QualityModifier>>> qualityModifiers(Iterable<String> itemIds) async => {
        for (final id in itemIds)
          if (id == 'AllStop' || id == 'Bulwark')
            id: parseQualityModifiers('shield_maxhealth=0:0.9,500:1,1000:1.1')
          else if (id == 'Panther_S3')
            id: parseQualityModifiers('weapon_damage=0:0.9,500:1,1000:1.1'),
      };
}

class _Repo implements PilotProfileRepository {
  _Repo(this.result);

  final UndoResult result;
  final undone = <String>[];

  @override
  Future<UndoResult> undo(String changeId) async {
    undone.add(changeId);
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _gladius = OwnedShip(
    id: 'own-1', shipId: 'AEGS_Gladius', name: 'Gladius', addedAt: DateTime.utc(2026, 9, 28));

void main() {
  late List<(List<ProfileEdit>, String)> edits;
  setUp(() => edits = []);

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    PilotSnapshot pilot = PilotSnapshot.empty,
    List<ProfileChange> history = const [],
    _Catalog? catalog,
    Map<String, Object> prefs = const {},
    List<Override> overrides = const [],
    Size size = const Size(1600, 1200),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(prefs);
    final store = await SettingsStore.open();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        settingsStoreProvider.overrideWithValue(store),
        consoleLogProvider.overrideWithValue(ConsoleLog()),
        pilotSnapshotProvider.overrideWith((ref) => Stream.value(pilot)),
        profileHistoryProvider.overrideWith((ref) => Stream.value(history)),
        hangarCatalogProvider.overrideWith((ref) async => catalog ?? _Catalog()),
        corpusMetaProvider.overrideWith((ref) async => null),
        hangarEditProvider.overrideWithValue((e, summary) async {
          edits.add((e, summary));
          return ProfileChange(
              id: 'c', source: ChangeSource.manual, summary: summary, at: DateTime.utc(2026));
        }),
        ...overrides,
      ],
      child: MaterialApp(
        theme: AvaTheme.build(),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(body: child),
      ),
    ));
    await tester.pumpAndSettle();
  }

  group('ships and the loadout editor', () {
    testWidgets('swappable ports by category, stock and the pilot\'s own; no paint port',
        (tester) async {
      await pump(
        tester,
        const HangarShipsTab(),
        pilot: PilotSnapshot(ships: [
          _gladius,
        ], fittings: const [
          Fitting(ownedShipId: 'own-1', portPath: 'shield', itemId: 'Bulwark', itemName: 'Bulwark'),
        ]),
      );
      expect(find.text('TURRETS'), findsOneWidget, reason: 'grouped by type: the turret category');
      expect(find.text('SHIELDS'), findsNWidgets(2), reason: 'the group, and the readout\'s tile');
      expect(find.text('Takes S3 guns only'), findsOneWidget, reason: 'the gun under the gimbal');
      expect(find.text('PAINTS'), findsNothing);
      expect(find.text('VariPuck S3 Gimbal Mount'), findsOneWidget);
      expect(find.text('Mantis GT-220 Gatling'), findsOneWidget);
      expect(find.text('Bulwark'), findsOneWidget);
      expect(find.text('AllStop'), findsNothing);
      expect(find.text('YOURS'), findsOneWidget);
    });

    testWidgets('a swapped mount shows its own slot, not the old mount\'s gun', (tester) async {
      await pump(
        tester,
        const HangarShipsTab(),
        pilot: PilotSnapshot(ships: [
          _gladius,
        ], fittings: const [
          Fitting(ownedShipId: 'own-1', portPath: 'gun_nose', itemId: 'Fixed_S3', itemName: 'Fixed'),
        ]),
      );
      expect(find.text('Fixed Mount S3'), findsOneWidget);
      expect(find.text('CF-337 Panther Repeater'), findsOneWidget);
      expect(find.text('Mantis GT-220 Gatling'), findsNothing);
    });

    testWidgets('the picker lists what fits the port; a pick fits it to that port', (tester) async {
      await pump(tester, const HangarShipsTab(), pilot: PilotSnapshot(ships: [_gladius]));
      await tester.tap(find.text('Mantis GT-220 Gatling'));
      await tester.pumpAndSettle();
      expect(find.byType(PartPickerDialog), findsOneWidget);
      final picker = find.byType(PartPickerDialog);
      expect(find.descendant(of: picker, matching: find.text('CF-337 Panther Repeater')), findsOneWidget);
      expect(find.descendant(of: picker, matching: find.text('Bulwark')), findsNothing);
      expect(find.descendant(of: picker, matching: find.text('CRAFTABLE')), findsOneWidget,
          reason: 'the Panther has a blueprint; the stock Mantis has none');
      await tester.tap(find.text('Craftable only'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: picker, matching: find.text('Mantis GT-220 Gatling')), findsNothing);
      expect(find.descendant(of: picker, matching: find.textContaining('Back to stock')), findsNothing,
          reason: 'the port holds its stock part already');

      await tester.tap(find.descendant(of: picker, matching: find.text('CF-337 Panther Repeater')));
      await tester.pumpAndSettle();
      final (list, summary) = edits.single;
      final fit = list.single as FitParts;
      expect(fit.ownedShipId, 'own-1');
      expect(fit.parts.single.portPath, 'gun_nose/class_2');
      expect(fit.parts.single.itemId, 'Panther_S3');
      expect(summary, 'a CF-337 Panther Repeater fitted to the Gladius');
    });

    testWidgets('a craftable gun fitted: its row has the quality chip, which opens the slider', (tester) async {
      await pump(
        tester,
        const HangarShipsTab(),
        pilot: PilotSnapshot(ships: [_gladius], fittings: const [
          Fitting(ownedShipId: 'own-1', portPath: 'gun_nose/class_2', itemId: 'Panther_S3', itemName: 'CF-337 Panther Repeater'),
        ]),
      );
      final chip = find.byType(QualityChip);
      expect(find.descendant(of: chip, matching: find.text('Q 500')), findsWidgets);
      await tester.tap(chip.first);
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsOneWidget);
    });

    testWidgets("the pilot's own part can go back to stock", (tester) async {
      await pump(
        tester,
        const HangarShipsTab(),
        pilot: PilotSnapshot(ships: [
          _gladius,
        ], fittings: const [
          Fitting(ownedShipId: 'own-1', portPath: 'shield', itemId: 'Bulwark', itemName: 'Bulwark'),
        ]),
      );
      await tester.tap(find.text('Bulwark'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Back to stock: AllStop'));
      await tester.pumpAndSettle();
      final clear = edits.single.$1.single as ClearFittings;
      expect(clear.portPaths, ['shield']);
    });

    testWidgets('the stats panel: pips re-run the simulation, the mode switches shields off',
        (tester) async {
      await pump(tester, const HangarShipsTab(), pilot: PilotSnapshot(ships: [_gladius]));
      expect(find.text('3,960 HP'), findsOneWidget);
      expect(find.text('600/s regen'), findsOneWidget);
      expect(find.text('DAMAGE'), findsOneWidget);
      expect(find.text('853.3'), findsWidgets, reason: 'the total and the pilot guns row');
      expect(find.text('1 × Mantis GT-220 Gatling'), findsOneWidget);
      expect(find.text('Bombs'), findsNothing, reason: 'no bombs fitted: no bomb row');
      expect(find.text('AS FITTED'), findsOneWidget);
      expect(find.text('∞%'), findsOneWidget, reason: 'no cooler fitted: its heat has nothing to carry it off');
      expect(find.textContaining('overheating'), findsOneWidget);
      final shieldPips = find.byKey(const ValueKey('shield'));
      expect(shieldPips, findsOneWidget);
      expect(find.descendant(of: shieldPips, matching: find.text('3/3')), findsOneWidget);

      // The top pip (first, the column reads bottom up) takes one off: 2 of
      // 3 segments, 85% regen.
      final pips = find.descendant(of: shieldPips, matching: find.byType(GestureDetector));
      await tester.tap(pips.first);
      await tester.pumpAndSettle();
      expect(find.descendant(of: shieldPips, matching: find.text('2/3')), findsOneWidget);
      expect(find.text('510/s regen'), findsOneWidget);

      await tester.tap(find.text('Rebalance'));
      await tester.pumpAndSettle();
      expect(find.text('600/s regen'), findsOneWidget);

      await tester.tap(find.text('Quantum travel'));
      await tester.pumpAndSettle();
      expect(find.text('Off'), findsOneWidget);
      expect(shieldPips, findsNothing, reason: 'the shields draw nothing in quantum travel');
    });

    testWidgets('the icon switches a part off and back on; a pip under its least switches it off',
        (tester) async {
      await pump(tester, const HangarShipsTab(), pilot: PilotSnapshot(ships: [_gladius]));
      final shieldPips = find.byKey(const ValueKey('shield'));
      final taps = find.descendant(of: shieldPips, matching: find.byType(GestureDetector));
      // Bottom up the pips, then the icon: the icon is the last.
      await tester.tap(taps.last);
      await tester.pumpAndSettle();
      expect(find.descendant(of: shieldPips, matching: find.text('OFF')), findsOneWidget);
      expect(find.text('Off'), findsNothing, reason: 'shields mode still: the readout counts the rest');

      await tester.tap(taps.last);
      await tester.pumpAndSettle();
      expect(find.descendant(of: shieldPips, matching: find.text('3/3')), findsOneWidget,
          reason: 'back on as it was');

      // The bottom pip is its least: tapping it twice (to 1, then off).
      await tester.tap(taps.at(taps.evaluate().length - 2));
      await tester.pumpAndSettle();
      await tester.tap(taps.at(taps.evaluate().length - 2));
      await tester.pumpAndSettle();
      expect(find.descendant(of: shieldPips, matching: find.text('OFF')), findsOneWidget);
    });

    testWidgets('pips in the game\'s order; Rebalance is always there, live once a pip is set; racks head their rows',
        (tester) async {
      await pump(tester, const HangarShipsTab(), pilot: PilotSnapshot(ships: [_gladius]));
      expect(tester.getCenter(find.byKey(const ValueKey(kWeaponPoolPath))).dx,
          lessThan(tester.getCenter(find.byKey(const ValueKey('shield'))).dx),
          reason: 'weapons first, then shields');
      final rebalance = find.widgetWithText(TextButton, 'Rebalance');
      expect(rebalance, findsOneWidget);
      expect(tester.widget<TextButton>(rebalance).onPressed, isNull, reason: 'nothing set by hand yet');
      final taps = find.descendant(of: find.byKey(const ValueKey('shield')), matching: find.byType(GestureDetector));
      await tester.tap(taps.first);
      await tester.pumpAndSettle();
      expect(tester.widget<TextButton>(rebalance).onPressed, isNotNull);

      final rows = tester.widgetList<PortRow>(find.byType(PortRow)).toList();
      expect(rows.where((r) => r.header).map((r) => r.slot.depth), everyElement(0),
          reason: 'a part holding others heads the rows under it');
      expect(rows.any((r) => r.header), isTrue);
      final ink = tester.widget<Material>(
          find.ancestor(of: find.byType(PortRow).first, matching: find.byType(Material)).first);
      expect(ink.type, MaterialType.transparency,
          reason: 'the tints paint on the card\'s own Material, over its colour, not under it');
    });

    testWidgets('hovering a pip column names its part in a toast; no hint under the pips', (tester) async {
      await pump(tester, const HangarShipsTab(), pilot: PilotSnapshot(ships: [_gladius]));
      expect(find.textContaining('Hover a column'), findsNothing);
      expect(find.byType(HoverToast), findsNothing);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byKey(const ValueKey('shield'))));
      await tester.pumpAndSettle();
      expect(find.byType(HoverToast), findsOneWidget);

      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(find.byType(HoverToast), findsNothing);
    });

    testWidgets('the readout: the ship\'s largest cross-section; no radar, no aim assist', (tester) async {
      await pump(tester, const HangarShipsTab(), pilot: PilotSnapshot(ships: [_gladius]));
      expect(find.text('12.5k'), findsOneWidget, reason: 'the largest of 9,800, 12,450 and 7,000');
      final y = [for (final s in ['IR', 'EM', 'CS']) tester.getCenter(find.text(s)).dy];
      expect(y.toSet(), hasLength(1), reason: 'IR, EM and CS on one line');
      expect(find.text('not in the data yet'), findsNWidgets(2), reason: 'no radar and no quantum drive on record');
    });

    testWidgets('a crafted part: its quality scales the readout; the chip sets it', (tester) async {
      await pump(
        tester,
        const HangarShipsTab(),
        pilot: PilotSnapshot(ships: [
          _gladius,
        ], qualities: const [
          PartQuality(ownedShipId: 'own-1', portPath: 'shield', itemId: 'AllStop', quality: 1000),
        ]),
      );
      expect(find.text('4,356 HP'), findsOneWidget, reason: '3,960 x 1.1 at quality 1000');
      expect(find.text('Q 1000'), findsOneWidget);

      await tester.tap(find.text('Q 1000'));
      await tester.pumpAndSettle();
      expect(find.byType(QualityDialog), findsOneWidget);
      expect(find.text('Shield strength'), findsOneWidget);
      expect(find.text('+10.0%'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text('±0%'), findsOneWidget, reason: 'bought: stock stats');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final set = edits.single.$1.single as SetPartQuality;
      expect((set.portPath, set.itemId, set.quality), ('shield', 'AllStop', null));
    });

    testWidgets('a bought part: the slider is there, moving it makes the part crafted', (tester) async {
      await pump(tester, const HangarShipsTab(), pilot: PilotSnapshot(ships: [_gladius]));
      await tester.tap(find.text('Stock'));
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      await tester.drag(find.byType(Slider), const Offset(400, 0));
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final set = edits.single.$1.single as SetPartQuality;
      expect(set.quality, greaterThan(500));
    });

    testWidgets('quality set for another part in that port counts for nothing', (tester) async {
      await pump(
        tester,
        const HangarShipsTab(),
        pilot: PilotSnapshot(ships: [
          _gladius,
        ], qualities: const [
          PartQuality(ownedShipId: 'own-1', portPath: 'shield', itemId: 'Bulwark', quality: 1000),
        ]),
      );
      expect(find.text('3,960 HP'), findsOneWidget);
      expect(find.text('Stock'), findsOneWidget);
      expect(find.text('Q 500'), findsOneWidget, reason: 'a bought part shows its stock quality on the chip');
    });

    testWidgets('narrow: the readout and the pips go above the parts, nothing overflows',
        (tester) async {
      await pump(tester, const HangarShipsTab(),
          pilot: PilotSnapshot(ships: [_gladius]), size: const Size(900, 1400));
      expect(tester.takeException(), isNull);
      final readout = tester.getTopLeft(find.text('AS FITTED')).dy;
      final turrets = tester.getTopLeft(find.text('TURRETS')).dy;
      expect(readout, lessThan(turrets));
    });

    testWidgets('no ships: says how to add one', (tester) async {
      await pump(tester, const HangarShipsTab());
      expect(find.textContaining('I bought a Gladius'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Add a ship'), findsOneWidget);
    });

    testWidgets('the banner: maker, name, role and whether it is stock', (tester) async {
      await pump(tester, const HangarShipsTab(), pilot: PilotSnapshot(ships: [_gladius]));
      expect(find.text('AEGIS DYNAMICS'), findsOneWidget);
      expect(find.text('GLADIUS'), findsOneWidget);
      expect(find.text('Light fighter · stock'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Remove ship'), findsOneWidget);
    });

    testWidgets('the switcher: the open ship, "1 of 2", a tap lists them all and Add a ship',
        (tester) async {
      final shiv = OwnedShip(id: 'own-2', shipId: 'GLSN_Shiv', name: 'Shiv', addedAt: DateTime.utc(2026, 9, 29));
      await pump(tester, const HangarView(), pilot: PilotSnapshot(ships: [_gladius, shiv]));
      final chip = find.byType(ShipSwitcher);
      expect(find.descendant(of: chip, matching: find.text('Gladius')), findsOneWidget);
      expect(find.descendant(of: chip, matching: find.text('1 of 2')), findsOneWidget);

      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(MenuItemButton, 'Add a ship'), findsOneWidget);
      await tester.tap(find.widgetWithText(MenuItemButton, 'Shiv'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: chip, matching: find.text('Shiv')), findsOneWidget);
      expect(find.descendant(of: chip, matching: find.text('2 of 2')), findsOneWidget);
      expect(find.text('SHIV'), findsOneWidget, reason: 'the banner follows');
    });
  });

  group('the top bar', () {
    const lorville = CargoHold(
        commodityId: 'Q', name: 'Quantainium', scu: 32, locationId: 'lor', locationName: 'Lorville');
    const loose = CargoHold(commodityId: 'A', name: 'Agricium', scu: 8);
    final pilot = PilotSnapshot(ships: [_gladius], cargo: const [lorville, loose]);

    testWidgets('the picker follows the section: a ship, a place, then just a title', (tester) async {
      await pump(tester, const HangarView(), pilot: pilot);
      expect(find.byType(ShipSwitcher), findsOneWidget);
      expect(find.byType(PlaceSwitcher), findsNothing);

      await tester.tap(find.byIcon(Icons.inventory_2_outlined));
      await tester.pumpAndSettle();
      expect(find.byType(ShipSwitcher), findsNothing);
      expect(find.descendant(of: find.byType(PlaceSwitcher), matching: find.text('All locations')), findsOneWidget);
      expect(find.text('Quantainium'), findsOneWidget);
      expect(find.text('Agricium'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.description_outlined));
      await tester.pumpAndSettle();
      expect(find.byType(PlaceSwitcher), findsNothing);
      expect(find.text('Blueprints'), findsWidgets);
    });

    testWidgets('a place picked shows only what is kept there; the menu offers No location and Add a location', (tester) async {
      await pump(tester, const HangarView(), pilot: pilot, overrides: [
        hangarTabProvider.overrideWith((ref) => HangarTab.cargo),
        hangarPlaceProvider.overrideWith((ref) => 'lor'),
      ]);
      expect(find.descendant(of: find.byType(PlaceSwitcher), matching: find.text('Lorville')), findsOneWidget);
      expect(find.text('Quantainium'), findsOneWidget);
      expect(find.text('Agricium'), findsNothing, reason: 'kept nowhere said, not at Lorville');

      await tester.tap(find.byType(PlaceSwitcher));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(MenuItemButton, 'No location'), findsOneWidget,
          reason: 'something is kept nowhere said');
      expect(find.widgetWithText(MenuItemButton, 'Add a location'), findsOneWidget);
      expect(find.textContaining('Remove Lorville'), findsNothing, reason: 'it still holds cargo');
    });
  });

  group('history', () {
    final history = [
      ProfileChange(
          id: 'c2',
          source: ChangeSource.voice,
          utterance: 'I mined 32 SCU of Quantainium',
          summary: '32 SCU of Quantainium added',
          at: DateTime(2026, 9, 28, 14, 5)),
      ProfileChange(
          id: 'c1',
          source: ChangeSource.manual,
          summary: 'a Gladius added',
          at: DateTime(2026, 9, 28, 14),
          undone: true),
    ];

    testWidgets('every change, newest first, with Undo on those still standing', (tester) async {
      final repo = _Repo(UndoResult.undone);
      await pump(tester, const HangarHistoryTab(),
          history: history,
          overrides: [pilotProfileRepositoryProvider.overrideWith((ref) async => repo)]);
      expect(find.text('32 SCU of Quantainium added'), findsOneWidget);
      expect(find.textContaining('"I mined 32 SCU of Quantainium"'), findsOneWidget);
      expect(find.text('Undone'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(repo.undone, ['c2']);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('an undo a later change blocks says so', (tester) async {
      final repo = _Repo(UndoResult.changedSince);
      await pump(tester, const HangarHistoryTab(),
          history: history,
          overrides: [pilotProfileRepositoryProvider.overrideWith((ref) async => repo)]);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Something changed it since'), findsOneWidget);
    });
  });

  group('pictures', () {
    Future<void> pumpPicture(WidgetTester tester, {required bool on, required ImageFetcher fetcher}) async {
      final dir = Directory.systemTemp.createTempSync('ava_pics_');
      addTearDown(() {
        try {
          dir.deleteSync(recursive: true);
        } on FileSystemException {
          // Windows: the image decoder may still hold the file.
        }
      });
      final catalog = _Catalog()..pictureLinks['AEGS_Gladius'] = 'https://x.test/gladius.png';
      await pump(
        tester,
        const EntityPicture(kind: EntityKind.ship, id: 'AEGS_Gladius'),
        catalog: catalog,
        overrides: [
          // Ships always show their photo in the app; the switch is what this tests.
          shipPicturesProvider.overrideWithValue(on),
          showPicturesProvider.overrideWithValue(on),
          diskImageCacheProvider.overrideWith((ref) async => DiskImageCache(dir: dir, fetcher: fetcher)),
        ],
      );
      // The fetch and the file write are real I/O: give it real time, and
      // frames to pick the result up. Up to ~2 s: a loaded machine (the full
      // suite in parallel) overran 400 ms; the loop leaves as soon as it shows.
      for (var i = 0; i < 100 && find.byType(Image).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
    }

    testWidgets('off: nothing is fetched, the kind icon stands in', (tester) async {
      final fetcher = _Fetcher();
      await pumpPicture(tester, on: false, fetcher: fetcher);
      expect(fetcher.asked, isEmpty);
      expect(find.byIcon(Icons.rocket_launch_outlined), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('on: fetched once and shown', (tester) async {
      final fetcher = _Fetcher();
      await pumpPicture(tester, on: true, fetcher: fetcher);
      expect(fetcher.asked, ['https://x.test/gladius.png']);
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('an item with no picture shows its type\'s icon', (tester) async {
      await pump(tester, const EntityPicture(kind: EntityKind.item, id: 'Panther_S3'));
      final icon = tester.widget<ItemGlyphIcon>(find.byType(ItemGlyphIcon));
      expect(icon.glyph, ItemGlyph.repeater);
      expect(find.byIcon(Icons.memory_outlined), findsNothing);
    });

    testWidgets('a failed fetch keeps the icon', (tester) async {
      final fetcher = _Fetcher(fail: true);
      await pumpPicture(tester, on: true, fetcher: fetcher);
      expect(fetcher.asked, hasLength(1));
      expect(find.byIcon(Icons.rocket_launch_outlined), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });
  });
}

class _Fetcher implements ImageFetcher {
  _Fetcher({this.fail = false});

  final bool fail;
  final asked = <String>[];

  /// A 1x1 transparent PNG.
  static const _png = [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
    0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
    0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
    0x42, 0x60, 0x82,
  ];

  @override
  Future<List<int>> get(Uri url) async {
    asked.add('$url');
    if (fail) throw const SocketException('offline');
    return _png;
  }
}
