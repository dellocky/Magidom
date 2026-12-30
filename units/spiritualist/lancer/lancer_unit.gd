extends "res://scripts/rts/combat_unit.gd"

const SHOVE_SECONDS := 0.16
const COUCH_SECONDS := 0.18

var charging := false
var _charge_elapsed := 0.0
var _struck := {}
var _next_side := 1.0
var _shoves: Dictionary[Node3D, Vector3] = {}
var _shove_time: Dictionary[Node3D, float] = {}


func spell_active(index: int) -> bool:
	return index == 0 and charging


func accepts_orders() -> bool:
	return not charging and super.accepts_orders()


func issue_stop() -> bool:
	return not charging and super.issue_stop()


func apply_forced_movement(source: Node3D, point: Vector3) -> bool:
	return not charging and super.apply_forced_movement(source, point)


func apply_status(kind: StringName, seconds: float, strength := 1.0) -> void:
	if charging and kind in [&"stun", &"sleep", &"encased", &"root", &"slow"]:
		return
	super.apply_status(kind, seconds, strength)


func get_move_slow_fraction() -> float:
	return 0.0 if charging else super.get_move_slow_fraction()


func get_effective_move_speed() -> float:
	var speed := super.get_effective_move_speed()
	if charging:
		speed *= 1.0 + spells[0].move_speed_bonus_fraction
	return speed


func _perform_spell(_index: int, point: Vector3, _target: Node3D, _direction: Vector3) -> bool:
	if status_time.has(&"root") or _horizontal_distance(global_position, point) < 0.1:
		return false
	if not issue_move(point):
		return false
	_face(destination, 1.0)
	charging = true
	_charge_elapsed = 0.0
	_next_side = 1.0
	return true


func cast_spell(index: int, point: Vector3, target: Node3D = null, direction := Vector3.ZERO) -> bool:
	if not super.cast_spell(index, point, target, direction):
		return false
	# Keep the couched gallop running until arrival, even on a long charge.
	spell_animation = 0.0
	return true


func _play(clip: StringName) -> void:
	if charging and clip == _slot_peek(&"spell1"):
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		player.play(clip, COUCH_SECONDS)
		return
	super._play(clip)


func _set_state(next: State) -> void:
	if next != State.MOVING:
		charging = false
		_struck.clear()
	super._set_state(next)


func _move_toward(point: Vector3, delta: float) -> bool:
	if not charging:
		return super._move_toward(point, delta)
	var start := global_position
	var step := Units.to_metres(get_effective_move_speed()) * delta
	if step <= 0.0 or start.is_equal_approx(point):
		return true
	var proposed := start.move_toward(point, step)
	# Magical restraints and unit avoidance cannot steer the charge. Groves are terrain.
	var finish := proposed
	for grove in get_tree().get_nodes_in_group("groves"):
		finish = grove.limit_motion(self, start, finish)
	global_position = finish
	# Extend the sweep as the lance lowers. Cap the centerline at the chosen
	# destination or a terrain hit so the tip cannot reach through a grove.
	_charge_elapsed += delta
	var front := finish
	if finish.is_equal_approx(proposed):
		var reach := maxf(0.0, bolt.range_units - spells[0].radius_units)
		var lead := Units.to_metres(reach) * smoothstep(0.0, COUCH_SECONDS, _charge_elapsed)
		front = finish.move_toward(point, lead)
		for grove in get_tree().get_nodes_in_group("groves"):
			front = grove.limit_motion(self, finish, front)
	_sweep(start, front, start.direction_to(point))
	return finish.is_equal_approx(point) or not finish.is_equal_approx(proposed)


func advance_simulation(delta: float) -> void:
	super.advance_simulation(delta)
	if _shoves.is_empty() or delta <= 0.0:
		return
	# Apply a decelerating shove in simulation time, including the last rank
	# after the horse arrives. Resolve each step against terrain and gates.
	for unit in _shoves.keys():
		if is_instance_valid(unit) and unit.is_alive():
			var left := _shove_time[unit]
			var remaining := maxf(0.0, left - delta)
			var fraction := (left * left - remaining * remaining) / (SHOVE_SECONDS * SHOVE_SECONDS)
			var next: Vector3 = unit.global_position + _shoves[unit] * fraction
			if unit.apply_forced_movement(self, unit.resolve_motion(next)) and remaining > 0.0:
				_shove_time[unit] = remaining
				continue
		_shoves.erase(unit)
		_shove_time.erase(unit)


func _sweep(start: Vector3, finish: Vector3, forward: Vector3) -> void:
	if start.is_equal_approx(finish):
		return
	var skill := spells[0]
	var radius := Units.to_metres(skill.radius_units)
	var lateral := forward.cross(Vector3.UP)
	for unit: Node3D in get_tree().get_nodes_in_group("rts_units"):
		if not is_opponent(unit) or unit.stats.airborne or _struck.has(unit):
			continue
		if unit.status_time.has(&"invulnerable") or unit.status_time.has(&"encased"):
			continue
		var offset: Vector3 = unit.global_position - start
		if offset.dot(forward) < -0.001:
			continue
		# Sweep the entire step so a large simulation tick cannot skip a rank.
		var closest := Geometry3D.get_closest_point_to_segment(unit.global_position, start, finish)
		if _horizontal_distance(unit.global_position, closest) > radius:
			continue
		_struck[unit] = true
		$Energy.impact(unit.global_position + Vector3.UP * 1.65)
		unit.receive_damage(self, skill.damage, skill.damage_type)
		if not unit.is_alive():
			continue
		var across := offset.dot(lateral)
		var side := signf(across)
		if absf(across) < 0.01:
			side = _next_side
			_next_side *= -1.0
		# Clear to the nearer flank, splitting dead-center hits between both sides.
		var clearance := maxf(radius, Units.to_metres(skill.length_units))
		_shoves[unit] = lateral * (side * clearance - across)
		_shove_time[unit] = SHOVE_SECONDS
