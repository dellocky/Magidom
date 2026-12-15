# Combat mechanics

Use the same gameplay term in ability descriptions, resource fields and code wherever the same rule applies. An ability can have its own name and flavor text while its description names the shared mechanics it uses.

## Forced movement

An effect that pushes, pulls or knocks a unit along a path applies **forced movement**. The Raven Caller's hook pulls its victims. A charging Phalanx pushes the enemies in front of its spear. Both effects call the victim's `apply_forced_movement(source, world_position)` for each displacement step. The Phalanx's own charge is voluntary movement.

Objects that react to forced movement subscribe to the victim's `forced_moved` signal. Test the segment between its start and finish for contact. A fast hook can carry an enemy entirely across a gate in one physics step. A unit walking the same path under orders does not emit this signal.

Store distances and speeds in gameplay units in editable resources. Convert at the world-space boundary using `game_units.gd` (20 gameplay units per metre).

## Status effects and combat events

Use `apply_status(kind, seconds, strength)` for timed effects. **Root** stops voluntary movement. **Stun** stops actions and orders. **Sleep** does the same and ends on damage. **Encased** also blocks physical damage. **Slow** and **miss** use fractions from zero to one. A **revealed** unit is visible through fog and invisibility. Use `resolve_motion` for voluntary travel so movement fields can constrain every unit.

Flag basic hits as `attack`, ranged hits as `ranged` and moving shots as `projectile`. A single hit can carry several flags. The receiver resolves dodge, miss and shield effects before reporting actual damage. Area spells that apply damage directly use their own impact rules.

World effects can join `displacement_observers` to receive `unit_displaced(unit, start, finish)` for all forced movement and `death_observers` to receive `unit_died(unit)` once per death. Use the same `blocks_sight` rule for targeting and for painting fog.
