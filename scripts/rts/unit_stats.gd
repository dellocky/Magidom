extends Resource

@export var display_name: String = "Hawk Rider"
@export var hero := false
@export var airborne := false
@export var infantry := false
@export var light := false
@export var move_speed: float = 100.0
@export var attack_damage: float = 999.0
@export var armor: float = 1.0
@export var max_health: float = 500.0
@export var max_mana: float = 200.0
@export_range(1.0, 10000.0, 1.0, "or_greater") var vision_range: float = 1000.0
## Maximum leash length in game units for units that bind minions to themselves.
## 0 means no leash (the unit has no attached minions).
@export_range(0.0, 10000.0, 1.0, "or_greater") var leash_range_units: float = 0.0
