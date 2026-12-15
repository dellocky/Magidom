extends Node3D
## Temporary team vision, including detection of concealed units.

const FX = preload("res://effects/combat_fx.gd")
const Units = preload("res://scripts/rts/game_units.gd")

var team: int
var radius: float
var remaining: float


func reveal(owner_team: int, point: Vector3, radius_units: float, seconds: float) -> void:
	team = owner_team
	global_position = point + Vector3.UP * 0.1
	radius = Units.to_metres(radius_units)
	remaining = seconds
	add_to_group("revelations")
	FX.ring(self, Color(0.42, 0.88, 1), radius)
	var pulse := FX.ring(self, Color(0.7, 1, 1), radius)
	var sweep := create_tween().set_loops()
	sweep.tween_property(pulse, "scale", Vector3.ONE, 1.5).from(Vector3.ONE * 0.01)


func _physics_process(delta: float) -> void:
	remaining -= delta
	if remaining <= 0:
		remove_from_group("revelations")
		queue_free()
