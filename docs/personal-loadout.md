# Personal loadouts: slots and stats

The Loadout tab (`LoadoutView`) builds a pilot's personal gear from the corpus
and adds it up. This page says where every number comes from, which rules are
the game's and which are a model. Code: `resolveGear`
(`lib/game/domain/loadout/personal_loadout.dart`) and `simulateGear`
(`gear_stats.dart`). A stat no worn part reports is left out, never shown as 0.

## Sources

Every value comes from `api.star-citizen.wiki` `/items` (corpus v10; fields in
`docs/lore-corpus-sources.md`). The structured fields are used, never the
hand-written description: its "Carrying Capacity" disagreed with
`inventory.scu` on 598 of 1,073 armor rows (2026-09-28), and its "Effective
Range" with the ammunition data.

| Stat | Field |
|---|---|
| Damage and stun reduction | `clothing.damage_resistance_map` (1 − multiplier). Physical, energy, thermal, distortion and biochemical are equal on all 2,393 armor rows checked, so one number stands for them |
| G-force resistance | `gforce_resistance` |
| Temperature | `temperature_resistance` min/max |
| Radiation | `radiation_resistance` capacity and scrub rate |
| Pockets | `inventory.scu` |
| Weapon | `personal_weapon`: DPS, alpha, rpm, magazine, range, `spread` (hip fire), `ammunition.speed`, falloff start |
| Attachment | `weapon_modifier` multipliers, optic zoom, magazine rounds |

Height is in no source: every character has the same body, so the tab does not
show one.

## Slots

- **Body:** six slots every character has: undersuit, helmet, core, arms, legs,
  backpack. Each takes one `Char_Armor_*` type, as far as the worn pieces allow
  (the game's rule, read from their ports in the 4.x data):

  | Slot | Held by | Rule |
  | :--- | :--- | :--- |
  | helmet, core, arms, legs | undersuit `Armor_Helmet` / `Armor_Torso` / `Armor_Arms` / `Armor_Legs` | A heavy (full) suit's arms and legs are `AttachedPart`, a flight suit has no torso/arm/leg port: the slot is *Part of the suit*. Two undersuits take only a Light core. No undersuit: open. |
  | backpack | core `backpack`, else undersuit `backpack` | The port's size range: Light core 1, Medium 1-2, Heavy 1-3 (backpacks are size 1-3). A heavy suit has its own (1-3); a standard undersuit has none, so with no core the slot *Needs a core*. |

  Fitting a piece that leaves another unable to fit (a light core under a
  size 3 backpack) takes that one off in the same edit, as the game does
  (`gearMisfits`); one Undo puts both back.
- **Carry:** the ports of the pieces worn, keyed by port name. The API names
  them alike on every piece (`wep_stocked_3` primary, `wep_stocked_2`
  secondary, `wep_sidearm`, `magazine_attach_N`, `grenade_attach_N`,
  `medPen_attach_N`, `oxyPen_attach_N`, `utility_attach_N`, `gadget_attach_N`).
  - When two pieces have the same name, the outer piece's port wins
    (`kWearOrder`: undersuit, legs, arms, core, helmet, backpack). A heavy
    core's primary takes Large weapons where the undersuit's took Medium only.
  - Ports that take no carried item (visor, radar, the hooks the armor hangs
    on) are not slots.
- **Weapon attachments:** each fitted weapon brings its own ports (optic,
  barrel, underbarrel, magazine with its stock magazine) under its slot path,
  by the ship editor's rule (`resolvePorts`).
- **Swaps:** a fitting is kept by slot path. Swapping a core for one with the
  same slots keeps the weapons; a slot no worn piece offers is kept but not
  shown.

## Stats

| Stat | Rule | Standing |
|---|---|---|
| Protection per area | head, torso, arms, legs: 1 − (undersuit multiplier × the area's piece multiplier) | Model: damage multipliers chain. Undersuit 0.95 × light core 0.8 = 24% |
| G-force | Sum of every worn piece | The data is built to add: light, medium and heavy sets come to −25, −50, −100%; flight suits +90% |
| Temperature | The range every worn armor piece covers (highest min, lowest max), naming the pieces that set the ends; the undersuit's own when no armor is worn | Model, conservative: the game does not publish how pieces combine |
| Radiation | The lowest capacity (and scrub rate) among worn armor pieces, the same way | Model, conservative |
| Pockets, weight | Sums (weight counts everything worn and carried) | Additive by nature |
| Weapon | DPS × damage × fire-rate multipliers; alpha × damage; spread × spread multipliers; recoil = the attachments' multipliers multiplied; magazine = the fitted one's rounds, else the weapon's; zoom = the optic's | Multipliers multiply, as the field names say |

## Not modeled

- Magazine compatibility per weapon: spare magazines are counted, not matched
  to a weapon.
- ADS spread: the API's `ads_spread` min/max is empty on the rows checked.
- Recoil in degrees: only the attachments' multiplier is published.
