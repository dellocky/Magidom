extends "res://scripts/rts/combat_unit.gd"

var smash_path := PackedVector3Array()
var delay := 0.0
var tentacle: Node3D
var tongue: Node3D
var captive: Node3D
var channel_left := 0.0
var pit: Node3D
var pit_left := 0.0
var exposure := {}


func accepts_orders() -> bool:
	return channel_left <= 0 and super.accepts_orders()


func issue_stop() -> bool:
	_end_grab()
	return super.issue_stop()


func _perform_spell(index: int, point: Vector3, target: Node3D, direction: Vector3) -> bool:
	var skill := spells[index]
	match index:
		0:
			delay = skill.release_time
			tentacle = Node3D.new()
			add_child(tentacle)
			tentacle.top_level = true
			smash_path.clear()
			for step in 17:
				var fraction := step / 16.0
				var bend := direction.cross(Vector3.UP) * sin(PI * fraction) * Units.to_metres(skill.strike_radius_units)
				var sample := point + direction * fraction * Units.to_metres(skill.length_units) + bend
				smash_path.append(sample)
				var segment := FX.ring(tentacle, Color("df69ff"), Units.to_metres(skill.radius_units))
				segment.global_position = sample + Vector3.UP * 0.09
		1:
			issue_stop()
			captive = target
			channel_left = skill.duration
			tongue = strand(self, Color("c84067"), 0.13)
			_hold(0.0)
		2:
			pit_left = skill.duration
			pit = FX.ring(self, Color("cf38ee"), Units.to_metres(skill.radius_units))
			pit.top_level = true
			pit.global_position = point + Vector3.UP * 0.08
			exposure.clear()
	return true


func _hold(delta: float) -> void:
	channel_left -= delta
	if channel_left <= 0 or incapacitated() or not is_opponent(captive):
		_end_grab()
		return
	captive.apply_status(&"stun", minf(0.12, channel_left))
	stretch(tongue, global_position + Vector3.UP * 2.5, captive.global_position + Vector3.UP * 1.3)


func _end_grab() -> void:
	channel_left = 0
	captive = null
	if is_instance_valid(tongue):
		tongue.queue_free()
		tongue = null


func _slam() -> void:
	var skill := spells[0]
	var hit := {}
	for index in range(1, smash_path.size()):
		var start := smash_path[index - 1]
		var finish := smash_path[index]
		var limb := strand(tentacle, Color("7e346b"), 0.84 - index * 0.045)
		stretch(limb, start + Vector3.UP * 0.5, finish + Vector3.UP * 0.5)
		for unit in nearby(start, skill.radius_units + Units.to_units(start.distance_to(finish))):
			var closest := Geometry3D.get_closest_point_to_segment(unit.global_position, start, finish)
			if not hit.has(unit) and closest.distance_to(unit.global_position) <= Units.to_metres(skill.radius_units):
				hit[unit] = true
				unit.receive_damage(self, skill.damage, skill.damage_type)
				unit.apply_status(&"slow", skill.duration, skill.slow_fraction)
	var fade := tentacle.create_tween()
	fade.tween_interval(skill.duration)
	fade.tween_callback(tentacle.queue_free)


func advance_simulation(delta: float) -> void:
	super.advance_simulation(delta)
	if not is_alive():
		return
	if delay > 0:
		delay -= delta
		if delay <= 0:
			_slam()
	if channel_left > 0:
		_hold(delta)
	if pit_left > 0:
		var skill := spells[2]
		var inside := nearby(pit.global_position, skill.radius_units)
		for unit in exposure.keys():
			if unit not in inside:
				exposure.erase(unit)
		for unit in inside:
			exposure[unit] = exposure.get(unit, 0.0) + minf(delta, pit_left)
			var fraction: float = exposure[unit] / maxf(0.01, skill.release_time)
			if fraction >= 1.0:
				unit.apply_status(&"root", skill.buff_duration)
			else:
				unit.apply_status(&"slow", 0.12, lerpf(skill.slow_fraction, 0.95, fraction))
		pit_left -= delta
		if pit_left <= 0:
			pit.queue_free()
			exposure.clear()
