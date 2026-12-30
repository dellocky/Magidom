extends "res://scripts/rts/combat_unit.gd"

const Binding = preload("res://units/warlock/watcher/binding.gd")
const Cues = preload("res://audio/combat_cues.gd")
var _coil: Binding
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
			_face(target.global_position, 1.0)
			if effects_enabled:
				tongue = MeshInstance3D.new()
				var tube := CylinderMesh.new()
				tube.height = 1.0
				tube.rings = 24
				tube.top_radius = 0.09
				tube.bottom_radius = 0.16
				tube.radial_segments = 12
				tube.material = ShaderMaterial.new()
				tube.material.shader = Binding.SKIN
				tube.material.set_shader_parameter("tether", true)
				tongue.mesh = tube
				add_child(tongue)
				tongue.top_level = true
				Cues.play(self, &"tongue", global_position)
			_hold(0.0)
		2:
			pit_left = skill.duration
			pit = FX.ring(self, Color("cf38ee"), Units.to_metres(skill.radius_units))
			pit.top_level = true
			pit.global_position = point + Vector3.UP * 0.08
			exposure.clear()
			if effects_enabled and fx_point_visible(point):
				Cues.play(self, &"pit", point)
	return true


func _hold(delta: float) -> void:
	if incapacitated() or not is_opponent(captive) or captive.status_time.has(&"invulnerable"):
		_end_grab()
		return
	channel_left -= delta
	if channel_left <= 0.00001:
		var skill := spells[1]
		var center := captive.global_position
		var spread := false
		for victim in nearby(center, skill.radius_units):
			if victim == captive or victim.status_time.has(&"invulnerable"):
				continue
			victim.apply_status(&"stun", skill.duration)
			if victim.status_time.has(&"stun"):
				_wrap(victim, &"stun", skill.duration)
				spread = true
		if spread and effects_enabled and fx_point_visible(center):
			Cues.play(self, &"spread", center)
		_end_grab()
		return
	captive.apply_status(&"stun", minf(0.12, channel_left))
	if not captive.status_time.has(&"stun"):
		_end_grab()
		return
	if is_instance_valid(tongue):
		if not is_instance_valid(_coil) or _coil.is_queued_for_deletion():
			_coil = Binding.new()
			_coil.bind(captive, &"stun", channel_left)
		var start: Vector3 = $Energy.muzzle.global_position + Vector3.DOWN * 0.4 if $Energy.muzzle else global_position + Vector3.UP * 2.5
		var end := captive.global_position + Vector3.UP * _coil.center_height
		var axis := (end - start).normalized()
		tongue.visible = captive.is_visible_in_tree() and axis.length_squared() > 0.0
		if tongue.visible:
			tongue.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, axis)).scaled_local(
				Vector3(1, start.distance_to(end), 1)), (start + end) * 0.5)


func _wrap(victim: Node3D, kind: StringName, seconds: float) -> void:
	if not effects_enabled:
		return
	var existing := victim.get_node_or_null("PitTendrils" if kind == &"root" else "TongueCoil") as Binding
	if existing and not existing.is_queued_for_deletion():
		existing.remaining = maxf(existing.remaining, seconds)
		return
	Binding.new().bind(victim, kind, seconds)
	if kind == &"root" and fx_point_visible(victim.global_position):
		Cues.play(self, &"snare", victim.global_position, -12.0)


func _die() -> void:
	_end_grab()
	super._die()


func _end_grab() -> void:
	channel_left = 0
	captive = null
	if is_instance_valid(_coil):
		_coil.queue_free()
		_coil = null
	if is_instance_valid(tongue):
		tongue.queue_free()
		tongue = null


func _slam() -> void:
	var skill := spells[0]
	if effects_enabled and fx_point_visible(smash_path[8]):
		Cues.play(self, &"smash", smash_path[8])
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
	# Check before ticking status timers, including a stun that expires this frame.
	if channel_left > 0 and incapacitated():
		_end_grab()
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
				if unit.status_time.has(&"root"):
					_wrap(unit, &"root", skill.buff_duration)
			else:
				unit.apply_status(&"slow", 0.12, lerpf(skill.slow_fraction, 0.95, fraction))
		pit_left -= delta
		if pit_left <= 0:
			pit.queue_free()
			exposure.clear()
