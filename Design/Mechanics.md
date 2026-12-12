# Combat mechanics

Use the same gameplay term in ability descriptions, resource fields and code wherever the same rule applies. An ability can have its own name and flavor text while its description names the shared mechanics it uses.

## Forced movement

An effect that pushes, pulls or knocks a unit along a path applies **forced movement**. The Raven Caller's hook pulls its victims. A charging Phalanx pushes the enemies in front of its spear. Both effects call the victim's `apply_forced_movement(source, world_position)` for each displacement step. The Phalanx's own charge is voluntary movement.

Objects that react to forced movement subscribe to the victim's `forced_moved` signal. Test the segment between its start and finish for contact. A fast hook can carry an enemy entirely across a gate in one physics step. A unit walking the same path under orders does not emit this signal.

Store distances and speeds in gameplay units in editable resources. Convert at the world-space boundary using `game_units.gd` (20 gameplay units per metre).
