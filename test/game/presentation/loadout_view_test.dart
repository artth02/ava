import 'package:ava/core/logging/console_log.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/loadout/loadout.dart';
import 'package:ava/game/domain/loadout/part_quality.dart';
import 'package:ava/game/domain/lore/item_glyph.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/profile/hangar_catalog.dart';
import 'package:ava/game/domain/profile/pilot_profile.dart';
import 'package:ava/game/presentation/screens/hangar/hangar_ships_tab.dart';
import 'package:ava/game/presentation/screens/hangar/hangar_widgets.dart';
import 'package:ava/game/domain/loadout/personal_loadout.dart';
import 'package:ava/game/presentation/screens/loadout/body_figure.dart';
import 'package:ava/game/presentation/screens/loadout/body_layout.dart';
import 'package:ava/game/presentation/screens/loadout/loadout_view.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/hangar_providers.dart';
import 'package:ava/presentation/providers/lore_providers.dart';
import 'package:ava/presentation/providers/profile_providers.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _suit = ItemSpec(id: 'suit', name: 'Inmate Worksuit', type: 'Char_Armor_Undersuit');
const _core = ItemSpec(id: 'core', name: 'Palatino Core', type: 'Char_Armor_Torso', subType: 'Heavy');
const _helmetA = ItemSpec(id: 'helmA', name: 'Argus Helmet', type: 'Char_Armor_Helmet', subType: 'Light');
const _helmetB = ItemSpec(id: 'helmB', name: 'Palatino Helmet', type: 'Char_Armor_Helmet', subType: 'Heavy');
const _rifle = ItemSpec(id: 'rifle', name: 'P4-AR Rifle', type: 'WeaponPersonal', subType: 'Medium', size: 3);
const _scope = ItemSpec(id: 'scope', name: 'TS-25 Basara', type: 'WeaponAttachment', subType: 'IronSight', size: 2);
const _lightCore = ItemSpec(id: 'lightCore', name: 'Argus Core', type: 'Char_Armor_Torso', subType: 'Light');
const _bigPack = ItemSpec(id: 'bigPack', name: 'Venture Pack', type: 'Char_Armor_Backpack', subType: 'Personal', size: 3);

class _Catalog implements HangarCatalog {
  static const _all = [_suit, _core, _helmetA, _helmetB, _rifle, _scope, _lightCore, _bigPack];

  @override
  Future<List<PortSpec>> itemPorts(String itemId) async => switch (itemId) {
        // An undersuit holds the armor pieces.
        'suit' => const [
            PortSpec(path: 'Armor_Helmet', name: 'Armor_Helmet', editable: true, fits: [PortFit('Char_Armor_Helmet')]),
            PortSpec(path: 'Armor_Torso', name: 'Armor_Torso', editable: true, fits: [PortFit('Char_Armor_Torso')]),
            PortSpec(path: 'Armor_Arms', name: 'Armor_Arms', editable: true, fits: [PortFit('Char_Armor_Arms')]),
            PortSpec(path: 'Armor_Legs', name: 'Armor_Legs', editable: true, fits: [PortFit('Char_Armor_Legs')]),
          ],
        'lightCore' => const [
            PortSpec(
                path: 'backpack', name: 'backpack', editable: true, minSize: 1, maxSize: 1, fits: [PortFit('Char_Armor_Backpack')]),
          ],
        'core' => const [
            PortSpec(
                path: 'backpack', name: 'backpack', editable: true, minSize: 1, maxSize: 3, fits: [PortFit('Char_Armor_Backpack')]),
            PortSpec(
                path: 'wep_stocked_3',
                name: 'wep_stocked_3',
                editable: true,
                minSize: 2,
                maxSize: 5,
                fits: [PortFit('WeaponPersonal', 'Medium')]),
            PortSpec(path: 'magAttach_1', name: 'magAttach_1', editable: true, fits: [PortFit('WeaponAttachment', 'Magazine')]),
            PortSpec(
                path: 'magazine_attach_2',
                name: 'magazine_attach_2',
                editable: true,
                fits: [PortFit('WeaponAttachment', 'Magazine')]),
            PortSpec(path: 'gadget_attach_1', name: 'gadget_attach_1', editable: true, fits: [PortFit('Gadget')]),
            PortSpec(path: 'utility_attach_2', name: 'utility_attach_2', editable: true, fits: [PortFit('Gadget')]),
            PortSpec(path: 'medPen_attach_1', name: 'medPen_attach_1', editable: true, fits: [PortFit('FPS_Consumable')]),
            PortSpec(path: 'oxyPen_attach_1', name: 'oxyPen_attach_1', editable: true, fits: [PortFit('FPS_Consumable')]),
          ],
        'rifle' => const [
            PortSpec(
                path: 'optics_attach',
                name: 'optics_attach',
                editable: true,
                minSize: 1,
                maxSize: 2,
                fits: [PortFit('WeaponAttachment', 'IronSight')]),
          ],
        _ => const [],
      };

  @override
  Future<List<PortSpec>> shipPorts(String shipId) async => const [];

  @override
  Future<Map<String, ItemSpec>> items(Iterable<String> ids) async =>
      {for (final s in _all) if (ids.contains(s.id)) s.id: s};

  @override
  Future<Map<String, PartOption>> partOptions(Iterable<String> ids) async =>
      {for (final s in _all) if (ids.contains(s.id)) s.id: PartOption(spec: s)};

  @override
  Future<List<PartOption>> partsFor(PortSpec port) async => [
        for (final s in _all)
          if (port.accepts(s)) PartOption(spec: s),
      ];

  @override
  Future<Map<String, Map<Measure, MeasureValue>>> partStats(Iterable<String> ids) async => {
        for (final id in ids)
          if (_stats[id] case final m?) id: {for (final e in m.entries) e.key: MeasureValue.number(e.value)},
      };

  static const _stats = {
    'suit': {Measure.damageReduction: 5.0, Measure.gforceResistance: 90.0},
    'core': {
      Measure.damageReduction: 40.0,
      Measure.stunReduction: 60.0,
      Measure.gforceResistance: -50.0,
      Measure.temperatureMin: -70.0,
      Measure.temperatureMax: 100.0,
    },
    'rifle': {Measure.dps: 162.0, Measure.spreadMin: 0.18, Measure.spreadMax: 5.0},
    'scope': {Measure.zoom: 2.0, Measure.zoomMax: 5.0},
  };

  @override
  Future<Map<String, ItemGlyph>> itemGlyphs() async => const {};

  @override
  Future<Map<String, String>> pictures(EntityKind kind, Iterable<String> ids) async => const {};

  @override
  Future<List<EntityRef>> search(EntityKind kind, String query, {int limit = 40}) async => const [];

  @override
  Future<BlueprintInfo?> blueprint(String id) async => null;

  @override
  Future<Map<Measure, MeasureValue>> shipStats(String shipId) async => const {};

  @override
  Future<ShipInfo?> shipInfo(String shipId) async => null;

  @override
  Future<Map<String, List<QualityModifier>>> qualityModifiers(Iterable<String> itemIds) async => const {};

  @override
  Future<List<({String id, String name})>> blueprintsFor(EntityRef target) async => const [];

  @override
  Future<({double price, String where})?> bestSellPrice(String commodityId) async => null;
}

final _bounty = PersonalLoadout(id: 'L1', name: 'Bounty run', createdAt: DateTime.utc(2026, 9, 28));

void main() {
  late List<(List<ProfileEdit>, String)> edits;
  setUp(() => edits = []);

  Future<void> pump(WidgetTester tester,
      {PilotSnapshot pilot = PilotSnapshot.empty, Size size = const Size(1300, 1000)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final store = await SettingsStore.open();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        settingsStoreProvider.overrideWithValue(store),
        consoleLogProvider.overrideWithValue(ConsoleLog()),
        pilotSnapshotProvider.overrideWith((ref) => Stream.value(pilot)),
        hangarCatalogProvider.overrideWith((ref) async => _Catalog()),
        corpusMetaProvider.overrideWith((ref) async => null),
        hangarEditProvider.overrideWithValue((e, summary) async {
          edits.add((e, summary));
          return ProfileChange(id: 'c', source: ChangeSource.manual, summary: summary, at: DateTime.utc(2026));
        }),
      ],
      child: MaterialApp(
        theme: AvaTheme.build(),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: const Scaffold(body: LoadoutView()),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('no loadouts: says how to start; New makes "Loadout 1"', (tester) async {
    await pump(tester);
    expect(find.textContaining('No loadouts yet'), findsOneWidget);
    await tester.tap(find.text('New loadout'));
    await tester.pumpAndSettle();
    final add = edits.single.$1.single as AddLoadout;
    expect(add.name, 'Loadout 1');
    expect(add.copyOf, isNull);
  });

  final dressed = PilotSnapshot(loadouts: [
    _bounty,
  ], gear: const [
    GearFitting(loadoutId: 'L1', slotPath: 'undersuit', itemId: 'suit', itemName: 'Inmate Worksuit'),
    GearFitting(loadoutId: 'L1', slotPath: 'core', itemId: 'core', itemName: 'Palatino Core'),
    GearFitting(loadoutId: 'L1', slotPath: 'wep_stocked_3', itemId: 'rifle', itemName: 'P4-AR Rifle'),
    GearFitting(loadoutId: 'L1', slotPath: 'wep_stocked_3/optics_attach', itemId: 'scope', itemName: 'TS-25'),
  ]);

  testWidgets('the body layout: armor tiles round the pilot, the weapon numbered with its '
      'attachment tiles and its numbers, the protection panel, the figure tinted', (tester) async {
    await pump(tester, pilot: dressed);
    expect(find.byType(BodyLayout), findsOneWidget);
    for (final label in ['HELMET', 'CORE (TORSO)', 'UNDERSUIT', 'BACKPACK', 'PRIMARY WEAPON']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    for (final label in ['ARMS', 'LEGS']) {
      expect(find.text(label), findsNWidgets(2), reason: '$label: its slot, and its protection');
    }
    expect(find.text('OPTIC'), findsOneWidget, reason: 'the rifle brings its optic slot');
    expect(find.text('Palatino Core'), findsOneWidget);
    expect(find.text('P4-AR Rifle'), findsOneWidget, reason: 'its equipment row');
    expect(find.text('162 DPS'), findsOneWidget);
    expect(find.text('43%'), findsOneWidget, reason: 'torso protection in the panel');
    final pictures = tester.widgetList<EntityPicture>(
        find.descendant(of: find.byType(BodyLayout), matching: find.byType(EntityPicture)));
    expect(pictures, isNotEmpty);
    expect(pictures.map((p) => p.background).toSet(), {Colors.transparent},
        reason: 'an opaque box behind an icon hides the tile\'s ripple');
    final figure = tester.widget<CustomPaint>(
        find.byWidgetPredicate((w) => w is CustomPaint && w.painter is BodyFigurePainter));
    final painter = figure.painter! as BodyFigurePainter;
    expect(painter.protection[BodyArea.torso], 43);
    expect(painter.protection[BodyArea.head], 5, reason: 'the undersuit alone');
    expect(painter.backpack, isFalse);
    expect(find.descendant(of: find.byType(LoadoutView), matching: find.byType(Tooltip)), findsNothing);
  });

  testWidgets('a tile opens its slot\'s picker; the figure\'s torso opens the core\'s', (tester) async {
    await pump(tester, pilot: dressed);
    await tester.tap(find.text('HELMET'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a part · Helmet'), findsOneWidget);
    await tester.tap(find.text('Argus Helmet'));
    await tester.pumpAndSettle();
    expect((edits.last.$1.single as FitGear).parts.single.slotPath, 'helmet');

    final figure = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is BodyFigurePainter);
    await tester.tapAt(tester.getTopLeft(figure) + const Offset(110, 160));
    await tester.pumpAndSettle();
    expect(find.text('Choose a part · Core (torso)'), findsOneWidget);
  });

  testWidgets('the belt is grouped like the game\'s: magazines (magAttach ones too), utility, '
      'medical, each with how many are filled', (tester) async {
    await pump(tester, pilot: dressed);
    for (final title in ['MAGAZINES', 'UTILITY', 'MEDICAL']) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text('THROWABLES'), findsNothing, reason: 'this core has no grenade pouch');
    expect(find.text('0/2'), findsNWidgets(3), reason: 'two magazine pouches, two utility slots, two pens, none filled');
    expect(find.text('MELEE'), findsOneWidget, reason: 'the second utility clip holds the knife');
    expect(find.text('2'), findsOneWidget, reason: 'a magazine tile shows its number only');
    expect(find.text('GADGET 1'), findsOneWidget);
    expect(find.text('MED PEN 1'), findsOneWidget);
    expect(find.text('PEN 1'), findsOneWidget);
    expect(find.textContaining('MAGATTACH'), findsNothing);
  });

  testWidgets('no core, no backpack: the slot says why and does not open', (tester) async {
    await pump(tester, pilot: PilotSnapshot(loadouts: [_bounty]));
    expect(find.text('Needs a core'), findsOneWidget, reason: 'nothing to hang a backpack on');
    await tester.tap(find.text('BACKPACK'));
    await tester.pumpAndSettle();
    expect(find.byType(PartPickerDialog), findsNothing, reason: 'a blocked slot does not open');
  });

  testWidgets('sizes follow the game: a light core takes off a size 3 pack in the same edit', (tester) async {
    await pump(tester,
        pilot: PilotSnapshot(loadouts: [_bounty], gear: const [
          GearFitting(loadoutId: 'L1', slotPath: 'undersuit', itemId: 'suit', itemName: 'Inmate Worksuit'),
          GearFitting(loadoutId: 'L1', slotPath: 'core', itemId: 'core', itemName: 'Palatino Core'),
          GearFitting(loadoutId: 'L1', slotPath: 'backpack', itemId: 'bigPack', itemName: 'Venture Pack'),
        ]));
    expect(find.text('Venture Pack'), findsOneWidget, reason: 'a heavy core carries a size 3 pack');
    await tester.tap(find.text('CORE (TORSO)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Argus Core'));
    await tester.pumpAndSettle();
    final (changes, summary) = edits.last;
    expect((changes.first as FitGear).parts.single.itemId, 'lightCore');
    expect((changes.last as ClearGear).slotPaths, ['backpack']);
    expect(summary, contains('Venture Pack taken off: no longer fits'));
  });

  test('loadoutScale: the whole layout when it reads, else a floor and the tab scrolls', () {
    final whole = loadoutScale(const Size(1900, 1100));
    expect(whole, greaterThan(kMinLoadoutScale), reason: 'a big window fits it whole');
    expect(loadoutScale(const Size(1000, 480)), kMinLoadoutScale,
        reason: 'a short window keeps the tiles readable and scrolls (it shrank to ~0.5 before)');
    expect(loadoutScale(const Size(600, 1000)), closeTo((600 - 24) / kBodyLayoutSize.width, 1e-9),
        reason: 'never wider than the tab');
  });

  testWidgets('a short window scrolls rather than shrinking the tiles', (tester) async {
    await pump(tester, pilot: dressed, size: const Size(1100, 600));
    expect(find.byType(BodyLayout), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(BodyLayout), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('43%').hitTestable(), findsOneWidget, reason: 'the protection panel, scrolled to');
  });

  testWidgets('there is no list: a narrow tab shows the layout too, scaled to fit', (tester) async {
    await pump(tester, pilot: dressed, size: const Size(600, 1000));
    expect(find.byType(BodyLayout), findsOneWidget);
    expect(find.text('List'), findsNothing);
    expect(find.text('Layout'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('what it adds up to: the weapon tile with its handling, the panel with the totals',
      (tester) async {
    await pump(tester, pilot: dressed);
    expect(find.text('0.18-5°'), findsOneWidget, reason: 'the rifle\'s spread');
    expect(find.text('2x / 5x'), findsOneWidget, reason: 'its optic\'s zoom');
    expect(find.text('+40%'), findsOneWidget, reason: 'g-force: +90 and -50');
    expect(find.text('-70/100°C'), findsOneWidget);
    expect(find.descendant(of: find.byType(LoadoutView), matching: find.byType(Tooltip)), findsNothing,
        reason: 'no tooltip in a list on Windows (AXTree)');
  });


  testWidgets('the picker lists what fits, owned first and tagged, "Owned only" narrows it; '
      'a pick fits the slot', (tester) async {
    await pump(tester,
        pilot: PilotSnapshot(
          loadouts: [_bounty],
          inventory: const [InventoryItem(itemId: 'helmB', name: 'Palatino Helmet', quantity: 1)],
        ));
    await tester.tap(find.text('HELMET'));
    await tester.pumpAndSettle();
    final picker = find.byType(PartPickerDialog);
    expect(picker, findsOneWidget);
    final names = [
      for (final t in tester.widgetList<ListTile>(find.descendant(of: picker, matching: find.byType(ListTile))))
        ((t.title as Row).children.first as Flexible).child is Text
            ? (((t.title as Row).children.first as Flexible).child as Text).data
            : null,
    ];
    expect(names, ['Palatino Helmet', 'Argus Helmet'], reason: 'owned first');
    expect(find.descendant(of: picker, matching: find.text('OWNED')), findsOneWidget);

    await tester.tap(find.text('Owned only'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: picker, matching: find.text('Argus Helmet')), findsNothing);

    await tester.tap(find.descendant(of: picker, matching: find.text('Palatino Helmet')));
    await tester.pumpAndSettle();
    final fit = edits.single.$1.single as FitGear;
    expect(fit.loadoutId, 'L1');
    expect(fit.parts.single.slotPath, 'helmet');
    expect(fit.parts.single.itemId, 'helmB');
  });

  testWidgets('wearing, duplicating and deleting are edits like any other', (tester) async {
    await pump(tester, pilot: PilotSnapshot(loadouts: [_bounty]));
    await tester.tap(find.text("I'm wearing this"));
    await tester.pumpAndSettle();
    expect((edits.last.$1.single as SetWearing).loadoutId, 'L1');
    await tester.tap(find.text('Duplicate'));
    await tester.pumpAndSettle();
    expect((edits.last.$1.single as AddLoadout).copyOf, 'L1');
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect((edits.last.$1.single as RemoveLoadout).loadoutId, 'L1');
    expect(edits.last.$2, 'Bounty run deleted');
  });
}
