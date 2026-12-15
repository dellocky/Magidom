extends Resource
## One playable faction: identity, spawnable unit roster, and player global spell.

@export var id: StringName = &""
@export var display_name: String = ""
@export var color: Color = Color(0.38, 0.82, 1.0)
@export_multiline var description: String = ""
## Units this faction can spawn, in the order their spawn buttons appear.
## Each entry is a FactionUnit (unit_scene + display_name). Empty while the
## faction has no units yet.
@export var units: Array[Resource] = []
@export var upgrades: Dictionary[StringName, String] = {}
## Player global spell for this faction. Null while the faction has none yet.
@export var global_spell: Resource
@export var secondary_global_spell: Resource
