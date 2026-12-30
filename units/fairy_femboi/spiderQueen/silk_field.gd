extends Node3D

const Combat = preload("res://scripts/rts/combat_unit.gd")
const Units = preload("res://scripts/rts/game_units.gd")
const FX = preload("res://effects/combat_fx.gd")

var team: int
var radius: float
var remaining: float
var end: Vector3
var previous := {}
var root_seconds := 0.0


func weave(side: int, point: Vector3, skill: Resource, finish := Vector3.INF) -> void:
	team = side
	global_position = point
	radius = Units.to_metres(skill.radius_units)
	remaining = skill.duration
	end = finish
	if end.is_finite():
		root_seconds = skill.buff_duration
		add_to_group("web_traps")
		var wire := Combat.energy_strand(self, Color("e9cdff"), 0.075)
		Combat.stretch(wire, point + Vector3.UP * 0.35, end + Vector3.UP * 0.35)
		_check_wire()
	else:
		add_to_group("webs")
		for index in range(1, 5):
			FX.ring(self, Color(0.8, 0.75, 1.0, 0.55), radius * index / 4).position.y = 0.09
		for index in 8:
			var strand := Combat.energy_strand(self, Color("cbbadd"), 0.035)
			var center := point + Vector3.UP * 0.09
			Combat.stretch(strand, center, center + Vector3.RIGHT.rotated(Vector3.UP, index * PI / 4) * radius)


func _check_wire() -> void:
	for unit in get_tree().get_nodes_in_group("rts_units"):
		if unit.team == team or unit.stats.airborne or unit.status_time.has(&"invulnerable"):
			continue
		var current: Vector3 = unit.global_position
		var points := Geometry3D.get_closest_points_between_segments(global_position, end, previous.get(unit, current), current)
		previous[unit] = current
		if points[0].distance_to(points[1]) <= radius:
			unit.apply_status(&"root", root_seconds)
			remaining = 0
			break


func _physics_process(delta: float) -> void:
	remaining -= delta
	if remaining > 0 and end.is_finite():
		_check_wire()
	if remaining <= 0:
		remove_from_group("web_traps" if end.is_finite() else "webs")
		queue_free()
