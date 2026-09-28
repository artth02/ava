import 'package:ava/game/domain/loadout/loadout.dart';
import 'package:flutter_test/flutter_test.dart';

/// A Gladius nose hardpoint as the corpus has it (a gimbal mount holding a
/// gun), a shield, and two mounts a pilot could swap in: a fixed one with
/// its own gun slot, and a turret with two.
class _Catalog implements LoadoutCatalog {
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
          fits: [PortFit('Turret', 'Gun'), PortFit('WeaponGun', 'Gun')],
        ),
        PortSpec(
          path: 'gun_nose/class_2',
          parentPath: 'gun_nose',
          name: 'hardpoint_class_2',
          minSize: 3,
          maxSize: 3,
          editable: true,
          stockItemId: 'Gatling_S3',
          fits: [PortFit('WeaponGun', 'Gun')],
        ),
        PortSpec(
          path: 'shield',
          name: 'hardpoint_shield',
          category: 'Shields',
          editable: true,
          stockItemId: 'AllStop',
          fits: [PortFit('Shield')],
        ),
      ];

  @override
  Future<List<PortSpec>> itemPorts(String itemId) async => switch (itemId) {
        'Fixed_S3' => const [
            PortSpec(
              path: 'gun_slot',
              name: 'gun_slot',
              editable: true,
              stockItemId: 'Panther_S3',
              fits: [PortFit('WeaponGun', 'Gun')],
            ),
          ],
        'Turret_S3' => const [
            PortSpec(path: 'left', name: 'left', editable: true, fits: [PortFit('WeaponGun')]),
            PortSpec(path: 'right', name: 'right', editable: true, fits: [PortFit('WeaponGun')]),
          ],
        _ => const [],
      };

  @override
  Future<Map<String, ItemSpec>> items(Iterable<String> ids) async => const {};
}

void main() {
  final catalog = _Catalog();
  Future<List<(String, String?, bool, String?, int)>> resolve(Map<String, String> fitted) async => [
        for (final s in await resolveLoadout(catalog, 'AEGS_Gladius', fitted))
          (s.port.path, s.itemId, s.fitted, s.category, s.depth),
      ];

  test('stock: every port with what it ships with, children under their category', () async {
    expect(await resolve(const {}), [
      ('gun_nose', 'Gimbal_S3', false, 'Turrets', 0),
      ('gun_nose/class_2', 'Gatling_S3', false, 'Turrets', 1),
      ('shield', 'AllStop', false, 'Shields', 0),
    ]);
  });

  test('a gun fitted into the stock mount stays under it', () async {
    expect(await resolve(const {'gun_nose/class_2': 'Panther_S3', 'shield': 'Bulwark'}), [
      ('gun_nose', 'Gimbal_S3', false, 'Turrets', 0),
      ('gun_nose/class_2', 'Panther_S3', true, 'Turrets', 1),
      ('shield', 'Bulwark', true, 'Shields', 0),
    ]);
  });

  test("a swapped mount brings its own slots and what they ship with, not the old mount's", () async {
    expect(await resolve(const {'gun_nose': 'Fixed_S3'}), [
      ('gun_nose', 'Fixed_S3', true, 'Turrets', 0),
      ('gun_nose/gun_slot', 'Panther_S3', false, 'Turrets', 1),
      ('shield', 'AllStop', false, 'Shields', 0),
    ]);
  });

  test("the pilot's parts in the new mount's slots apply; one left under the old mount doesn't",
      () async {
    expect(
      await resolve(const {
        'gun_nose': 'Turret_S3',
        'gun_nose/right': 'Gatling_S3',
        'gun_nose/class_2': 'Panther_S3',
      }),
      [
        ('gun_nose', 'Turret_S3', true, 'Turrets', 0),
        ('gun_nose/left', null, false, 'Turrets', 1),
        ('gun_nose/right', 'Gatling_S3', true, 'Turrets', 1),
        ('shield', 'AllStop', false, 'Shields', 0),
      ],
    );
  });

  test("a part's port seen from the ship keeps its parent", () {
    const slot = PortSpec(path: 'a/b', parentPath: 'a', name: 'b', editable: true);
    final moved = slot.under('gun_nose');
    expect((moved.path, moved.parentPath), ('gun_nose/a/b', 'gun_nose/a'));
    const top = PortSpec(path: 'a', name: 'a', editable: true);
    expect(top.under('gun_nose').parentPath, 'gun_nose');
  });
}
