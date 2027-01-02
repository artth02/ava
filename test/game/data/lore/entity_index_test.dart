import 'package:ava/game/data/db/database.dart' show EntityName;
import 'package:ava/game/data/lore/entity_index.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:flutter_test/flutter_test.dart';

EntityName _entity({
  required String id,
  required String name,
  required String nameNorm,
  required String kind,
  String? family,
}) =>
    EntityName(id: id, name: name, nameNorm: nameNorm, kind: kind, family: family);

void main() {
  final entities = [
    _entity(
      id: 'klwe_laserrepeater_s3',
      name: 'CF-337 Panther Repeater',
      nameNorm: 'cf 337 panther repeater',
      kind: 'item',
      family: 'KLWE:WeaponGun:LaserRepeater',
    ),
    _entity(
      id: 'klwe_laserrepeater_s1',
      name: 'CF-117 Badger Repeater',
      nameNorm: 'cf 117 badger repeater',
      kind: 'item',
      family: 'KLWE:WeaponGun:LaserRepeater',
    ),
    _entity(id: 'aegs_gladius', name: 'Gladius', nameNorm: 'gladius', kind: 'ship'),
    _entity(
        id: 'quantainium', name: 'Quantainium', nameNorm: 'quantainium', kind: 'commodity'),
    _entity(id: 'stanton-levski', name: 'Levski', nameNorm: 'levski', kind: 'location'),
    _entity(
      id: 'ShipAmmoSize3',
      name: 'Ship Ammunition - Size 3',
      nameNorm: 'ship ammunition size 3',
      kind: 'commodity',
    ),
  ];

  late EntityIndex index;
  setUp(() => index = EntityIndex.build(entities));

  test('exact match resolves at score 1.0', () {
    final hits = index.resolve('tell me about the gladius');
    expect(hits, isNotEmpty);
    expect(hits.first.ref.id, 'aegs_gladius');
    expect(hits.first.score, 1.0);
  });

  test('a multi-word exact name wins over any partial word match', () {
    final hits = index.resolve('what does the panther repeater do');
    expect(hits.first.ref.id, 'klwe_laserrepeater_s3');
    expect(hits.first.matchedText, 'panther repeater');
  });

  test('fuzzy match tolerates an STT misspelling', () {
    final hits = index.resolve('where do i get the panther repeeter');
    expect(hits, isNotEmpty);
    expect(hits.first.ref.id, 'klwe_laserrepeater_s3');
    expect(hits.first.score, 0.8);
  });

  test('phonetic match tolerates a homophone-shaped misspelling', () {
    final hits = index.resolve('tell me about the gladios');
    expect(hits, isNotEmpty);
    expect(hits.first.ref.id, 'aegs_gladius');
  });

  test('a family alias resolves to a family-only hit', () {
    final hits = index.resolve('where do i buy a laser repeater');
    expect(hits, isNotEmpty);
    final hit = hits.first;
    expect(hit.family, 'WeaponGun:LaserRepeater');
    expect(hit.ref.id, hit.family);
    expect(hit.score, 0.7);
  });

  test('a mark inside a ship name is optional, and what follows it names the ship '
      '(4.10.2 renamed the Constellations to "Mk IV", and "Centaurus" matched the Centauri system)', () {
    final index = EntityIndex.build([
      ...entities,
      _entity(id: 'RSI_Constellation_Andromeda', name: 'Constellation Mk IV Andromeda',
          nameNorm: 'constellation mk iv andromeda', kind: 'ship'),
      _entity(id: 'RSI_Constellation_Mk5_Centaurus', name: 'Constellation Mk V Centaurus',
          nameNorm: 'constellation mk v centaurus', kind: 'ship'),
      _entity(id: 'centauri', name: 'Centauri', nameNorm: 'centauri', kind: 'location'),
    ]);
    for (final (q, id) in [
      ('tell me about the constellation andromeda', 'RSI_Constellation_Andromeda'),
      ('tell me about the andromeda', 'RSI_Constellation_Andromeda'),
      ('tell me about the constellation centaurus', 'RSI_Constellation_Mk5_Centaurus'),
      ('where can i buy the centaurus', 'RSI_Constellation_Mk5_Centaurus'),
    ]) {
      expect(index.resolve(q).first.ref.id, id, reason: q);
    }
    expect(index.resolve('how far is centauri').first.ref.id, 'centauri');
  });

  test('a type said in the plural is the type ("laser repeaters")', () {
    final hit = index.resolve('where can i buy some laser repeaters').single;
    expect(hit.ref.id, 'WeaponGun:LaserRepeater');
  });

  test('a head word several types share is a group of all of them ("repeaters": '
      'found live, "where can I buy some repeaters" found nothing)', () {
    final index = EntityIndex.build([
      ...entities,
      _entity(
        id: 'BEHR_BallisticRepeater_S1',
        name: 'Revenant Repeater',
        nameNorm: 'revenant repeater',
        kind: 'item',
        family: 'BEHR:WeaponGun:BallisticRepeater',
      ),
    ]);
    for (final q in ['where can i buy some repeaters', 'where can i buy a repeater']) {
      final hit = index.resolve(q).single;
      expect(isGroupId(hit.ref.id), isTrue, reason: q);
      expect(index.groupMembers(hit.ref.id).toSet(),
          {'klwe_laserrepeater_s3', 'klwe_laserrepeater_s1', 'BEHR_BallisticRepeater_S1'});
    }
    // One type alone keeps its own name: no "repeater" group of just one.
    expect(EntityIndex.build(entities).resolve('where can i buy a repeater'), isEmpty);
  });

  test('a type alias spans every maker — "laser repeater" is not whichever '
      "maker's family happened to be indexed last (found live: Aopoa's lone "
      "Yeng'tu Repeater shadowed Klaus & Werner's eleven)", () {
    final index = EntityIndex.build([
      ...entities,
      _entity(
        id: 'AOPOA_LaserRepeater_S3',
        name: 'Yeng’tu Repeater',
        nameNorm: 'yeng tu repeater',
        kind: 'item',
        family: 'AOPOA:WeaponGun:LaserRepeater',
      ),
    ]);
    final hit = index.resolve('how heavy is a laser repeater').first;
    expect(hit.family, 'WeaponGun:LaserRepeater');
    expect(hit.ref.name, 'laser repeater');
  });

  test('stopwords alone never match', () {
    final hits = index.resolve('the and a');
    expect(hits, isEmpty);
  });

  test('resolves a commodity by name', () {
    final hits = index.resolve('where can i mine quantainium');
    expect(hits.first.ref.kind, EntityKind.commodity);
    expect(hits.first.ref.id, 'quantainium');
  });

  test('resolves a location by name', () {
    final hits = index.resolve('is levski a good place to trade');
    expect(hits.first.ref.kind, EntityKind.location);
    expect(hits.first.ref.id, 'stanton-levski');
  });

  test('a trailing bare-number pair ("size 3") is not indexed as a nickname '
      '— a "size 3 laser repeater" question must resolve the weapon family, '
      'not the unrelated "Ship Ammunition - Size 3" commodity it would '
      'otherwise exact-match on', () {
    final hits = index.resolve('how far does a size 3 laser repeater reach');
    expect(hits, isNotEmpty);
    expect(hits.first.ref.id, isNot('ShipAmmoSize3'));
    expect(hits.map((h) => h.ref.id), isNot(contains('ShipAmmoSize3')));
  });

  test('the commodity is still resolvable by its full name', () {
    final hits = index.resolve('where can i buy ship ammunition size 3');
    expect(hits.first.ref.id, 'ShipAmmoSize3');
  });

  group('found live on the real corpus', () {
    final live = EntityIndex.build([
      ...entities,
      _entity(id: 'Agricium', name: 'Agricium', nameNorm: 'agricium', kind: 'commodity'),
      _entity(
          id: 'AgriciumOre', name: 'Agricium (Ore)', nameNorm: 'agricium ore', kind: 'commodity'),
      _entity(id: 'Shiv', name: 'Shiv', nameNorm: 'shiv', kind: 'ship'),
      _entity(id: 'QDRV_Ranger', name: 'Ranger', nameNorm: 'ranger', kind: 'item'),
      _entity(id: 'STOP', name: 'STOP', nameNorm: 'stop', kind: 'item'),
      _entity(id: 'Glow', name: 'Glow', nameNorm: 'glow', kind: 'commodity'),
      _entity(id: 'WAR', name: "'WAR' Cannon", nameNorm: 'war cannon', kind: 'item'),
      _entity(
          id: 'Ares_Ion',
          name: 'Ares Star Fighter Ion',
          nameNorm: 'ares star fighter ion',
          kind: 'ship'),
    ]);

    test('an exact name beats a fuzzy match on a longer window around it — '
        '"agricium for" is one edit from "agricium ore"', () {
      final hits = live.resolve('where can i sell agricium for the most');
      expect(hits.first.ref.id, 'Agricium');
      expect(hits.first.score, 1.0);
    });

    test('a window starting or ending on filler never fuzzy-matches — "where '
        'can i" sounds like "war cannon", "fighter is" is two edits from the '
        '"fighter ion" alias', () {
      expect(live.resolve('where can i sell agricium').map((h) => h.ref.id),
          isNot(contains('WAR')));
      expect(live.resolve('which light fighter is the fastest'), isEmpty);
    });

    test('a generic noun alone ("ship") never fuzzy-matches a name ("Shiv")', () {
      expect(live.resolve("what's the fastest ship"), isEmpty);
    });

    test('question vocabulary never fuzzy-matches a name — "range" is one edit '
        'from the Ranger quantum drive, and the parser then blanked "range" '
        'as that name', () {
      final hits = live.resolve("What's the range of the Panther Repeater?");
      expect(hits.map((h) => h.ref.id), ['klwe_laserrepeater_s3']);
      expect(live.resolve('top speed'), isEmpty);
      expect(live.resolve('rate of fire'), isEmpty);
    });


    test('comparison words never fuzzy-match a name — "slow" is one edit from '
        'the commodity Glow', () {
      expect(live.resolve('so which one is slow then'), isEmpty);
      expect(live.resolve('which is faster'), isEmpty);
    });
    test('a possessive "s" is filler — "gladius\'s top speed" left "s top", one '
        'edit from an item named STOP', () {
      final hits = live.resolve("What's the Gladius's top speed?");
      expect(hits.map((h) => h.ref.id), ['aegs_gladius']);
    });

    test('a misheard name still fuzzy-matches when it is not a question word', () {
      expect(live.resolve('tell me about the rangr').first.ref.id, 'QDRV_Ranger');
      expect(live.resolve('tell me about the ranger').first.score, 1.0);
    });
  });

  group('groups and spoken names (tool/lore/audit_corpus.dart findings)', () {
    EntityName ship(String id, String name) => _entity(
        id: id,
        name: name,
        nameNorm: name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
            .replaceAll(RegExp(r'\s+'), ' ').trim(),
        kind: 'ship');
    final fleet = EntityIndex.build([
      ...entities,
      ship('ANVL_Hornet_F7C_Mk2', 'F7C Hornet Mk II'),
      ship('ANVL_Hornet_F7A_Mk2', 'F7A Hornet Mk II'),
      ship('ANVL_Hornet_F7CS_Mk2', 'F7C-S Hornet Ghost Mk II'),
      ship('ANVL_Hornet_F7CS', 'F7C-S Hornet Ghost Mk I'),
      ship('ANVL_Hornet_F7CM_Mk2', 'F7C-M Super Hornet Mk II'),
      ship('ANVL_Hornet_F7C_Wildfire', 'F7C Hornet Wildfire Mk I'),
      ship('MISC_Freelancer', 'MISC Freelancer'),
      ship('MISC_Freelancer_MAX', 'MISC Freelancer MAX'),
      ship('MISC_Hull_A', 'MISC Hull A'),
      ship('MISC_Hull_C', 'MISC Hull C'),
      ship('AEGS_Gladius_Valiant', 'Gladius Valiant'),
      for (final (id, name) in [
        ('MRCK_S03_BEHR_MSD_313', 'MSD-313 Missile Rack'),
        ('MRCK_S04_BEHR_MSD_442', 'MSD-442 Missile Rack'),
        ('MRCK_S05_BEHR_MSD_543', 'MSD-543 Missile Rack'),
      ])
        _entity(
            id: id,
            name: name,
            nameNorm: name.toLowerCase().replaceAll('-', ' '),
            kind: 'item',
            family: 'BEHR:MissileLauncher:MissileRack'),
      for (final (id, name) in [
        ('Mount_Gimbal_S1', 'VariPuck S1 Gimbal Mount'),
        ('Mount_Gimbal_S2', 'VariPuck S2 Gimbal Mount'),
      ])
        _entity(
            id: id,
            name: name,
            nameNorm: name.toLowerCase(),
            kind: 'item',
            family: 'UNKN:Turret:GunTurret'),
    ]);

    test('a series word is a group of every variant whose name holds it — the '
        'Super Hornet included; "The Hornet\'s radar signature" found none', () {
      final hit = fleet.resolve("What's the Hornet's radar signature?").single;
      expect(isGroupId(hit.ref.id), isTrue);
      expect(hit.family, hit.ref.id, reason: 'the family-hit convention');
      expect(hit.ref.kind, EntityKind.ship);
      expect(hit.ref.name, 'Hornet');
      expect(fleet.groupMembers(hit.ref.id),
          containsAll(['ANVL_Hornet_F7C_Mk2', 'ANVL_Hornet_F7CM_Mk2', 'ANVL_Hornet_F7CS']));
      expect(fleet.groupMembers(hit.ref.id), hasLength(6));
    });

    test('a spoken name without the part code names one ship', () {
      expect(fleet.resolve('hornet ghost mk ii').single.ref.id, 'ANVL_Hornet_F7CS_Mk2');
      expect(fleet.resolve('the super hornet').single.ref.name, 'F7C-M Super Hornet Mk II');
      final ghosts = fleet.resolve('hornet ghost').single;
      expect(ghosts.ref.name, 'Hornet Ghost');
      expect(fleet.groupMembers(ghosts.ref.id), hasLength(2));
    });

    test('a name over four words matches whole — the window stopped at four, so '
        '"F7C Hornet Wildfire Mk I" fell to a shared "mk i" alias', () {
      expect(fleet.resolve('tell me about the F7C Hornet Wildfire Mk I').first.ref.id,
          'ANVL_Hornet_F7C_Wildfire');
    });

    test('"mk ii" alone names nothing — it resolved to an arbitrary Mk II', () {
      expect(fleet.resolve('ghost mk ii').map((h) => h.ref.id),
          isNot(contains('ANVL_Hornet_F7C_Mk2')));
      expect(fleet.resolve('mk ii'), isEmpty);
    });

    test('a leading maker code is not part of the spoken name', () {
      final hit = fleet.resolve('freelancer').single;
      expect(fleet.groupMembers(hit.ref.id), ['MISC_Freelancer', 'MISC_Freelancer_MAX']);
      expect(fleet.resolve('freelancer max').single.ref.id, 'MISC_Freelancer_MAX');
      expect(fleet.resolve('hull c').single.ref.id, 'MISC_Hull_C');
      expect(fleet.resolve('hull a').single.ref.id, 'MISC_Hull_A');
    });

    test('stat vocabulary is never a series — "hull health" keeps its attribute', () {
      expect(fleet.resolve('hull health of the gladius').map((h) => h.ref.id), ['aegs_gladius']);
    });

    test('a real name beats the series it starts — "gladius" is the Gladius', () {
      expect(fleet.resolve('gladius').single.ref.id, 'aegs_gladius');
    });

    test('an item alias several items share is never an arbitrary one of them — '
        '"missile rack" picked one of 102 over its own type family', () {
      final racks = fleet.resolve('tell me about the missile rack').single;
      expect(racks.ref.id, 'MissileLauncher:MissileRack', reason: 'the type family wins');

      final mounts = fleet.resolve('tell me about the gimbal mount').single;
      expect(isGroupId(mounts.ref.id), isTrue);
      expect(mounts.ref.kind, EntityKind.item);
      expect(mounts.ref.name, 'Gimbal Mount');
      expect(fleet.groupMembers(mounts.ref.id), ['Mount_Gimbal_S1', 'Mount_Gimbal_S2']);
    });

    test('a full-name tie picks the variant the corpus knows most about, then '
        'the shortest id — "Cutlass Black" was its Best In Show edition, which '
        'no terminal rents', () {
      EntityName cutlass(String id, int weight) => EntityName(
          id: id, name: 'Cutlass Black', nameNorm: 'cutlass black', kind: 'ship', weight: weight);
      final byWeight = EntityIndex.build([
        cutlass('DRAK_Cutlass_Black_BIS2950', 26),
        cutlass('DRAK_Cutlass_Black', 55),
      ]);
      expect(byWeight.resolve('cutlass black').single.ref.id, 'DRAK_Cutlass_Black');

      final byId = EntityIndex.build([
        cutlass('DRAK_Cutlass_Black_BIS2950', 26),
        cutlass('DRAK_Cutlass_Black', 26),
      ]);
      expect(byId.resolve('cutlass black').single.ref.id, 'DRAK_Cutlass_Black',
          reason: 'equal data: the base id');
    });

    test('a name a ship and a part share is the ship, unless the part is what the words say', () {
      final shared = EntityIndex.build(const [
        EntityName(id: 'POWR_Eclipse', name: 'Eclipse', nameNorm: 'eclipse', kind: 'item', family: 'TYDT:PowerPlant:Power'),
        EntityName(id: 'AEGS_Eclipse', name: 'Eclipse', nameNorm: 'eclipse', kind: 'ship'),
        EntityName(id: 'ANVL_Arrow', name: 'Arrow', nameNorm: 'arrow', kind: 'ship'),
      ]);
      String first(String text) => shared.resolve(text).first.ref.id;
      for (final text in ['tell me about the Eclipse', 'how much power does the Eclipse use', "what's the Eclipse's top speed"]) {
        expect(first(text), 'AEGS_Eclipse', reason: text);
      }
      for (final text in ['where can I buy an Eclipse power plant', 'I put an Eclipse on my Arrow']) {
        expect(shared.resolve(text).map((h) => h.ref.id), contains('POWR_Eclipse'), reason: text);
        expect(shared.resolve(text).map((h) => h.ref.id), isNot(contains('AEGS_Eclipse')), reason: text);
      }
    });

    test('spokenCore drops the maker code and the part code', () {
      expect(spokenCore(ship('ANVL_Hornet_F7CS_Mk2', 'F7C-S Hornet Ghost Mk II')),
          ['hornet', 'ghost', 'mk', 'ii']);
      expect(spokenCore(ship('MISC_Freelancer_MAX', 'MISC Freelancer MAX')), ['freelancer', 'max']);
      expect(spokenCore(ship('KRIG_L21_Wolf', 'L-21 Wolf')), ['wolf']);
      expect(spokenCore(ship('ORIG_100i', '100i')), isEmpty);
    });

    test('aliasSummary reports the groups for the audit', () {
      final summary = fleet.aliasSummary;
      expect(summary.groups, greaterThanOrEqualTo(3));
      expect(summary.groupExamples.first, '"hornet" x6');
      expect(summary.crossKind, isEmpty);
    });
  });

  group('everyday words', () {
    EntityName item(String id, String name, String family) => EntityName(
        id: id, name: name, nameNorm: name.toLowerCase(), kind: 'item', family: family);
    final names = EntityIndex.build([
      item('armor', 'ARMOR', 'BASL:Shield:Shield'),
      item('polar', 'Polar', 'AEGS:Cooler:Cooler'),
      item('flood', 'Flood', 'ARCC:QuantumDrive:QDrive'),
      item('starex', 'Star EX', 'ACOM:Cooler:Cooler'),
      item('tea', 'Black Mountain Sujin Tea (Rich)', 'NONE:Drink:UNDEFINED'),
      _entity(id: 'maze', name: 'Maze', nameNorm: 'maze', kind: 'commodity'),
      _entity(id: 'gold', name: 'Gold', nameNorm: 'gold', kind: 'commodity'),
    ]);

    test('are never heard as a misspelt name', () {
      for (final said in [
        'what is the most popular ship',
        'where can i buy food',
        'how do i make money',
        'the biggest cargo hold',
        'the best starter ship',
        'how do i get rich',
      ]) {
        expect(names.resolve(said), isEmpty, reason: said);
      }
    });

    test('a verb form of one is no misspelt name either', () {
      final limited = EntityIndex.build([
        _entity(id: 'x85', name: '85X Limited', nameNorm: 'limited', kind: 'ship'),
        _entity(id: 'hades', name: 'Hades', nameNorm: 'hades', kind: 'location'),
      ]);
      // "visited" is two letters off "limited"; it is a form of "visit".
      expect(limited.resolve('when was the hades system first visited').map((h) => h.ref.id),
          ['hades']);
      expect(limited.resolve('tell me about the limited').first.ref.id, 'x85');
    });

    test('a category word is the category, not an item literally named it', () {
      expect(names.resolve('what is the best armor'), isEmpty);
      expect(names.resolve('what is the best armor shield').first.ref.id, 'armor');
    });

    test('a name said right still matches', () {
      expect(names.resolve('tell me about the polar cooler').first.ref.id, 'polar');
      expect(names.resolve('tell me about flood').first.ref.id, 'flood');
      expect(names.resolve('how much is maze').first.ref.id, 'maze');
      expect(names.resolve('where can i mine gold').first.ref.id, 'gold');
    });
  });

  test('respects the limit', () {
    final hits = index.resolve(
        'gladius panther repeater badger repeater quantainium levski', limit: 2);
    expect(hits.length, lessThanOrEqualTo(2));
  });

  group('at scale (every wiki item indexed)', () {
    test('the bucketed fuzzy pool picks exactly what a full scan picks', () {
      final names = [
        'gladius', 'glaive', 'panther repeater', 'badger repeater', 'quantainium',
        'levski', 'lorville', 'hurston', 'arccorp', 'crusader', 'agricium', 'aluminum',
        'hornet', 'hornet mk ii', 'cutlass black', 'constellation', 'omnisky iii cannon',
        'killshot rifle', 'pitambu', 'hadanite', 'ranger', 'range', 'stop', 'shiv',
      ];
      final pool = FuzzyNamePool(names);
      final windows = [
        ...names,
        'gladious', 'glaudius', 'panter repeater', 'quantanium', 'quantainum', 'levsky',
        'lorvile', 'herston', 'arcorp', 'crusdaer', 'agricum', 'aluminium', 'hornit',
        'cutlas black', 'constelation', 'omniskey iii cannon', 'kilshot rifle', 'pitamboo',
        'hadenite', 'rangr', 'shift', 'xyz', 'abc', 'a', 'range of fire',
      ];
      for (final w in windows) {
        expect(pool.match(w), fuzzyMatchByScan(names, w), reason: w);
      }
    });

    test('a colour variant answers to its exact name only, and adds no alias', () {
      final variants = EntityIndex.build([
        EntityName(
            id: 'jacket_base', name: 'Adrift Shirt', nameNorm: 'adrift shirt', kind: 'item'),
        EntityName(
            id: 'jacket_black',
            name: 'Adrift Shirt Black',
            nameNorm: 'adrift shirt black',
            kind: 'item',
            fuzzy: false),
      ]);
      expect(variants.resolve('adrift shirt black').first.ref.id, 'jacket_black');
      expect(variants.resolve('adrift shirt blak').map((h) => h.ref.id), isNot(contains('jacket_black')));
    });

    test('an armor sub type is no family alias: "light" stays a word, "sniper rifle" '
        'names the line', () {
      final armor = EntityIndex.build([
        EntityName(
            id: 'helmet', name: 'ADP Helmet', nameNorm: 'adp helmet', kind: 'item',
            family: 'CDS:Char_Armor_Helmet:Light'),
        EntityName(
            id: 'rifle', name: 'A03 Akuma', nameNorm: 'a03 akuma',
            kind: 'item', family: 'GMNI:WeaponPersonal:SniperRifle'),
      ]);
      expect(armor.resolve('fastest light fighter'), isEmpty);
      expect(armor.resolve('best sniper rifle').first.ref.id, 'WeaponPersonal:SniperRifle');
    });
  });
}
