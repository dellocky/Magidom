extends "res://scripts/rts/combat_unit.gd"

var holding := false
var normal_reach: float
var charging := false
var goal: Vector3
var pushed: Dictionary = {}
@onready var spear: MeshInstance3D = $Visual.find_child("Spear", true, false)
@onready var blade_distance := -spear.get_aabb().position.z


func _ready() -> void:
	super._ready()
	normal_reach = bolt.range_units
	_pose_spear()


func spell_active(index: int) -> bool:
	return index == 0 and holding


func accepts_orders() -> bool:
	return not charging and super.accepts_orders()


func get_effective_move_speed() -> float:
	return super.get_effective_move_speed() * (1.0 - spells[0].slow_fraction if holding else 1.0)


func _face(point: Vector3, weight: float) -> void:
	super._face(point, weight * (1.0 - spells[0].slow_fraction if holding else 1.0))


func _perform_spell(index: int, point: Vector3, _target: Node3D, _direction: Vector3) -> bool:
	if index == 0:
		holding = not holding
		bolt.range_units = normal_reach * (2.0 if holding else 1.0)
		_pose_spear()
		return true
	if status_time.has(&"root") or global_position.distance_to(point) < 0.1:
		return false
	issue_stop()
	goal = point
	charging = true
	pushed.clear()
	super._face(goal, 1.0)
	return true


func _pose_spear() -> void:
	var carry := Basis(Vector3.RIGHT, 0.0 if holding else 0.87)
	spear.basis = carry
	if state != State.BOLT or not is_instance_valid(attack_target):
		return
	var target := attack_target.global_position + Vector3.UP * 1.2
	var offset := target - spear.global_position
	if offset.length_squared() < 0.001:
		return
	# Level the point during the windup, then extend it to the hit on release.
	var impact := maxf(0.01, bolt.release_time)
	var recover := 1.0 - smoothstep(impact, player.current_animation_length, cast_elapsed)
	var aim := smoothstep(0.0, impact * 0.65, cast_elapsed) * recover
	var thrust := smoothstep(impact * 0.5, impact, cast_elapsed) * recover
	var up := Vector3.RIGHT if absf(offset.normalized().y) > 0.99 else Vector3.UP
	var grip: Basis = spear.get_parent().global_basis.orthonormalized()
	var aligned := grip.inverse() * Basis.looking_at(offset, up)
	spear.basis = carry.slerp(aligned, aim)
	var reach := minf(offset.length(), Units.to_metres(bolt.range_units))
	spear.scale.z = lerpf(1.0, maxf(1.0, reach / blade_distance), thrust)


func advance_simulation(delta: float) -> void:
	super.advance_simulation(delta)
	_pose_spear()
	if not charging or not is_alive():
		return
	if incapacitated() or status_time.has(&"root"):
		charging = false
		return
	var skill := spells[1]
	var start := global_position
	var direction := start.direction_to(goal)
	var step := Units.to_metres(skill.length_units) * delta
	var proposed := start.move_toward(goal, step)
	global_position = resolve_motion(proposed)
	var front := global_position.move_toward(goal, Units.to_metres(skill.radius_units))
	for unit in get_tree().get_nodes_in_group("rts_units"):
		if not is_opponent(unit) or unit.status_time.has(&"invulnerable"):
			continue
		if not pushed.has(unit):
			var closest := Geometry3D.get_closest_point_to_segment(unit.global_position, start, global_position)
			if closest.distance_to(unit.global_position) > Units.to_metres(skill.radius_units):
				continue
			if direction.dot(unit.global_position - start) < -0.01:
				continue
			pushed[unit] = true
		unit.apply_forced_movement(self, unit.resolve_motion(front))
		unit.apply_status(&"stun", 0.08)
	if global_position.is_equal_approx(goal) or not proposed.is_equal_approx(global_position):
		charging = false
		pushed.clear()
